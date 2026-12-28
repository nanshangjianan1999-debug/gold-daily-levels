import Foundation

// 淑楠现货金银交易三源备用（照淑楠订单流构建167搬入）：金十主源，法布第一备用，东财第二备用。
// 只在金十断线/报价过期/K线漏段时启用，自动切回金十；备用K线按
// 北京时间周期桶对齐、只补缺失根（尾根金十过期才续接），不覆盖
// 已有金十K线。黄金XAUUSD/白银XAGUSD独立取数、独立价格校验，
// 防金银串源。法布未登录K线有延迟（状态栏明示），东财无买卖价
// （bid=ask=最新价，状态栏明示东财备用）。
// 手动选源四档：自动/金十/法布/东财，记住选择（覆盖装保留）。
// 手动选哪个只看哪个、断了如实标未连接/过期不偷切；自动才
// 金十主→法布备→东财备轮切。K线对齐去重、缺根自动补。
enum SourceMode: String, CaseIterable {
    case auto, jin10, fastbull, eastmoney
    var label: String {
        switch self {
        case .auto: return "自动"
        case .jin10: return "金十"
        case .fastbull: return "法布"
        case .eastmoney: return "东财"
        }
    }
    var isManualAlt: Bool { self == .fastbull || self == .eastmoney }
    static var current: SourceMode {
        SourceMode(rawValue: UserDefaults.standard.string(forKey: "sourceModeV1") ?? "") ?? .auto
    }
    static func save(_ m: SourceMode) {
        UserDefaults.standard.set(m.rawValue, forKey: "sourceModeV1")
    }
}

struct AltResult {
    let source: String
    let candles: [Candle]
    let quote: JinQuote?
}

enum AltSources {
    static func sane(symbol: String, price: Double) -> Bool {
        symbol == "XAGUSD" ? (price > 5 && price < 500) : (price > 500 && price < 10000)
    }

    // 北京时间周期桶对齐：日线及以下按北京零点切桶；周/月保留源日期桶
    static func align(t: Int64, sec: Int64) -> Int64 {
        guard sec > 0, sec <= 86400 else { return t }
        let off: Int64 = 28800
        let dayStart = (t + off) / 86400 * 86400 - off
        if sec >= 86400 { return dayStart }
        // 4时锚点北京时间07:00（07/11/15/19/23/03，与法布原生一致）
        if sec == 14400 {
            let anchor = dayStart + 7 * 3600
            let d = t - anchor
            return anchor + (d >= 0 ? d / sec : -((-d + sec - 1) / sec)) * sec
        }
        return dayStart + (t - dayStart) / sec * sec
    }

    // 对齐+聚合合并：东财1分钟聚合成目标周期时同桶合并开高低收，
    // 原生周期根同桶以新根为准（开取首根、收取末根、高低取极值）
    static func clean(symbol: String, sec: Int64, list: [Candle]) -> [Candle] {
        var byT: [Int64: Candle] = [:]
        for c in list.sorted(by: { $0.t < $1.t }) where sane(symbol: symbol, price: c.c) && c.o > 0 {
            let t = align(t: c.t, sec: sec)
            let h = max(c.h, max(c.o, c.c)), l = min(c.l > 0 ? c.l : min(c.o, c.c), min(c.o, c.c))
            if let prev = byT[t] {
                byT[t] = Candle(t: t, o: prev.o, h: max(prev.h, h),
                                l: min(prev.l, l), c: c.c, v: prev.v + max(0, c.v))
            } else {
                byT[t] = Candle(t: t, o: c.o, h: h, l: l, c: c.c, v: max(0, c.v))
            }
        }
        return byT.values.sorted { $0.t < $1.t }
    }

    static func fetch(symbol: String, fetchSeconds sec: Int64, size: Int,
                      only: SourceMode = .auto) async -> AltResult? {
        // 手动锁源：只拉选的那一家，失败就回空（上层标未连接），绝不偷切另一家
        if only == .fastbull {
            let r = await fastBull(symbol: symbol, sec: sec, size: size)
            return (r?.candles.isEmpty == false) ? r : nil
        }
        if only == .eastmoney {
            let r = await eastMoney(symbol: symbol, sec: sec, size: size)
            return (r?.candles.isEmpty == false) ? r : nil
        }
        if only == .jin10 { return nil }
        // 自动：法布优先，尾根太旧（延迟/假死只回旧段）再查东财取更新的一家
        let fb = await fastBull(symbol: symbol, sec: sec, size: size)
        let now = Int64(Date().timeIntervalSince1970)
        if let fb, let last = fb.candles.last,
           now - last.t <= max(6 * max(sec, 60), 1800) { return fb }
        let em = await eastMoney(symbol: symbol, sec: sec, size: size)
        if let em, let emLast = em.candles.last {
            if let fbLast = fb?.candles.last, fbLast.t > emLast.t { return fb }
            return em
        }
        return (fb?.candles.isEmpty == false) ? fb : nil
    }

    // 法布：POST postCt4Kline，beginTimestamp为起始、往后size根，分页接齐到现在
    private static func fastBull(symbol: String, sec: Int64, size: Int) async -> AltResult? {
        let (peiod, num): (Int, Int)
        switch sec {
        case 60: (peiod, num) = (0, 1)
        case 300: (peiod, num) = (0, 5)
        case 900: (peiod, num) = (0, 15)
        case 1800: (peiod, num) = (0, 30)
        case 14400: (peiod, num) = (1, 4)
        case 3600: (peiod, num) = (1, 1)
        case 86400: (peiod, num) = (2, 1)
        case 604800: (peiod, num) = (3, 1)
        default: (peiod, num) = (4, 1)
        }
        guard let url = URL(string: "https://api.fastbull.cn/fastbull-quotes-service/api/v2/postCt4Kline") else { return nil }
        let want = min(max(size, 60), 4000)
        let now = Int64(Date().timeIntervalSince1970)
        var begin = now - Int64(want) * max(sec, 60)
        var all: [Candle] = []
        var quote: JinQuote?
        for _ in 0..<3 {
            var req = URLRequest(url: url, timeoutInterval: 6)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
            req.setValue("https://www.fastbull.cn", forHTTPHeaderField: "Origin")
            req.setValue("https://www.fastbull.cn/", forHTTPHeaderField: "Referer")
            req.setValue("FB", forHTTPHeaderField: "dataPlatform")
            let payload: [String: Any] = ["beginTimestamp": begin * 1000, "marketType": "8500",
                "peiod": peiod, "periodNum": num, "size": 2000, "symbol": symbol,
                "exType": 0, "type": 1, "symbolId": "8500_\(symbol)"]
            req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
            guard let (data, _) = try? await URLSession.shared.data(for: req),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let bodyStr = root["bodyMessage"] as? String,
                  let bodyData = bodyStr.data(using: .utf8),
                  let body = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any]
            else { break }
            func doubles(_ k: String) -> [Double] {
                (body[k] as? [Any] ?? []).map { ($0 as? NSNumber)?.doubleValue ?? Double("\($0)") ?? 0 }
            }
            let ts = (body["t"] as? [Any] ?? []).map { Int64("\($0)") ?? 0 }
            let o = doubles("o"), h = doubles("h"), l = doubles("l"), c = doubles("c"), v = doubles("v")
            var page: [Candle] = []
            for i in ts.indices where i < o.count && i < h.count && i < l.count && i < c.count {
                page.append(Candle(t: ts[i], o: o[i], h: h[i], l: l[i], c: c[i], v: i < v.count ? v[i] : 0))
            }
            let bid = (body["bidPrice"] as? NSNumber)?.doubleValue ?? 0
            let ask = (body["askPrice"] as? NSNumber)?.doubleValue ?? 0
            let open = (body["open"] as? NSNumber)?.doubleValue ?? 0
            if bid > 0, ask > 0, sane(symbol: symbol, price: bid) {
                quote = JinQuote(latest: (bid + ask) / 2, bid: bid, ask: ask,
                                 open: open, prevClose: 0, at: Date())
            }
            let cleaned = clean(symbol: symbol, sec: sec, list: page)
            guard !cleaned.isEmpty else { break }
            all = clean(symbol: symbol, sec: sec, list: all + cleaned)
            guard let last = all.last, last.t < now - 2 * max(sec, 60), all.count < want else { break }
            begin = last.t + max(sec, 60)
        }
        guard !all.isEmpty else { return nil }
        return AltResult(source: "法布", candles: Array(all.suffix(want)), quote: quote)
    }

    // 东财：push2delay优先、push2his/push2兜底；secid 122.XAU/122.XAG；
    // 实测只有当日1分钟K有数据（klt=15/60/101返回空），本地聚合成
    // 目标周期；klines格式 时间(北京时间,该分钟结束时刻),开,收,高,低,量
    private static func eastMoney(symbol: String, sec: Int64, size: Int) async -> AltResult? {
        let secid = symbol == "XAGUSD" ? "122.XAG" : "122.XAU"
        let want = min(max(size, 60), 6000)
        for host in ["push2delay.eastmoney.com", "push2his.eastmoney.com", "push2.eastmoney.com"] {
            let s = "https://\(host)/api/qt/stock/kline/get?secid=\(secid)&klt=1&fqt=0&beg=0&end=20500101&lmt=2000&ut=fa5fd1943c7b386f172d6893dbfba10b&fields1=f1,f2,f3,f4,f5,f6&fields2=f51,f52,f53,f54,f55,f56"
            guard let url = URL(string: s) else { continue }
            var req = URLRequest(url: url, timeoutInterval: 6)
            req.setValue("https://quote.eastmoney.com/", forHTTPHeaderField: "Referer")
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
            guard let (data, _) = try? await URLSession.shared.data(for: req),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let d = root["data"] as? [String: Any],
                  let klines = d["klines"] as? [String], !klines.isEmpty
            else { continue }
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            df.timeZone = TimeZone(identifier: "Asia/Shanghai")
            let dfDay = DateFormatter()
            dfDay.dateFormat = "yyyy-MM-dd"
            dfDay.timeZone = TimeZone(identifier: "Asia/Shanghai")
            var list: [Candle] = []
            for line in klines {
                let p = line.split(separator: ",").map(String.init)
                guard p.count >= 6, let date = df.date(from: p[0]) ?? dfDay.date(from: p[0]),
                      let o = Double(p[1]), let c = Double(p[2]),
                      let h = Double(p[3]), let l = Double(p[4]) else { continue }
                // 标注时刻是该分钟结束时刻，桶起始减60秒再聚合对齐
                list.append(Candle(t: Int64(date.timeIntervalSince1970) - 60, o: o, h: h, l: l, c: c,
                                   v: Double(p[5]) ?? 0))
            }
            let cleaned = clean(symbol: symbol, sec: sec, list: list)
            guard !cleaned.isEmpty, let last = cleaned.last else { continue }
            let pre = (d["prePrice"] as? NSNumber)?.doubleValue ?? 0
            let quote = JinQuote(latest: last.c, bid: last.c, ask: last.c,
                                 open: 0, prevClose: pre, at: Date(timeIntervalSince1970: TimeInterval(last.t + max(sec, 60))))
            return AltResult(source: "东财", candles: cleaned, quote: quote)
        }
        return nil
    }
}

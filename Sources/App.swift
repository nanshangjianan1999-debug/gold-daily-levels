import SwiftUI
import Foundation

// 黄金每日点位：法布现货黄金K线 + 每日点位画线，点「更新点位」联网拉最新点位。
// 点位源顺序：中转主源 > GitHub Pages 兜底 > GitHub raw 兜底（无登录可拉，不含账号信息）。一天更新4次：08:10亚盘/14:30欧盘/20:00美盘/次日05:20复盘（北京时间）。

let levelsURLString = "https://gold-levels.shunan.workers.dev/levels.json"
let levelsCacheKey = "gold_levels_cache_v2"
let levelsFallbackURLString = "https://nanshangjianan1999-debug.github.io/gold-daily-levels/levels.json"
let levelsRawFallbackURLString = "https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/levels.json"

struct Candle: Identifiable {
    var id: Int64 { t }
    let t: Int64
    let o: Double
    let h: Double
    let l: Double
    let c: Double
    let v: Double
}

struct LevelItem: Codable, Identifiable {
    var id: String { name + String(low) + String(high) }
    let name: String
    let kind: String
    let low: Double
    let high: Double
    let note: String?
    enum CodingKeys: String, CodingKey { case name, kind, low, high, note }
    init(name: String, kind: String, low: Double, high: Double, note: String? = nil) {
        self.name = name; self.kind = kind; self.low = low; self.high = high; self.note = note
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "点位"
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? ""
        low = try c.decodeIfPresent(Double.self, forKey: .low) ?? 0
        high = try c.decodeIfPresent(Double.self, forKey: .high) ?? low
        note = try c.decodeIfPresent(String.self, forKey: .note)
    }
}

struct SessionAnalysis: Codable, Identifiable {
    var id: String { name + (time ?? "") }
    let name: String
    let time: String?
    let direction: String?
    let scenario: String?
    let event: String?
    let keyLevel: String?
    enum CodingKeys: String, CodingKey { case name, session, time, direction, scenario, event, keyLevel }
    init(name: String, time: String? = nil, direction: String? = nil, scenario: String? = nil, event: String? = nil, keyLevel: String? = nil) {
        self.name = name; self.time = time; self.direction = direction; self.scenario = scenario; self.event = event; self.keyLevel = keyLevel
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // 服务端真实字段是 session=asia/europe/us，不是 name；旧版必填 name 导致整包解码失败
        let raw = try c.decodeIfPresent(String.self, forKey: .name) ?? c.decodeIfPresent(String.self, forKey: .session) ?? ""
        switch raw {
        case "asia": name = "亚盘"
        case "europe": name = "欧盘"
        case "us": name = "美盘"
        case "review": name = "复盘"
        default: name = raw
        }
        time = try c.decodeIfPresent(String.self, forKey: .time)
        direction = try c.decodeIfPresent(String.self, forKey: .direction)
        scenario = try c.decodeIfPresent(String.self, forKey: .scenario)
        event = try c.decodeIfPresent(String.self, forKey: .event)
        keyLevel = try c.decodeIfPresent(String.self, forKey: .keyLevel)
    }
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(time, forKey: .time)
        try c.encodeIfPresent(direction, forKey: .direction)
        try c.encodeIfPresent(scenario, forKey: .scenario)
        try c.encodeIfPresent(event, forKey: .event)
        try c.encodeIfPresent(keyLevel, forKey: .keyLevel)
    }
}

struct LevelIssue: Codable, Identifiable {
    var id: String { date + "|" + (slot ?? "") + "|" + updatedAt }
    let date: String
    let direction: String
    let scenario: String
    let event: String
    let updatedAt: String
    let levels: [LevelItem]
    let title: String?
    let sessions: [SessionAnalysis]?
    let reviewText: String?
    let mondayText: String?
    let reportType: String?
    let slot: String?
    let kind: String?
    let targetDate: String?

    enum CodingKeys: String, CodingKey {
        case date, direction, scenario, event, updatedAt, levels, title, sessions, reportType, slot, kind, targetDate, report
        case reviewText = "review"
        case mondayText = "monday"
    }

    init(date: String, direction: String, scenario: String, event: String, updatedAt: String, levels: [LevelItem], title: String? = nil, sessions: [SessionAnalysis]? = nil, reviewText: String? = nil, mondayText: String? = nil, reportType: String? = nil, slot: String? = nil, kind: String? = nil, targetDate: String? = nil) {
        self.date = date; self.direction = direction; self.scenario = scenario; self.event = event
        self.updatedAt = updatedAt; self.levels = levels; self.title = title; self.sessions = sessions
        self.reviewText = reviewText; self.mondayText = mondayText; self.reportType = reportType
        self.slot = slot; self.kind = kind; self.targetDate = targetDate
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = try c.decodeIfPresent(String.self, forKey: .date) ?? ""
        direction = try c.decodeIfPresent(String.self, forKey: .direction) ?? ""
        scenario = try c.decodeIfPresent(String.self, forKey: .scenario) ?? ""
        event = try c.decodeIfPresent(String.self, forKey: .event) ?? ""
        updatedAt = try c.decodeIfPresent(String.self, forKey: .updatedAt) ?? ""
        levels = try c.decodeIfPresent([LevelItem].self, forKey: .levels) ?? []
        title = try c.decodeIfPresent(String.self, forKey: .title)
        sessions = try c.decodeIfPresent([SessionAnalysis].self, forKey: .sessions)
        // 服务端复盘字段是 report，旧版只认 review
        let reportVal = try c.decodeIfPresent(String.self, forKey: .report)
        let reviewVal = try c.decodeIfPresent(String.self, forKey: .reviewText)
        reviewText = (reviewVal?.isEmpty == false) ? reviewVal : ((reportVal?.isEmpty == false) ? reportVal : nil)
        mondayText = try c.decodeIfPresent(String.self, forKey: .mondayText)
        reportType = try c.decodeIfPresent(String.self, forKey: .reportType)
        slot = try c.decodeIfPresent(String.self, forKey: .slot)
        kind = try c.decodeIfPresent(String.self, forKey: .kind)
        targetDate = try c.decodeIfPresent(String.self, forKey: .targetDate)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(date, forKey: .date); try c.encode(direction, forKey: .direction)
        try c.encode(scenario, forKey: .scenario); try c.encode(event, forKey: .event)
        try c.encode(updatedAt, forKey: .updatedAt); try c.encode(levels, forKey: .levels)
        try c.encodeIfPresent(title, forKey: .title); try c.encodeIfPresent(sessions, forKey: .sessions)
        try c.encodeIfPresent(reviewText, forKey: .reviewText); try c.encodeIfPresent(mondayText, forKey: .mondayText)
        try c.encodeIfPresent(reportType, forKey: .reportType); try c.encodeIfPresent(slot, forKey: .slot)
        try c.encodeIfPresent(kind, forKey: .kind); try c.encodeIfPresent(targetDate, forKey: .targetDate)
    }
}

struct LevelsPayload: Codable {
    let generatedAt: String?
    let issues: [LevelIssue]
}

struct ChartPeriod: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let peiod: Int
    let num: Int
    let seconds: Int64
}

let chartPeriods: [ChartPeriod] = [
    ChartPeriod(name: "15分", peiod: 0, num: 15, seconds: 900),
    ChartPeriod(name: "1时", peiod: 1, num: 1, seconds: 3600),
    ChartPeriod(name: "4时", peiod: 1, num: 4, seconds: 14400),
    ChartPeriod(name: "日线", peiod: 2, num: 1, seconds: 86400),
]

let seedIssues: [LevelIssue] = [
    LevelIssue(
        date: "2026-12-23",
        direction: "偏空，反弹修复",
        scenario: "现价在3600分界上方震荡修复，站稳3618-3630才看3660；跌回3600下方转弱，先看3582，跌破再看3568，数据前不追单。",
        event: "北京时间21:30 美国11月核心PCE物价指数环比（预期+0.2%）及三季度GDP终值",
        updatedAt: "2026-12-23T13:24:31.534Z",
        levels: [
            LevelItem(name: "多空分界", kind: "pivot", low: 3600, high: 3600, note: "日枢轴3599附近，叠加3600整数关口"),
            LevelItem(name: "阻力一", kind: "resistance", low: 3618, high: 3630, note: "今日高点上方反弹压力区"),
            LevelItem(name: "阻力二", kind: "resistance", low: 3660, high: 3661, note: "日枢轴第二阻力R2附近"),
            LevelItem(name: "支撑一", kind: "support", low: 3582, high: 3583, note: "今日日内低点附近"),
            LevelItem(name: "支撑二", kind: "support", low: 3567, high: 3568, note: "昨日低点及日枢轴第一支撑S1附近"),
        ]
    )
]

@MainActor
final class LevelsStore: ObservableObject {
    @Published var candles: [Candle] = []
    @Published var bid: Double = 0
    @Published var ask: Double = 0
    @Published var period: ChartPeriod = chartPeriods[0]
    @Published var issues: [LevelIssue] = seedIssues
    @Published var selectedDate: String = "2026-12-23"
    @Published var showHistory: Bool = true
    @Published var status: String = "加载中…"
    @Published var levelsStatus: String = "内置点位，点更新拉最新"
    @Published var updating: Bool = false
    @Published var quoteUpdatedAt: Date? = nil

    var midPrice: Double {
        if bid > 0 && ask > 0 { return (bid + ask) / 2 }
        return candles.last?.c ?? 0
    }

    var selectedIssue: LevelIssue? {
        issues.filter { $0.date == selectedDate }.sorted { $0.updatedAt > $1.updatedAt }.first ?? issues.first
    }

    private var quoteTask: Task<Void, Never>?

    func start() {
        loadCachedLevels()
        quoteTask?.cancel()
        quoteTask = Task { [weak self] in
            guard let self else { return }
            await self.updateLevels()
            await self.loadCandles()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                await self.refreshQuote()
            }
        }
    }

    func switchPeriod(_ p: ChartPeriod) {
        period = p
        candles = []
        status = "加载中…"
        Task { await loadCandles() }
    }

    // MARK: 点位联网更新

    func loadCachedLevels() {
        guard let data = UserDefaults.standard.data(forKey: levelsCacheKey),
              let payload = try? JSONDecoder().decode(LevelsPayload.self, from: data),
              !payload.issues.isEmpty else { return }
        applyIssues(payload.issues)
        levelsStatus = "已载入本地缓存点位"
    }

    func applyIssues(_ list: [LevelIssue]) {
        let sorted = list.sorted { $0.updatedAt > $1.updatedAt }
        issues = sorted
        if let first = sorted.first {
            selectedDate = first.date
        }
    }

    func updateLevels() async {
        updating = true
        defer { updating = false }
        var lastError = ""
        for baseString in [levelsURLString, levelsFallbackURLString, levelsRawFallbackURLString] {
            guard let base = URL(string: baseString) else { continue }
            var comps = URLComponents(url: base, resolvingAgainstBaseURL: false)
            comps?.queryItems = [URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970)))]
            guard let url = comps?.url else { continue }
            var req = URLRequest(url: url, timeoutInterval: 15)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                guard code == 200 else { lastError = "HTTP\(code)"; continue }
                let payload = try JSONDecoder().decode(LevelsPayload.self, from: data)
                guard !payload.issues.isEmpty else { lastError = "点位为空"; continue }
                UserDefaults.standard.set(data, forKey: levelsCacheKey)
                applyIssues(payload.issues)
                let latest = payload.issues.sorted { $0.updatedAt > $1.updatedAt }.first
                levelsStatus = "点位已更新，最新 \(latest?.date ?? "")"
                return
            } catch {
                lastError = String(describing: error)
                continue
            }
        }
        levelsStatus = "点位更新失败（\(lastError.prefix(80))），显示缓存"
    }

    // MARK: 法布K线（只用法布）

    private func fetchFabu(beginMs: Int64, size: Int) async -> (candles: [Candle], bid: Double, ask: Double)? {
        guard let url = URL(string: "https://api.fastbull.cn/fastbull-quotes-service/api/v2/postCt4Kline") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        req.setValue("https://www.fastbull.cn", forHTTPHeaderField: "Origin")
        req.setValue("https://www.fastbull.cn/", forHTTPHeaderField: "Referer")
        req.setValue("FB", forHTTPHeaderField: "dataPlatform")
        let payload: [String: Any] = [
            "beginTimestamp": beginMs, "marketType": "8500",
            "peiod": period.peiod, "periodNum": period.num,
            "size": size, "symbol": "XAUUSD", "exType": 0, "type": 1,
            "symbolId": "8500_XAUUSD",
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let bodyStr = root["bodyMessage"] as? String,
              let bodyData = bodyStr.data(using: .utf8),
              let body = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any]
        else { return nil }
        func doubles(_ key: String) -> [Double] {
            (body[key] as? [Any] ?? []).map { ($0 as? NSNumber)?.doubleValue ?? Double("\($0)") ?? 0 }
        }
        let ts = (body["t"] as? [Any] ?? []).map { Int64("\($0)") ?? 0 }
        let oArr = doubles("o"), hArr = doubles("h"), lArr = doubles("l"), cArr = doubles("c"), vArr = doubles("v")
        var out: [Candle] = []
        for i in 0..<ts.count where i < oArr.count && i < hArr.count && i < lArr.count && i < cArr.count {
            out.append(Candle(t: ts[i], o: oArr[i], h: hArr[i], l: lArr[i], c: cArr[i], v: i < vArr.count ? vArr[i] : 0))
        }
        out.sort { $0.t < $1.t }
        let askV = (body["askPrice"] as? NSNumber)?.doubleValue ?? 0
        let bidV = (body["bidPrice"] as? NSNumber)?.doubleValue ?? 0
        return (out, bidV, askV)
    }

    func loadCandles() async {
        let size = 2000
        let nowSec = Int64(Date().timeIntervalSince1970)
        let beginMs = (nowSec - period.seconds * Int64(size)) * 1000
        if let r = await fetchFabu(beginMs: beginMs, size: size), !r.candles.isEmpty {
            candles = r.candles
            if r.bid > 0 { bid = r.bid }
            if r.ask > 0 { ask = r.ask }
            if bid > 0 && ask > 0 { quoteUpdatedAt = Date() }
            status = "法布K线 \(r.candles.count) 根（延迟约10-20分钟）"
            extendWithLivePrice()
        } else {
            status = "K线加载失败，下拉或点更新重试"
        }
    }

    func refreshQuote() async {
        let nowSec = Int64(Date().timeIntervalSince1970)
        let beginMs = (nowSec - period.seconds * 5) * 1000
        if let r = await fetchFabu(beginMs: beginMs, size: 5) {
            if r.bid > 0 { bid = r.bid }
            if r.ask > 0 { ask = r.ask }
            if bid > 0 && ask > 0 { quoteUpdatedAt = Date() }
            extendWithLivePrice()
        }
    }

    // 最新价实时续接：把实时中间价续到最后一根/新一根
    func extendWithLivePrice() {
        let mid = midPrice
        guard mid > 0, var last = candles.last else { return }
        let nowSec = Int64(Date().timeIntervalSince1970)
        let bucket = (nowSec / period.seconds) * period.seconds
        if bucket > last.t {
            candles.append(Candle(t: bucket, o: mid, h: mid, l: mid, c: mid, v: 0))
        } else {
            last = Candle(t: last.t, o: last.o, h: max(last.h, mid), l: min(last.l, mid), c: mid, v: last.v)
            candles[candles.count - 1] = last
        }
    }
}

func levelColor(_ kind: String) -> Color {
    switch kind {
    case "resistance": return Color.green
    case "support": return Color.red
    default: return Color.yellow
    }
}

func fmtPrice(_ v: Double) -> String {
    String(format: "%.2f", v)
}

func quoteTimeText(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm:ss"
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    return f.string(from: date)
}

func distanceText(level: LevelItem, mid: Double) -> String {
    guard mid > 0 else { return "" }
    if mid >= level.low && mid <= level.high { return "现价在此区" }
    let target = mid < level.low ? level.low : level.high
    let diff = target - mid
    return "离现价\(diff > 0 ? "+" : "")\(String(format: "%.2f", diff))点"
}

func fmtTime(_ sec: Int64) -> String {
    let f = DateFormatter()
    f.dateFormat = "MM-dd HH:mm"
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    return f.string(from: Date(timeIntervalSince1970: TimeInterval(sec)))
}

func parseDate(_ text: String) -> Date? {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    return f.date(from: text)
}

func dateText(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    return f.string(from: date)
}

func isWeekendDate(_ text: String) -> Bool {
    guard let d = parseDate(text) else { return false }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone.current
    let wd = cal.component(.weekday, from: d)
    return wd == 1 || wd == 7
}

struct ContentView: View {
    @StateObject var store = LevelsStore()
    @State var visibleBars: Double = 120
    @State var offsetBars: Double = 0
    @State var yScale: Double = 1
    @State var crosshair: CGPoint? = nil
    @State var dragStartOffset: Double = 0
    @State var dragStartBars: Double = 120
    @State var dragStartYScale: Double = 1
    @State var pinchStartBars: Double = 120
    @State var calendarMonth: Date = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                headerView
                updateButton
                periodBar
                chartView
                sessionSection
                calendarSection
                issueList
                Text("K线只用法布 FastBull 现货黄金，延迟约10-20分钟，现价为法布实时买卖中间价每2-3秒刷新、最后一根K线实时续接。一天更新4次（北京时间）：08:10亚盘、14:30欧盘、20:00美盘、次日05:20复盘。周六周日为复盘报告+周一分析。打开App点「更新点位」即可。")
                    .font(.footnote)
                    .foregroundColor(.gray)
            }
            .padding(12)
        }
        .background(Color.black)
        .foregroundColor(.white)
        .onAppear { store.start() }
    }

    var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("黄金每日点位").font(.title2).bold()
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(store.midPrice > 0 ? fmtPrice(store.midPrice) : "--")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.yellow)
                    Text(store.bid > 0 && store.ask > 0 ? "现货实时 买\(fmtPrice(store.bid)) 卖\(fmtPrice(store.ask))" : "现货实时价加载中")
                        .font(.caption2).foregroundColor(.gray)
                    Text(store.quoteUpdatedAt.map { "更新 \(quoteTimeText($0)) · 每2-3秒" } ?? "等待实时价")
                        .font(.caption2).foregroundColor(.gray)
                }
            }
            Text("更新：08:10亚盘 · 14:30欧盘 · 20:00美盘 · 次日05:20复盘")
                .font(.caption).foregroundColor(.yellow)
            if let issue = store.selectedIssue {
                if isWeekendDate(issue.date) || issue.reportType == "weekend" {
                    Text("复盘报告").font(.headline).foregroundColor(.yellow)
                }
                Text("\(issue.date) · \(issue.title ?? issue.direction)")
                    .font(.subheadline).bold()
                Text(issue.scenario).font(.footnote)
                Text(issue.event).font(.footnote).foregroundColor(.orange)
                Text("点位更新于 \(issue.updatedAt) · \(store.levelsStatus)")
                    .font(.caption).foregroundColor(.gray)
            }
            Text(store.status).font(.caption).foregroundColor(.gray)
        }
    }

    var updateButton: some View {
        Button(action: {
            Task {
                await store.updateLevels()
                await store.loadCandles()
            }
        }) {
            Text(store.updating ? "更新中…" : "更新点位")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.yellow)
                .foregroundColor(.black)
                .cornerRadius(10)
        }
        .disabled(store.updating)
    }

    var periodBar: some View {
        HStack(spacing: 8) {
            ForEach(chartPeriods) { p in
                Button(p.name) { store.switchPeriod(p) }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(store.period == p ? Color.yellow : Color.gray.opacity(0.3))
                    .foregroundColor(store.period == p ? Color.black : Color.white)
                    .cornerRadius(8)
            }
            Spacer()
            Button(store.showHistory ? "历史线开" : "历史线关") {
                store.showHistory.toggle()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.gray.opacity(0.3))
            .cornerRadius(8)
            Button("回到最新") {
                visibleBars = 120
                offsetBars = 0
                yScale = 1
                crosshair = nil
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.gray.opacity(0.3))
            .cornerRadius(8)
        }
        .font(.footnote)
    }

    // 可见K线窗口：offsetBars>0 看历史，<0 右边空白
    func windowCandles() -> [Candle] {
        let total = store.candles.count
        guard total > 0 else { return [] }
        let count = max(15, min(800, Int(visibleBars)))
        var end = total - Int(offsetBars)
        if end > total + 60 { end = total + 60 }
        if end < count { end = count }
        let start = max(0, end - count)
        let realEnd = min(total, end)
        guard start < realEnd else { return [] }
        return Array(store.candles[start..<realEnd])
    }

    // 图表价格范围：含选中点位，计算移出 ViewBuilder（闭包内不能用 for 循环改变量）
    func chartPriceRange(bars: [Candle]) -> (lo: Double, hi: Double) {
        var lo = bars.map { $0.l }.min() ?? 0
        var hi = bars.map { $0.h }.max() ?? 1
        if let issue = store.selectedIssue {
            for lv in issue.levels {
                lo = min(lo, lv.low)
                hi = max(hi, lv.high)
            }
        }
        if hi <= lo { hi = lo + 1 }
        let pad = (hi - lo) * 0.06
        lo -= pad
        hi += pad
        return (lo: lo, hi: hi)
    }

    var chartView: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height: CGFloat = 420
            let axisW: CGFloat = 64
            let plotW = max(50, width - axisW)
            let bars = windowCandles()
            let count = max(15, min(800, Int(visibleBars)))
            let slotW = plotW / CGFloat(count)
            let blankSlots = max(0, count - bars.count)
            let range = chartPriceRange(bars: bars)
            let lo = range.lo
            let hi = range.hi
            let midP = (lo + hi) / 2
            let half = (hi - lo) / 2 / max(0.3, min(4, yScale))
            let pLo = midP - half
            let pHi = midP + half
            let yFor: (Double) -> CGFloat = { price in
                CGFloat((pHi - price) / (pHi - pLo)) * height
            }
            ZStack(alignment: .topLeading) {
                Canvas { ctx, size in
                    // 历史点位（变淡，带日期在列表对应）
                    if store.showHistory {
                        for issue in store.issues where issue.date != store.selectedDate {
                            for lv in issue.levels {
                                let y1 = yFor(lv.high)
                                let y2 = yFor(lv.low)
                                let rect = CGRect(x: 0, y: min(y1, y2), width: plotW, height: max(1, abs(y2 - y1)))
                                ctx.fill(Path(rect), with: .color(levelColor(lv.kind).opacity(0.08)))
                            }
                        }
                    }
                    // 当天/选中点位色带+线
                    if let issue = store.selectedIssue {
                        for lv in issue.levels {
                            let y1 = yFor(lv.high)
                            let y2 = yFor(lv.low)
                            let rect = CGRect(x: 0, y: min(y1, y2), width: plotW, height: max(1.5, abs(y2 - y1)))
                            ctx.fill(Path(rect), with: .color(levelColor(lv.kind).opacity(0.22)))
                            var line = Path()
                            line.move(to: CGPoint(x: 0, y: y1))
                            line.addLine(to: CGPoint(x: plotW, y: y1))
                            ctx.stroke(line, with: .color(levelColor(lv.kind)), lineWidth: 1.2)
                        }
                    }
                    // K线
                    for (i, c) in bars.enumerated() {
                        let x = CGFloat(i) * slotW + slotW / 2
                        let up = c.c >= c.o
                        let col = up ? Color.red : Color.green
                        var wick = Path()
                        wick.move(to: CGPoint(x: x, y: yFor(c.h)))
                        wick.addLine(to: CGPoint(x: x, y: yFor(c.l)))
                        ctx.stroke(wick, with: .color(col), lineWidth: 1)
                        let yO = yFor(c.o)
                        let yC = yFor(c.c)
                        let bodyRect = CGRect(x: x - max(1, slotW * 0.32), y: min(yO, yC),
                                              width: max(2, slotW * 0.64), height: max(1, abs(yC - yO)))
                        ctx.fill(Path(bodyRect), with: .color(col))
                    }
                    // 现价线
                    if store.midPrice > 0 {
                        let y = yFor(store.midPrice)
                        var line = Path()
                        line.move(to: CGPoint(x: 0, y: y))
                        line.addLine(to: CGPoint(x: plotW, y: y))
                        ctx.stroke(line, with: .color(Color.yellow.opacity(0.8)),
                                   style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    }
                    // 十字线
                    if let cp = crosshair {
                        var vLine = Path()
                        vLine.move(to: CGPoint(x: cp.x, y: 0))
                        vLine.addLine(to: CGPoint(x: cp.x, y: height))
                        ctx.stroke(vLine, with: .color(Color.white.opacity(0.6)), lineWidth: 1)
                        var hLine = Path()
                        hLine.move(to: CGPoint(x: 0, y: cp.y))
                        hLine.addLine(to: CGPoint(x: plotW, y: cp.y))
                        ctx.stroke(hLine, with: .color(Color.white.opacity(0.6)), lineWidth: 1)
                    }
                    _ = blankSlots
                    _ = size
                }
                .frame(width: width, height: height)
                // 右侧点位标签
                if let issue = store.selectedIssue {
                    ForEach(issue.levels) { lv in
                        Text("\(lv.name) \(fmtPrice(lv.low))\(lv.high != lv.low ? "-\(fmtPrice(lv.high))" : "")")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(levelColor(lv.kind))
                            .foregroundColor(.black)
                            .cornerRadius(4)
                            .position(x: plotW + axisW / 2, y: max(10, min(height - 10, yFor((lv.low + lv.high) / 2))))
                    }
                }
                if store.midPrice > 0 {
                    Text(fmtPrice(store.midPrice))
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                        .background(Color.yellow)
                        .foregroundColor(.black)
                        .cornerRadius(4)
                        .position(x: plotW + axisW / 2, y: max(10, min(height - 10, yFor(store.midPrice))))
                }
                if let cp = crosshair {
                    let price = pHi - Double(cp.y / height) * (pHi - pLo)
                    let idx = Int(cp.x / slotW)
                    let timeText = (idx >= 0 && idx < bars.count) ? fmtTime(bars[idx].t) : ""
                    Text("\(timeText)  \(fmtPrice(price))")
                        .font(.caption).bold()
                        .padding(6)
                        .background(Color.white)
                        .foregroundColor(.black)
                        .cornerRadius(6)
                        .position(x: min(max(70, cp.x), width - 70), y: 22)
                }
                // 手势层：图上拖动平移/长按十字线，右边价格轴拖纵轴，底部时间轴拖横轴
                Color.clear
                    .frame(width: plotW, height: height - 28)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                if crosshair != nil {
                                    crosshair = value.location
                                } else {
                                    let deltaBars = Double(value.translation.width / slotW)
                                    offsetBars = dragStartOffset + deltaBars
                                    let maxOff = Double(max(0, store.candles.count - 15))
                                    offsetBars = max(-60, min(maxOff, offsetBars))
                                }
                            }
                            .onEnded { _ in dragStartOffset = offsetBars }
                    )
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.35)
                            .onEnded { _ in
                                if crosshair == nil {
                                    crosshair = CGPoint(x: plotW / 2, y: height / 2)
                                }
                            }
                    )
                    .simultaneousGesture(
                        MagnificationGesture()
                            .onChanged { value in
                                visibleBars = max(15, min(800, pinchStartBars / Double(value)))
                            }
                            .onEnded { _ in pinchStartBars = visibleBars }
                    )
                    .onTapGesture(count: 2) {
                        crosshair = nil
                        offsetBars = 0
                        visibleBars = 120
                        yScale = 1
                    }
                // 右边价格轴：上下拖缩放纵轴
                Color.clear
                    .frame(width: axisW, height: height - 28)
                    .offset(x: plotW)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                yScale = max(0.3, min(4, dragStartYScale * exp(Double(-value.translation.height) / 180)))
                            }
                            .onEnded { _ in dragStartYScale = yScale }
                    )
                // 底部时间轴：左右拉紧松K线
                VStack {
                    Spacer()
                    HStack {
                        Text(bars.first.map { fmtTime($0.t) } ?? "").font(.caption2)
                        Spacer()
                        Text("← 时间轴左右拉紧松K线 →").font(.caption2).foregroundColor(.gray)
                        Spacer()
                        Text(bars.last.map { fmtTime($0.t) } ?? "").font(.caption2)
                    }
                    .frame(width: plotW, height: 28)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                visibleBars = max(15, min(800, dragStartBars * exp(Double(-value.translation.width) / 220)))
                            }
                            .onEnded { _ in dragStartBars = visibleBars }
                    )
                }
                .frame(width: width, height: height)
            }
            .frame(width: width, height: height)
            .background(Color(red: 0.05, green: 0.08, blue: 0.14))
            .cornerRadius(10)
            .clipped()
        }
        .frame(height: 420)
    }

    var sessionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(isWeekendDate(store.selectedDate) ? "复盘报告 · 周一分析" : "亚盘 / 欧盘 / 美盘分别分析").font(.headline)
            if let issue = store.selectedIssue {
                if isWeekendDate(issue.date) || issue.reportType == "weekend" {
                    Text(issue.reviewText ?? issue.scenario).font(.footnote)
                    Text("周一分析").font(.subheadline).bold().foregroundColor(.yellow)
                    Text(issue.mondayText ?? "周一分析待周末复盘更新后显示，点「更新点位」拉最新。").font(.footnote)
                }
                let defaults: [(String, String)] = [("亚盘", "08:10"), ("欧盘", "14:30"), ("美盘", "20:00"), ("复盘", "次日05:20")]
                ForEach(defaults, id: \.0) { pair in
                    let found = issue.sessions?.first(where: { $0.name.contains(pair.0) })
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(pair.0).bold().foregroundColor(.yellow)
                            Text(found?.time ?? pair.1).font(.caption).foregroundColor(.gray)
                            Spacer()
                            Text(found?.direction ?? "待更新").font(.footnote).bold()
                        }
                        if let kl = found?.keyLevel, !kl.isEmpty {
                            Text(kl).font(.caption).foregroundColor(.yellow)
                        }
                        Text(found?.scenario ?? "该时段分析到点更新后显示，点「更新点位」拉最新。").font(.footnote)
                        if let ev = found?.event, !ev.isEmpty {
                            Text(ev).font(.caption).foregroundColor(.orange)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.gray.opacity(0.15))
                    .cornerRadius(10)
                }
                if let review = issue.reviewText, !isWeekendDate(issue.date) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("当日复盘").bold().foregroundColor(.yellow)
                        Text(review).font(.footnote)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.yellow.opacity(0.12))
                    .cornerRadius(10)
                }
            }
        }
    }

    var calendarSection: some View {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone.current
        let comps = cal.dateComponents([.year, .month], from: calendarMonth)
        let firstDay = cal.date(from: comps) ?? calendarMonth
        let dayCount = cal.range(of: .day, in: .month, for: firstDay)?.count ?? 30
        let firstWeekday = cal.component(.weekday, from: firstDay)
        let blanks = firstWeekday - 1
        let issueDates = Set(store.issues.map { $0.date })
        let monthTitle: String = {
            let f = DateFormatter()
            f.dateFormat = "yyyy年M月"
            f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            return f.string(from: firstDay)
        }()
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("日历（点日期看当日分析）").font(.headline)
                Spacer()
                Button("上月") {
                    calendarMonth = cal.date(byAdding: .month, value: -1, to: firstDay) ?? firstDay
                }
                Text(monthTitle).font(.subheadline).bold()
                Button("下月") {
                    calendarMonth = cal.date(byAdding: .month, value: 1, to: firstDay) ?? firstDay
                }
            }
            .font(.footnote)
            HStack(spacing: 4) {
                ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { w in
                    Text(w).font(.caption).foregroundColor(.gray)
                        .frame(maxWidth: .infinity)
                }
            }
            let totalCells = blanks + dayCount
            let rows = (totalCells + 6) / 7
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { col in
                        let idx = row * 7 + col
                        let dayNum = idx - blanks + 1
                        if dayNum >= 1 && dayNum <= dayCount {
                            let cellDate = cal.date(byAdding: .day, value: dayNum - 1, to: firstDay) ?? firstDay
                            let cellText = dateText(cellDate)
                            let hasIssue = issueDates.contains(cellText)
                            Button(action: {
                                if hasIssue {
                                    store.selectedDate = cellText
                                }
                            }) {
                                VStack(spacing: 1) {
                                    Text("\(dayNum)").font(.footnote).bold()
                                    Circle()
                                        .fill(hasIssue ? Color.yellow : Color.clear)
                                        .frame(width: 5, height: 5)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .background(cellText == store.selectedDate ? Color.yellow : Color.gray.opacity(hasIssue ? 0.3 : 0.12))
                                .foregroundColor(cellText == store.selectedDate ? Color.black : Color.white)
                                .cornerRadius(8)
                            }
                        } else {
                            Color.clear.frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                    }
                }
            }
            Text("黄点=有分析，点日期直接跳转当日点位/三盘分析/复盘。").font(.caption).foregroundColor(.gray)
        }
    }

    var issueList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("全部历史点位（点日期高亮）").font(.headline)
            ForEach(store.issues) { issue in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(issue.date).bold()
                        Text(issue.direction).font(.footnote)
                        Spacer()
                        if issue.date == store.selectedDate {
                            Text("当前").font(.caption).bold()
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.yellow).foregroundColor(.black).cornerRadius(4)
                        }
                    }
                    ForEach(issue.levels) { lv in
                        HStack(spacing: 6) {
                            Circle().fill(levelColor(lv.kind)).frame(width: 8, height: 8)
                            Text("\(lv.name) \(fmtPrice(lv.low))\(lv.high != lv.low ? "-\(fmtPrice(lv.high))" : "")")
                                .font(.footnote)
                            if issue.date == store.selectedDate && store.midPrice > 0 {
                                Text(distanceText(level: lv, mid: store.midPrice))
                                    .font(.caption).bold().foregroundColor(.yellow)
                            }
                            if let note = lv.note {
                                Text(note).font(.caption).foregroundColor(.gray)
                            }
                        }
                    }
                    Text("更新于 \(issue.updatedAt)").font(.caption2).foregroundColor(.gray)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(issue.date == store.selectedDate ? Color.yellow.opacity(0.15) : Color.gray.opacity(0.15))
                .cornerRadius(10)
                .onTapGesture { store.selectedDate = issue.date }
            }
        }
    }
}

@main
struct GoldDailyLevelsApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

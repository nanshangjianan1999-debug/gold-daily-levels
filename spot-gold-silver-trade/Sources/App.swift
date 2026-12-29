import SwiftUI
import Foundation
import UIKit

// 淑楠现货金银交易构建5：三源直拉行情（金十主/法布备/东财备，哪个出问题
// 自动切下一个，黄金白银独立报价、1分钟K线北京时间桶对齐缺根自动补），
// 价格新鲜才显示可交易、过期明示不可开单；账户/持仓/日志照常拉中转
// trade.json 每15秒自动刷新。打开自动查更新清单自动弹，只推最新。
// 只读展示模拟纸面交易，不接真实券商、不下真单。拉不到显示缓存和错误，不编数。

let tradeURLString = "https://gold-levels.shunan.workers.dev/trade.json"
let tradeCacheKey = "spot_trade_cache_v1"
let tradeCacheDateKey = "spot_trade_cache_date_v1"
let initialCapital: Double = 20000
let defaultDailyTarget: Double = 5000
let autoRefreshSeconds: UInt64 = 15
let freshQuoteSeconds: TimeInterval = 45 // 价格新鲜才可交易，超过明示过期

struct Candle: Identifiable {
    var id: Int64 { t }
    let t: Int64
    let o: Double
    let h: Double
    let l: Double
    let c: Double
    let v: Double
}

// 三源直拉的单品种实时行情（金银独立，互不串源）
struct LiveQuote {
    let symbol: String
    var bid: Double = 0
    var ask: Double = 0
    var latest: Double = 0
    var at: Date? = nil
    var source: String = "金十主源"
    var candles: [Candle] = [] // 1分钟K（对齐补缺后）
    var missingMinutes: Int = 0 // 近段仍缺的1分钟根数（休市大缺口不计）
    var price: Double { latest > 0 ? latest : (bid > 0 && ask > 0 ? (bid + ask) / 2 : max(bid, ask)) }
    var ageSeconds: Int? { at.map { max(0, Int(Date().timeIntervalSince($0))) } }
    var isFresh: Bool {
        guard let at, price > 0 else { return false }
        return Date().timeIntervalSince(at) <= freshQuoteSeconds
    }
}

// MARK: - 宽容解析（服务端字段名有多种写法时都能读，读不到就显示 --，不编数）

func asDict(_ value: Any?) -> [String: Any]? {
    if let d = value as? [String: Any] { return d }
    if let d = value as? NSDictionary {
        var out: [String: Any] = [:]
        for (k, v) in d { if let ks = k as? String { out[ks] = v } }
        return out
    }
    return nil
}

func asArray(_ value: Any?) -> [[String: Any]] {
    guard let arr = value as? [Any] else { return [] }
    return arr.compactMap { asDict($0) }
}

func pick(_ dict: [String: Any], _ keys: [String]) -> Any? {
    for k in keys {
        if let v = dict[k], !(v is NSNull) { return v }
    }
    // 大小写不敏感兜底
    let lowered = Dictionary(dict.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { a, _ in a })
    for k in keys {
        if let v = lowered[k.lowercased()], !(v is NSNull) { return v }
    }
    return nil
}

func num(_ dict: [String: Any], _ keys: [String]) -> Double? {
    guard let v = pick(dict, keys) else { return nil }
    if let n = v as? NSNumber { return n.doubleValue }
    if let s = v as? String {
        let cleaned = s.replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: "%", with: "")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }
    return nil
}

func str(_ dict: [String: Any], _ keys: [String]) -> String? {
    guard let v = pick(dict, keys) else { return nil }
    if let s = v as? String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
    if let n = v as? NSNumber { return n.stringValue }
    return nil
}

func boolVal(_ dict: [String: Any], _ keys: [String]) -> Bool? {
    guard let v = pick(dict, keys) else { return nil }
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    if let s = v as? String {
        switch s.lowercased() {
        case "true", "1", "yes", "open", "opened", "开市", "开盘": return true
        case "false", "0", "no", "closed", "close", "休市", "停盘", "收市": return false
        default: return nil
        }
    }
    return nil
}

struct QuoteInfo: Identifiable {
    var id: String { symbol }
    let symbol: String
    let name: String
    let price: Double?
    let bid: Double?
    let ask: Double?
    let change: Double?
    let changePercent: Double?
    let updatedAt: String?
}

struct PositionInfo: Identifiable {
    let id: String
    let symbol: String
    let name: String
    let direction: String
    let lots: Double?
    let entry: Double?
    let stopLoss: Double?
    let initialStopLoss: Double?
    let breakeven: Bool?
    let trailingStop: Double?
    let takeProfit1: Double?
    let takeProfit2: Double?
    let takeProfit3: Double?
    let currentPrice: Double?
    let floatingProfit: Double?
    let openTime: String?
    let status: String?
    let note: String?
}

struct LogInfo: Identifiable {
    let id: String
    let time: String?
    let title: String
    let detail: String?
    let profit: Double?
}

struct DailyRecord: Identifiable {
    var id: String { date }
    let date: String
    let profit: Double?
    let balance: Double?
}

struct TradeSnapshot {
    var balance: Double?
    var equity: Double?
    var initialBalance: Double?
    var dailyProfit: Double?
    var dailyTarget: Double?
    var dailyRemaining: Double?
    var totalProfit: Double?
    var marketText: String?
    var marketOpen: Bool?
    var marketNote: String?
    var nextOpen: String?
    var serverUpdatedAt: String?
    var quotes: [QuoteInfo] = []
    var positions: [PositionInfo] = []
    var logs: [LogInfo] = []
    var dailyRecords: [DailyRecord] = []
    var rawTopKeys: [String] = []
}

func parseQuote(symbol: String, name: String, dict: [String: Any]) -> QuoteInfo {
    QuoteInfo(
        symbol: symbol,
        name: str(dict, ["name", "label"]) ?? name,
        price: num(dict, ["price", "last", "lastPrice", "currentPrice", "current", "close", "mid", "value", "现价"]),
        bid: num(dict, ["bid", "bidPrice", "sell"]),
        ask: num(dict, ["ask", "askPrice", "buy"]),
        change: num(dict, ["change", "chg", "diff", "dayChange", "涨跌"]),
        changePercent: num(dict, ["changePercent", "changePct", "pct", "percent", "dayChangePercent", "涨跌幅"]),
        updatedAt: str(dict, ["updatedAt", "time", "timestamp", "date", "at"])
    )
}

func parseSnapshot(_ root: [String: Any]) -> TradeSnapshot {
    var s = TradeSnapshot()
    s.rawTopKeys = Array(root.keys).sorted()

    let account = asDict(pick(root, ["account", "账户"])) ?? root
    s.balance = num(account, ["balance", "余额"]) ?? num(root, ["balance", "accountBalance"])
    s.equity = num(account, ["equity", "netValue", "净值"]) ?? num(root, ["equity", "netValue"])
    s.initialBalance = num(account, ["principal", "initialBalance", "initialCapital", "capital", "本金"])
        ?? num(root, ["principal", "initialBalance", "initialCapital", "capital"])
    s.totalProfit = num(account, ["totalProfit", "cumulativeProfit", "totalPnl", "累计盈利"])
        ?? num(root, ["totalProfit", "cumulativeProfit", "totalPnl"])
        ?? ((s.balance != nil && s.initialBalance != nil) ? (s.balance! - s.initialBalance!) : nil)

    // 真实结构：daily = { summary: {...}, days: [...] }，也兼容 daily 直接放字段
    let daily = asDict(pick(root, ["daily", "today", "day", "每日"])) ?? [:]
    let dailySummary = asDict(pick(daily, ["summary", "today", "current"])) ?? daily
    s.dailyProfit = num(account, ["todayPnl", "todayProfit", "dailyPnl", "dailyProfit"])
        ?? num(dailySummary, ["todayPnl", "profit", "netProfit", "pnl", "盈利", "净盈利"])
        ?? num(daily, ["todayPnl", "profit", "netProfit", "pnl"])
        ?? num(root, ["todayPnl", "dailyProfit", "todayProfit", "profitToday", "todayNetProfit", "dayProfit"])
    s.dailyTarget = num(account, ["dailyTarget", "target", "goal"])
        ?? num(dailySummary, ["dailyTarget", "target", "goal", "目标"])
        ?? num(daily, ["dailyTarget", "target", "goal"])
        ?? num(root, ["dailyTarget", "target", "goal"])
    s.dailyRemaining = num(account, ["dailyRemaining", "remaining", "remainingToTarget"])
        ?? num(dailySummary, ["remaining", "left", "remainingToTarget", "还差"])
        ?? num(daily, ["remaining", "left", "remainingToTarget"])
        ?? num(root, ["dailyRemaining", "remaining"])

    // 市场状态：对象 / 字符串 / 布尔都认
    if let m = asDict(pick(root, ["market", "marketStatus", "status"])) {
        s.marketOpen = boolVal(m, ["open", "isOpen", "trading", "开市"])
        if let closed = boolVal(m, ["closed", "isClosed", "休市"]) { s.marketOpen = !closed }
        s.marketText = str(m, ["text", "label", "name", "status", "state"])
        s.marketNote = str(m, ["note", "message", "reason", "说明"])
        s.nextOpen = str(m, ["nextOpen", "nextTradingDay", "reopenAt", "下次开市"])
    }
    if s.marketText == nil { s.marketText = str(root, ["marketStatus", "marketText", "statusText"]) }
    if s.marketOpen == nil { s.marketOpen = boolVal(root, ["marketOpen", "isOpen", "open"]) }
    if s.marketOpen == nil, let closed = boolVal(root, ["marketClosed", "isClosed", "closed"]) {
        s.marketOpen = !closed
    }
    if s.nextOpen == nil { s.nextOpen = str(root, ["nextOpen", "nextTradingDay", "nextOpenAt"]) }
    if s.marketOpen == nil { s.marketOpen = boolVal(account, ["marketOpen", "isMarketOpen", "isOpen", "trading"]) }
    if s.marketOpen == nil { s.marketOpen = boolVal(dailySummary, ["marketOpen", "isMarketOpen", "isOpen", "trading"]) }
    if s.marketText == nil { s.marketText = str(account, ["marketStatus", "marketText"]) ?? str(dailySummary, ["marketStatus", "marketText", "statusText"]) }
    if s.marketNote == nil { s.marketNote = str(dailySummary, ["note", "message", "summaryText"]) ?? str(daily, ["note", "message"]) }

    s.serverUpdatedAt = str(root, ["updatedAt", "generatedAt", "lastUpdated", "lastUpdate", "timestamp", "time", "更新时间"])

    // 行情：prices/quotes 对象或数组，或顶层 goldPrice/silverPrice
    var quotes: [QuoteInfo] = []
    if let prices = asDict(pick(root, ["prices", "quotes", "market_prices", "行情"])) {
        if let g = asDict(pick(prices, ["XAUUSD", "xauusd", "XAU", "gold", "黄金"])) {
            quotes.append(parseQuote(symbol: "XAUUSD", name: "现货黄金", dict: g))
        } else if let v = num(prices, ["XAUUSD", "gold", "黄金"]) {
            quotes.append(QuoteInfo(symbol: "XAUUSD", name: "现货黄金", price: v, bid: nil, ask: nil, change: nil, changePercent: nil, updatedAt: nil))
        }
        if let sv = asDict(pick(prices, ["XAGUSD", "xagusd", "XAG", "silver", "白银"])) {
            quotes.append(parseQuote(symbol: "XAGUSD", name: "现货白银", dict: sv))
        } else if let v = num(prices, ["XAGUSD", "silver", "白银"]) {
            quotes.append(QuoteInfo(symbol: "XAGUSD", name: "现货白银", price: v, bid: nil, ask: nil, change: nil, changePercent: nil, updatedAt: nil))
        }
    }
    if quotes.isEmpty {
        for item in asArray(pick(root, ["quotes", "prices"])) {
            let sym = (str(item, ["symbol", "code"]) ?? "").uppercased()
            if sym.contains("XAU") || sym.contains("GOLD") {
                quotes.append(parseQuote(symbol: "XAUUSD", name: "现货黄金", dict: item))
            } else if sym.contains("XAG") || sym.contains("SILVER") {
                quotes.append(parseQuote(symbol: "XAGUSD", name: "现货白银", dict: item))
            }
        }
    }
    if quotes.isEmpty {
        if let v = num(root, ["goldPrice", "xauusd", "XAUUSD"]) {
            quotes.append(QuoteInfo(symbol: "XAUUSD", name: "现货黄金", price: v, bid: nil, ask: nil, change: num(root, ["goldChange"]), changePercent: num(root, ["goldChangePercent"]), updatedAt: nil))
        }
        if let v = num(root, ["silverPrice", "xagusd", "XAGUSD"]) {
            quotes.append(QuoteInfo(symbol: "XAGUSD", name: "现货白银", price: v, bid: nil, ask: nil, change: num(root, ["silverChange"]), changePercent: num(root, ["silverChangePercent"]), updatedAt: nil))
        }
    }
    // 保证金银两行都在，缺的显示 --
    if !quotes.contains(where: { $0.symbol == "XAUUSD" }) {
        quotes.insert(QuoteInfo(symbol: "XAUUSD", name: "现货黄金", price: nil, bid: nil, ask: nil, change: nil, changePercent: nil, updatedAt: nil), at: 0)
    }
    if !quotes.contains(where: { $0.symbol == "XAGUSD" }) {
        quotes.append(QuoteInfo(symbol: "XAGUSD", name: "现货白银", price: nil, bid: nil, ask: nil, change: nil, changePercent: nil, updatedAt: nil))
    }
    s.quotes = quotes

    // 持仓
    let posRaw = asArray(pick(root, ["positions", "openPositions", "holdings", "trades", "openTrades", "持仓"]))
    s.positions = posRaw.enumerated().map { idx, p in
        let symRaw = (str(p, ["symbol", "code", "品种"]) ?? "").uppercased()
        let nameRaw = str(p, ["name", "label"]) ?? ""
        let isSilver = symRaw.contains("XAG") || symRaw.contains("SILVER") || nameRaw.contains("银")
        let symbol = symRaw.isEmpty ? (isSilver ? "XAGUSD" : "XAUUSD") : symRaw
        let name = nameRaw.isEmpty ? (isSilver ? "现货白银" : "现货黄金") : nameRaw
        var dir = str(p, ["direction", "side", "type", "方向"]) ?? "--"
        switch dir.lowercased() {
        case "long", "buy", "多", "做多", "买入": dir = "做多"
        case "short", "sell", "空", "做空", "卖出": dir = "做空"
        default: break
        }
        let entry = num(p, ["entry", "entryPrice", "openPrice", "price", "入场", "开仓价"])
        // 止盈可能是 takeProfits 数组 [tp1,tp2,tp3]
        var tpArray: [Double] = []
        if let arr = pick(p, ["takeProfits", "tps", "targets"]) as? [Any] {
            tpArray = arr.compactMap { ($0 as? NSNumber)?.doubleValue ?? Double("\($0)") }
        }
        return PositionInfo(
            id: str(p, ["id", "ticket", "orderId"]) ?? "\(idx)-\(symbol)-\(entry ?? 0)",
            symbol: symbol,
            name: name,
            direction: dir,
            lots: num(p, ["lots", "lot", "volume", "size", "quantity", "手数"]),
            entry: entry,
            // 中转字段是 stopPrice（当前止损，保本/移动后更新）+ initialStop（原止损）；
            // 旧版只认 stopLoss 导致止损行恒为 --，此处全部别名对齐。
            stopLoss: num(p, ["stopPrice", "currentStop", "currentStopLoss", "stopLoss", "stopLossPrice", "sl", "stop", "止损", "当前止损"]),
            initialStopLoss: num(p, ["initialStop", "initialStopLoss", "originalStop", "originalStopLoss", "原止损"]),
            breakeven: boolVal(p, ["breakeven", "isBreakeven", "保本"]),
            trailingStop: num(p, ["trailingStop", "trailingStopPrice", "移动止损"]),
            takeProfit1: num(p, ["takeProfit1", "tp1", "takeProfit", "tp", "止盈一", "止盈1"]) ?? (tpArray.count > 0 ? tpArray[0] : nil),
            takeProfit2: num(p, ["takeProfit2", "tp2", "止盈二", "止盈2"]) ?? (tpArray.count > 1 ? tpArray[1] : nil),
            takeProfit3: num(p, ["takeProfit3", "tp3", "止盈三", "止盈3"]) ?? (tpArray.count > 2 ? tpArray[2] : nil),
            currentPrice: num(p, ["currentPrice", "priceNow", "nowPrice", "exitPrice", "closePrice", "现价"]),
            floatingProfit: num(p, ["floatingProfit", "unrealizedProfit", "netPnl", "pnl", "profit", "realizedPnl", "浮动盈亏", "浮盈"]),
            openTime: str(p, ["openTime", "openedAt", "entryTime", "time", "createdAt", "at", "开仓时间"]),
            status: str(p, ["status", "state", "状态"]),
            note: str(p, ["note", "reason", "message", "备注"])
        )
    }

    // 日志
    let logRaw = asArray(pick(root, ["logs", "journal", "tradeLogs", "history", "records", "日志", "交易日志"]))
    s.logs = logRaw.enumerated().map { idx, l in
        let title = str(l, ["title", "message", "text", "content", "event", "action", "type", "标题", "内容"]) ?? "日志"
        let detailParts = [
            str(l, ["detail", "description", "note", "reason"]),
            str(l, ["symbol"]),
            str(l, ["direction", "side"])
        ].compactMap { $0 }.filter { $0 != title }
        return LogInfo(
            id: str(l, ["id"]) ?? "\(idx)-\(title)",
            time: str(l, ["time", "timestamp", "createdAt", "date", "at", "时间"]),
            title: title,
            detail: detailParts.isEmpty ? nil : detailParts.joined(separator: " · "),
            profit: num(l, ["profit", "netProfit", "pnl", "净盈亏", "盈亏"])
        )
    }

    // 每日盈利记录：真实结构 daily.days，也兼容顶层 days/dailyHistory
    var dailyRaw = asArray(pick(daily, ["days", "history", "records", "list"]))
    if dailyRaw.isEmpty {
        dailyRaw = asArray(pick(root, ["dailyHistory", "dailyProfits", "dailyRecords", "days"]))
    }
    s.dailyRecords = dailyRaw.compactMap { d in
        guard let date = str(d, ["date", "day", "tradeDate", "日期"]) else { return nil }
        return DailyRecord(
            date: date,
            profit: num(d, ["todayPnl", "profit", "netProfit", "pnl", "dailyPnl", "盈利"]),
            balance: num(d, ["balance", "equity", "endBalance", "余额", "净值"])
        )
    }
    return s
}

// MARK: - 格式化（红涨绿跌）

func fmtMoney(_ v: Double?) -> String {
    guard let v else { return "--" }
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.minimumFractionDigits = 2
    f.maximumFractionDigits = 2
    return (f.string(from: NSNumber(value: v)) ?? String(format: "%.2f", v))
}

func fmtSignedMoney(_ v: Double?) -> String {
    guard let v else { return "--" }
    return (v > 0 ? "+" : "") + fmtMoney(v)
}

func fmtPrice(_ v: Double?, symbol: String) -> String {
    guard let v else { return "--" }
    return symbol.contains("XAG") ? String(format: "%.3f", v) : String(format: "%.2f", v)
}

func fmtLots(_ v: Double?) -> String {
    guard let v else { return "--" }
    return v == v.rounded() ? String(format: "%.0f手", v) : String(format: "%.2f手", v)
}

func pnlColor(_ v: Double?) -> Color {
    guard let v, v != 0 else { return .primary }
    return v > 0 ? .red : .green
}

func prettyTime(_ raw: String?) -> String {
    guard let raw, !raw.isEmpty else { return "--" }
    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    var date = iso.date(from: raw)
    if date == nil {
        iso.formatOptions = [.withInternetDateTime]
        date = iso.date(from: raw)
    }
    if date == nil, let ts = Double(raw) {
        date = Date(timeIntervalSince1970: ts > 10_000_000_000 ? ts / 1000 : ts)
    }
    guard let date else { return raw }
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return f.string(from: date) + "（北京时间）"
}

func prettyLocalTime(_ date: Date?) -> String {
    guard let date else { return "--" }
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return f.string(from: date) + "（北京时间）"
}

// MARK: - 数据层

@MainActor
final class TradeStore: ObservableObject {
    @Published var snapshot: TradeSnapshot? = nil
    @Published var isLoading: Bool = false
    @Published var errorText: String? = nil
    @Published var usingCache: Bool = false
    @Published var lastFetchAt: Date? = nil
    @Published var cacheSavedAt: Date? = nil
    @Published var refreshCount: Int = 0
    @Published var hasRealData: Bool = false
    @Published var liveQuotes: [String: LiveQuote] = [
        "XAUUSD": LiveQuote(symbol: "XAUUSD"),
        "XAGUSD": LiveQuote(symbol: "XAGUSD"),
    ]
    @Published var liveStatus: String = "三源连接中…"
    @Published var sourceMode: SourceMode = SourceMode.current // 手动选源四档记住
    @Published var liveTick: Int = 0 // 每秒跳动让价格年龄/新鲜徽章实时更新

    private var inFlight = false

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = 6
        config.timeoutIntervalForResource = 8
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    init() {
        loadCache()
        if snapshot == nil {
            // 无缓存也先显示骨架（固定本金/目标为已知规则，其余 -- 不编数），不等网络
            snapshot = parseSnapshot(["account": ["principal": initialCapital, "dailyTarget": defaultDailyTarget]])
        }
    }

    func loadCache() {
        guard let data = UserDefaults.standard.data(forKey: tradeCacheKey),
              let obj = try? JSONSerialization.jsonObject(with: data),
              let root = asDict(obj) else { return }
        snapshot = parseSnapshot(root)
        hasRealData = true
        usingCache = true
        let ts = UserDefaults.standard.double(forKey: tradeCacheDateKey)
        if ts > 0 { cacheSavedAt = Date(timeIntervalSince1970: ts) }
    }

    /// 打开自动拉、一直自动实时更新：成功每15秒，失败/无数据3秒重试。
    /// 由 SwiftUI .task 直接驱动；视图消失时系统取消本循环，
    /// cancelled 只是取消信号，绝不当拉取失败显示（构建3误报根源）。
    func autoRefreshLoop() async {
        while !Task.isCancelled {
            let ok = await refresh()
            if Task.isCancelled { break }
            let delay: UInt64 = ok ? autoRefreshSeconds : 3
            do {
                try await Task.sleep(nanoseconds: delay * 1_000_000_000)
            } catch {
                break // 睡眠被取消 = 视图已消失，静默退出
            }
        }
    }

    /// 拉一次中转；cancelled/瞬时网络错误自动重试最多3次，不显示失败。
    /// 返回是否成功。并发调用直接合并，不取消正在飞的请求。
    @discardableResult
    func refresh() async -> Bool {
        if inFlight { return hasRealData && errorText == nil }
        inFlight = true
        isLoading = !hasRealData
        defer { inFlight = false; isLoading = false }

        guard let url = URL(string: tradeURLString) else {
            errorText = "中转地址无效"
            return false
        }
        var lastError: Error?
        for attempt in 1...2 {
            if Task.isCancelled { return false }
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalCacheData
            req.timeoutInterval = 6
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("ShunanSpotTrading/5", forHTTPHeaderField: "User-Agent")
            do {
                let (data, response) = try await Self.session.data(for: req)
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    throw NSError(domain: "Trade", code: http.statusCode,
                                  userInfo: [NSLocalizedDescriptionKey: "中转返回 HTTP \(http.statusCode)，暂时拉不到最新数据"])
                }
                let obj = try JSONSerialization.jsonObject(with: data)
                guard let root = asDict(obj) else {
                    throw NSError(domain: "Trade", code: -1,
                                  userInfo: [NSLocalizedDescriptionKey: "中转数据格式不对（不是 JSON 对象）"])
                }
                snapshot = parseSnapshot(root)
                hasRealData = true
                usingCache = false
                errorText = nil
                lastFetchAt = Date()
                refreshCount += 1
                UserDefaults.standard.set(data, forKey: tradeCacheKey)
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: tradeCacheDateKey)
                cacheSavedAt = Date()
                return true
            } catch {
                lastError = error
                let ns = error as NSError
                let cancelled = (error is CancellationError)
                    || (ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled)
                if cancelled {
                    // 取消不算失败：不清数据、不显示错误；视图还在就立刻重试
                    if Task.isCancelled { return false }
                    if attempt < 2 {
                        try? await Task.sleep(nanoseconds: 300_000_000)
                        continue
                    }
                    errorText = nil
                    return false
                }
                let transient = ns.domain == NSURLErrorDomain && [
                    NSURLErrorTimedOut, NSURLErrorNetworkConnectionLost,
                    NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed,
                    NSURLErrorNotConnectedToInternet
                ].contains(ns.code)
                if transient && attempt < 2 {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    continue
                }
                break
            }
        }
        // 真失败：保留缓存如实显示 + 中文原因，绝不编数、绝不显示 cancelled
        if let lastError {
            let ns = lastError as NSError
            if ns.domain == NSURLErrorDomain {
                switch ns.code {
                case NSURLErrorTimedOut: errorText = "连接中转超时，正在自动重试"
                case NSURLErrorNotConnectedToInternet: errorText = "手机当前无网络，联网后自动重试"
                case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed: errorText = "中转域名解析失败，正在自动重试"
                case NSURLErrorCannotConnectToHost, NSURLErrorNetworkConnectionLost: errorText = "连接中转中断，正在自动重试"
                default: errorText = "拉取中转失败（网络错误 \(ns.code)），正在自动重试"
                }
            } else {
                errorText = lastError.localizedDescription
            }
        }
        if !hasRealData { loadCache() }
        if hasRealData && lastFetchAt == nil { usingCache = true }
        return false
    }

    // MARK: 三源直拉（金十主/法布备/东财备自动切，1分钟K对齐补缺）

    private var liveTickCount = 0

    /// 打开即跑：每3秒刷金银独立报价（金十报价帧触发，断线/过期由
    /// Jin10Client 自动切法布→东财），每约15秒重拉1分钟K尾部补缺口。
    func setSourceMode(_ m: SourceMode) {
        sourceMode = m
        Jin10Client.shared.setSourceMode(m)
        // 清旧源报价/K线防串源，立刻按新源拉
        liveQuotes = ["XAUUSD": LiveQuote(symbol: "XAUUSD"),
                      "XAGUSD": LiveQuote(symbol: "XAGUSD")]
        liveStatus = Jin10Client.shared.statusText
        Task { await refreshLiveQuotes(); await refreshLiveCandles() }
    }
    func liveLoop() async {
        Jin10Client.shared.ensureStarted()
        await refreshLiveCandles()
        while !Task.isCancelled {
            await refreshLiveQuotes()
            liveTickCount += 1
            liveTick = liveTickCount
            if liveTickCount % 5 == 0 { await refreshLiveCandles() }
            do { try await Task.sleep(nanoseconds: 3_000_000_000) } catch { break }
        }
    }

    func refreshLiveQuotes() async {
        let jin = Jin10Client.shared
        for symbol in ["XAUUSD", "XAGUSD"] {
            if let q = await jin.quote(symbol: symbol), q.latest > 0 || q.bid > 0 {
                var live = liveQuotes[symbol] ?? LiveQuote(symbol: symbol)
                live.bid = q.bid; live.ask = q.ask; live.latest = q.latest
                live.at = q.at
                live.source = jin.sourceText(symbol: symbol)
                liveQuotes[symbol] = live
            }
        }
        liveStatus = jin.statusText
    }

    func refreshLiveCandles() async {
        let jin = Jin10Client.shared
        for symbol in ["XAUUSD", "XAGUSD"] {
            var list: [Candle] = []
            var source = jin.sourceText(symbol: symbol)
            if let base = await jin.candles(symbol: symbol, fetchSeconds: 60,
                                            lmt: 240, subscribe: true), !base.isEmpty {
                list = base
            } else if sourceMode == .auto,
                      let r = await AltSources.fetch(symbol: symbol, fetchSeconds: 60, size: 240),
                      !r.candles.isEmpty {
                // 金十一时没K：法布→东财直拉兜底（AltSources内已对齐）
                list = r.candles
                source = "选择自动·实际\(r.source)备用"
                if let q = r.quote {
                    var live = liveQuotes[symbol] ?? LiveQuote(symbol: symbol)
                    if !live.isFresh {
                        live.bid = q.bid; live.ask = q.ask; live.latest = q.latest; live.at = q.at
                    }
                    live.source = "选择自动·实际\(r.source)备用"
                    liveQuotes[symbol] = live
                }
            }
            guard !list.isEmpty else { continue }
            // 北京时间1分钟桶对齐+去重排序，缺根已由三源合并补齐；
            // 这里再数一遍近段仍缺根数如实显示（休市大缺口不算缺K）
            let aligned = AltSources.clean(symbol: symbol, sec: 60, list: list)
            let tail = Array(aligned.suffix(180))
            var missing = 0
            if tail.count > 1 {
                for i in 1..<tail.count {
                    let gap = tail[i].t - tail[i - 1].t
                    if gap > 60 && gap <= 7200 { missing += Int(gap / 60) - 1 }
                }
            }
            var live = liveQuotes[symbol] ?? LiveQuote(symbol: symbol)
            live.candles = tail
            live.missingMinutes = missing
            live.source = source
            if let last = tail.last, !live.isFresh, live.price <= 0 {
                live.latest = last.c
            }
            liveQuotes[symbol] = live
        }
        liveStatus = jin.statusText
    }
}

// MARK: - 界面（蓝色模板：深蓝顶栏白卡分区，li批准效果图）
let bgBlack = Color(red: 0.93, green: 0.96, blue: 1.0)
let cardBlack = Color.white
let gold = Color(red: 0.05, green: 0.35, blue: 0.85)
let goldLight = Color(red: 0.02, green: 0.25, blue: 0.65)
let dimText = Color(red: 0.42, green: 0.48, blue: 0.58)

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundColor(goldLight)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(cardBlack)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(gold.opacity(0.18), lineWidth: 1))
        .shadow(color: gold.opacity(0.10), radius: 8, x: 0, y: 3)
    }
}


struct FoldCard<Content: View>: View {
    let title: String
    @Binding var expanded: Bool
    @ViewBuilder let content: Content
    var body: some View {
        Card(title: title) {
            Button(expanded ? "收起" : "展开") { withAnimation { expanded.toggle() } }
                .font(.caption).fontWeight(.bold).foregroundColor(gold)
            if expanded { content }
        }
    }
}

struct RowItem: View {
    let label: String
    let value: String
    var color: Color = Color(red: 0.08, green: 0.12, blue: 0.22)
    var bold: Bool = false
    var body: some View {
        HStack {
            Text(label).foregroundColor(dimText)
            Spacer()
            Text(value)
                .foregroundColor(color)
                .fontWeight(bold ? .bold : .regular)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }
}

struct ContentView: View {
    @StateObject private var store = TradeStore()
    // 设置保留：1分钟K小图开关存本地，覆盖装更新不重置
    @AppStorage("spotTradeShowLiveChartV1") var showLiveChart: Bool = true
    @AppStorage("spotTradeFoldSourceV1") var foldSource: Bool = false
    @AppStorage("spotTradeFoldHeaderV1") var foldHeader: Bool = false
    @AppStorage("spotTradeFoldAccountV1") var foldAccount: Bool = false
    @AppStorage("spotTradeFoldDailyV1") var foldDaily: Bool = false
    @AppStorage("spotTradeFoldQuoteDetailV1") var foldQuoteDetail: Bool = false
    @AppStorage("spotTradeFoldRecordsV1") var foldRecords: Bool = false
    @AppStorage("spotTradeFoldLogsV1") var foldLogs: Bool = false
    // app内更新（打开自动查、自动弹，只推最新，装完不重复弹）
    @State var updateInfo: SpotTradeUpdateInfo? = nil
    @State var updateChecking: Bool = false
    @State var showUpdateAlert: Bool = false
    @State var updateMessage: String = ""
    @State var showUpdateMessage: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    brandHeader
                    sourceModeBar
                    headerSection
                    if let err = store.errorText {
                        errorSection(err)
                    }
                    if let s = store.snapshot {
                        accountSection(s)
                        dailySection(s)
                        quoteSection(s)
                        positionSection(s)
                        if !s.dailyRecords.isEmpty { dailyRecordsSection(s) }
                        logSection(s)
                    } else if !store.isLoading {
                        Card(title: "暂无数据") {
                            Text("还没有拉到中转数据，也没有本地缓存。联网后会自动重试，也可以下拉刷新。")
                                .font(.subheadline).foregroundColor(dimText)
                        }
                    } else {
                        Card(title: "加载中") {
                            HStack { ProgressView(); Text("正在拉取最新交易数据…").font(.subheadline) }
                        }
                    }
                    footerSection
                }
                .padding(16)
            }
            .background(bgBlack.ignoresSafeArea())
            .preferredColorScheme(.light)
            .navigationTitle("淑楠现货金银交易")
            .refreshable { _ = await store.refresh(); await store.refreshLiveQuotes() }
            .task { await store.autoRefreshLoop() }
            .task { await store.liveLoop() }
            .onAppear { checkForAppUpdate(manual: false) }
            .alert("有新版", isPresented: $showUpdateAlert) {
                Button("下载更新") {
                    if let url = updateInfo?.ipaUrl { UIApplication.shared.open(url) }
                }
                Button("稍后再说", role: .cancel) {}
            } message: {
                Text(updateAlertMessage)
            }
            .alert("检查更新", isPresented: $showUpdateMessage) {
                Button("知道了", role: .cancel) {}
            } message: {
                Text(updateMessage)
            }
        }
    }


    private var brandHeader: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("淑楠现货金银交易").font(.title).fontWeight(.bold).foregroundColor(.white)
            Text("SHUNAN SPOT GOLD & SILVER").font(.caption2).foregroundColor(.white.opacity(0.75))
            Text("账户持仓日志一目了然 · 模拟纸面交易").font(.caption).foregroundColor(.white.opacity(0.9))
            if let s = store.snapshot {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("账户余额（美元）").font(.caption).foregroundColor(.white.opacity(0.8))
                        Text(fmtMoney(s.balance)).font(.title2).fontWeight(.bold).foregroundColor(.white)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("今日盈利").font(.caption).foregroundColor(.white.opacity(0.8))
                        Text(fmtSignedMoney(s.dailyProfit)).font(.title3).fontWeight(.bold)
                            .foregroundColor((s.dailyProfit ?? 0) >= 0 ? Color(red: 0.45, green: 1, blue: 0.65) : Color(red: 1, green: 0.55, blue: 0.55))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(LinearGradient(colors: [Color(red: 0.02, green: 0.28, blue: 0.78), Color(red: 0.05, green: 0.45, blue: 0.95)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private var sourceModeBar: some View {
        Card(title: "选源（记住选择）") {
            HStack(spacing: 8) {
                ForEach(SourceMode.allCases, id: \.rawValue) { m in
                    Button(m.label) { store.setSourceMode(m) }
                        .font(.subheadline).fontWeight(.bold)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(store.sourceMode == m ? Color.yellow : Color.gray.opacity(0.25))
                        .foregroundColor(store.sourceMode == m ? Color.black : Color.primary)
                        .clipShape(Capsule())
                }
                Spacer()
            }
            DisclosureGroup("选源说明", isExpanded: $foldSource) {
                Text("选自动才金十主、法布备、东财备轮切；手动选哪家只看哪家K线报价，断了标未连接/已过期不偷切。")
                    .font(.caption2).foregroundColor(dimText)
            }.font(.caption).foregroundColor(gold)
        }
    }

    private var marketBadge: (String, Color) {
        guard let s = store.snapshot else { return ("状态未知", .gray) }
        if let open = s.marketOpen { return open ? ("开市中", .red) : ("休市中", .gray) }
        if let t = s.marketText, !t.isEmpty {
            let low = t.lowercased()
            if low.contains("open") || t.contains("开市") || t.contains("开盘") { return ("开市中", .red) }
            if low.contains("closed") || t.contains("休市") || t.contains("停盘") || t.contains("收市") { return ("休市中", .gray) }
            return (t, .orange)
        }
        return ("状态未知", .gray)
    }

    private var headerSection: some View {
        Card(title: "模拟纸面交易 · 固定本金不追加") {
            HStack(spacing: 10) {
                Text(marketBadge.0)
                    .font(.subheadline).fontWeight(.bold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(marketBadge.1)
                    .clipShape(Capsule())
                if store.isLoading {
                    ProgressView().scaleEffect(0.85)
                    Text("刷新中…").font(.caption).foregroundColor(dimText)
                } else {
                    Text("每15秒自动刷新 · 可下拉").font(.caption).foregroundColor(dimText)
                }
                Spacer()
            }
            RowItem(label: "行情源（选择·实际）", value: store.liveStatus)
            RowItem(label: "黄金价格", value: tradableText("XAUUSD"),
                    color: (store.liveQuotes["XAUUSD"]?.isFresh ?? false) ? .red : .orange, bold: true)
            RowItem(label: "白银价格", value: tradableText("XAGUSD"),
                    color: (store.liveQuotes["XAGUSD"]?.isFresh ?? false) ? .red : .orange, bold: true)
            DisclosureGroup("状态详情", isExpanded: $foldHeader) {
            if let note = store.snapshot?.marketNote, !note.isEmpty {
                Text(note).font(.caption).foregroundColor(dimText)
            }
            if let next = store.snapshot?.nextOpen, !next.isEmpty {
                RowItem(label: "下次开市", value: prettyTime(next))
            }
            RowItem(label: "最后更新时间",
                    value: store.snapshot?.serverUpdatedAt != nil
                        ? prettyTime(store.snapshot?.serverUpdatedAt)
                        : prettyLocalTime(store.lastFetchAt))
            RowItem(label: "本机拉取时间", value: prettyLocalTime(store.lastFetchAt))
            if store.usingCache {
                RowItem(label: "数据来源", value: "本地缓存（\(prettyLocalTime(store.cacheSavedAt))）", color: .orange, bold: true)
            }
            }.font(.caption).foregroundColor(gold)
        }
    }

    private func errorSection(_ err: String) -> some View {
        Card(title: "拉取失败") {
            Text(err).font(.subheadline).foregroundColor(.red)
            Text(!store.hasRealData
                 ? "暂无缓存可显示，数字不会编造。检查网络后下拉刷新，或等自动重试。"
                 : "下面显示的是上次成功拉到的缓存数据，可能已过期，请勿按缓存下单。")
                .font(.caption).foregroundColor(dimText)
        }
    }

    private func accountSection(_ s: TradeSnapshot) -> some View {
        FoldCard(title: "账户（美元）", expanded: $foldAccount) {
            RowItem(label: "初始本金（固定，不追加）", value: fmtMoney(s.initialBalance ?? initialCapital), bold: true)
            RowItem(label: "账户余额", value: fmtMoney(s.balance), bold: true)
            RowItem(label: "账户净值", value: fmtMoney(s.equity), bold: true)
            if let total = s.totalProfit {
                RowItem(label: "累计盈利", value: fmtSignedMoney(total), color: pnlColor(total), bold: true)
            }
        }
    }

    private func dailySection(_ s: TradeSnapshot) -> some View {
        let target = s.dailyTarget ?? defaultDailyTarget
        let profit = s.dailyProfit
        let ratio = profit.map { min(max($0 / target, 0), 1) } ?? 0
        let remaining = s.dailyRemaining ?? profit.map { target - $0 }
        return FoldCard(title: "每日盈利 · 目标进度", expanded: $foldDaily) {
            RowItem(label: "今日净盈利", value: fmtSignedMoney(profit) + " 美元",
                    color: pnlColor(profit), bold: true)
            RowItem(label: "每日目标", value: fmtMoney(target) + " 美元")
            RowItem(label: "还差", value: remaining.map { fmtMoney(max($0, 0)) + " 美元" } ?? "--")
            ProgressView(value: ratio)
                .tint((profit ?? 0) >= target ? .red : .orange)
            Text(profit == nil
                 ? "今日盈利暂无数据（--），进度不编造"
                 : String(format: "已完成 %.1f%%%@", ratio * 100, (profit ?? 0) >= target ? " · 今日目标已达成，停手锁定" : ""))
                .font(.caption).foregroundColor(dimText)
            Text("目标为努力方向，不保证每天必达；盈亏以真实回测/模拟记账为准。")
                .font(.caption2).foregroundColor(dimText)
        }
    }

    private func tradableText(_ symbol: String) -> String {
        _ = store.liveTick // 跟随每秒刷新重算年龄
        guard let live = store.liveQuotes[symbol], live.price > 0, let age = live.ageSeconds else {
            return "暂无三源报价，不可开单"
        }
        return live.isFresh
            ? "新鲜（\(age)秒前 · \(live.source)）可交易"
            : "已过期（\(age)秒前 · \(live.source)）不可开单"
    }

    private func sparkline(_ candles: [Candle], symbol: String) -> some View {
        let closes = candles.map { $0.c }
        let lo = closes.min() ?? 0
        let hi = closes.max() ?? 1
        let span = max(hi - lo, symbol.contains("XAG") ? 0.001 : 0.01)
        let up = (closes.last ?? 0) >= (closes.first ?? 0)
        return GeometryReader { geo in
            Path { path in
                guard closes.count > 1 else { return }
                for (i, c) in closes.enumerated() {
                    let x = geo.size.width * CGFloat(i) / CGFloat(closes.count - 1)
                    let y = geo.size.height * (1 - CGFloat((c - lo) / span))
                    if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                    else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            .stroke(up ? Color.red : Color.green, lineWidth: 1.5)
        }
        .frame(height: 56)
    }

    private func quoteSection(_ s: TradeSnapshot) -> some View {
        _ = store.liveTick // 价格年龄每秒重算
        return Card(title: "现货行情（选源直拉）") {
            DisclosureGroup("行情详情", isExpanded: $foldQuoteDetail) {
                Toggle("显示1分钟K小图", isOn: $showLiveChart).font(.caption)
                Text("选自动：金十主源 → 法布备用（K线有延迟）→ 东财备用（无买卖价），哪个出问题自动切下一个；手动选哪家只看哪家，断了标未连接/已过期不偷切；账户/持仓/日志走中转 trade.json。")
                    .font(.caption2).foregroundColor(dimText)
            }.font(.caption).foregroundColor(gold)
            ForEach(s.quotes) { q in
                let live = store.liveQuotes[q.symbol]
                let livePrice = (live?.price ?? 0) > 0 ? live?.price : nil
                let showPrice = livePrice ?? q.price ?? q.bid
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("\(q.name) \(q.symbol)").font(.subheadline).fontWeight(.semibold)
                        // 当前源徽章：金十主源/法布备用/东财备用
                        Text(live?.source ?? "三源连接中")
                            .font(.caption2).fontWeight(.bold).foregroundColor(.white)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background((live?.source ?? "").contains("金十") ? Color.red : Color.orange)
                            .clipShape(Capsule())
                        Spacer()
                        Text(fmtPrice(showPrice, symbol: q.symbol))
                            .font(.title3).fontWeight(.bold)
                            .foregroundColor(pnlColor(q.change))
                    }
                    HStack(spacing: 14) {
                        if let live, live.bid > 0 || live.ask > 0 {
                            Text("买 \(fmtPrice(live.bid > 0 ? live.bid : nil, symbol: q.symbol)) · 卖 \(fmtPrice(live.ask > 0 ? live.ask : nil, symbol: q.symbol))")
                        } else if q.bid != nil || q.ask != nil {
                            Text("买 \(fmtPrice(q.bid, symbol: q.symbol)) · 卖 \(fmtPrice(q.ask, symbol: q.symbol))（中转）")
                        }
                        if let chg = q.change {
                            Text("涨跌 \(chg > 0 ? "+" : "")\(fmtPrice(chg, symbol: q.symbol))")
                                .foregroundColor(pnlColor(chg))
                        }
                        if let pct = q.changePercent {
                            Text(String(format: "%@%.2f%%", pct > 0 ? "+" : "", pct))
                                .foregroundColor(pnlColor(pct))
                        }
                        if showPrice == nil {
                            Text("暂无报价（--）").foregroundColor(dimText)
                        }
                    }
                    .font(.caption).foregroundColor(dimText)
                    // 价格新鲜才可交易，过期明示不可开单
                    Text(tradableText(q.symbol))
                        .font(.caption).fontWeight(.bold)
                        .foregroundColor((live?.isFresh ?? false) ? .red : .orange)
                    if let live, !live.candles.isEmpty {
                        Text("1分钟K \(live.candles.count) 根 · 对齐补缺\(live.missingMinutes == 0 ? "已补齐" : "后仍缺 \(live.missingMinutes) 根") · 尾根 \(prettyLocalTime(Date(timeIntervalSince1970: TimeInterval(live.candles.last?.t ?? 0))))")
                            .font(.caption2).foregroundColor(dimText)
                        if showLiveChart {
                            sparkline(live.candles, symbol: q.symbol)
                        }
                    } else {
                        Text("1分钟K加载中（对齐补缺）…")
                            .font(.caption2).foregroundColor(dimText)
                    }
                }
                if q.id != s.quotes.last?.id { Divider() }
            }
        }
    }

    private func positionSection(_ s: TradeSnapshot) -> some View {
        Card(title: "持仓（\(s.positions.count) 笔）") {
            if s.positions.isEmpty {
                Text(store.hasRealData ? "当前无持仓" : "正在拉取，持仓暂未确认").font(.subheadline).foregroundColor(dimText)
            } else {
                ForEach(s.positions) { p in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text("\(p.name) \(p.symbol)").fontWeight(.semibold)
                            Text(p.direction)
                                .font(.caption).fontWeight(.bold).foregroundColor(.white)
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(p.direction == "做多" ? Color.red : (p.direction == "做空" ? Color.green : Color.gray))
                                .clipShape(Capsule())
                            Spacer()
                            Text(fmtLots(p.lots)).fontWeight(.bold)
                        }
                        .font(.subheadline)
                        RowItem(label: "入场价", value: fmtPrice(p.entry, symbol: p.symbol))
                        RowItem(label: "现价", value: fmtPrice(p.currentPrice, symbol: p.symbol))
                        RowItem(label: "原止损", value: fmtPrice(p.initialStopLoss ?? p.stopLoss, symbol: p.symbol), color: .green)
                        RowItem(label: "当前止损", value: fmtPrice(p.stopLoss, symbol: p.symbol), color: .green)
                        if p.breakeven == true || p.trailingStop != nil {
                            RowItem(label: "止损状态", value: p.trailingStop != nil ? "移动止盈跟随中" : "已保本")
                        }
                        RowItem(label: "止盈一", value: fmtPrice(p.takeProfit1, symbol: p.symbol), color: .red)
                        RowItem(label: "止盈二", value: fmtPrice(p.takeProfit2, symbol: p.symbol), color: .red)
                        RowItem(label: "止盈三", value: fmtPrice(p.takeProfit3, symbol: p.symbol), color: .red)
                        if p.floatingProfit != nil {
                            RowItem(label: "浮动盈亏", value: fmtSignedMoney(p.floatingProfit) + " 美元",
                                    color: pnlColor(p.floatingProfit), bold: true)
                        }
                        if let t = p.openTime {
                            RowItem(label: "开仓时间", value: prettyTime(t))
                        }
                        if let st = p.status, !st.isEmpty {
                            let stText: String = ["open": "持仓中", "closed": "已了结", "tp": "已止盈", "sl": "已止损", "invalid": "已失效"][st.lowercased()] ?? st
                            RowItem(label: "状态", value: stText)
                        }
                        if let note = p.note, !note.isEmpty {
                            DisclosureGroup("策略说明（展开详情）") {
                                Text(note).font(.caption).foregroundColor(dimText)
                            }.font(.caption).foregroundColor(gold)
                        }
                    }
                    if p.id != s.positions.last?.id { Divider() }
                }
            }
        }
    }

    private func dailyRecordsSection(_ s: TradeSnapshot) -> some View {
        FoldCard(title: "每日盈利记录", expanded: $foldRecords) {
            ForEach(s.dailyRecords) { d in
                HStack {
                    Text(d.date).font(.subheadline)
                    Spacer()
                    if d.balance != nil {
                        Text("余额 \(fmtMoney(d.balance))").font(.caption).foregroundColor(dimText)
                    }
                    Text(fmtSignedMoney(d.profit))
                        .font(.subheadline).fontWeight(.semibold)
                        .foregroundColor(pnlColor(d.profit))
                }
                if d.id != s.dailyRecords.last?.id { Divider() }
            }
        }
    }

    private func logSection(_ s: TradeSnapshot) -> some View {
        FoldCard(title: "交易日志（\(s.logs.count) 条）", expanded: $foldLogs) {
            if s.logs.isEmpty {
                Text(store.hasRealData ? "暂无日志" : "正在拉取，日志暂未确认").font(.subheadline).foregroundColor(dimText)
            } else {
                ForEach(s.logs) { log in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .top) {
                            Text(log.title).font(.subheadline)
                            Spacer()
                            if log.profit != nil {
                                Text(fmtSignedMoney(log.profit))
                                    .font(.subheadline).fontWeight(.semibold)
                                    .foregroundColor(pnlColor(log.profit))
                            }
                        }
                        if let detail = log.detail, !detail.isEmpty {
                            Text(detail).font(.caption).foregroundColor(dimText)
                        }
                        if let t = log.time {
                            Text(prettyTime(t)).font(.caption2).foregroundColor(dimText)
                        }
                    }
                    if log.id != s.logs.last?.id { Divider() }
                }
            }
        }
    }

    private var footerSection: some View {
        VStack(spacing: 6) {
            Button(updateChecking ? "检查更新中…" : "检查更新（当前版本 \(SpotTradeUpdateChecker.currentVersion) 构建\(SpotTradeUpdateChecker.currentBuild)）") {
                checkForAppUpdate(manual: true)
            }
            .font(.footnote)
            Text("模拟纸面交易，不接真实券商、不下真单；红涨绿跌。")
            Text("行情三源：金十主/法布备/东财备 · 账户中转 trade.json · 包名 com.li.spottrading · 版本 \(SpotTradeUpdateChecker.currentVersion) 构建\(SpotTradeUpdateChecker.currentBuild)")
        }
        .font(.caption2).foregroundColor(dimText)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

@main
struct SpotGoldSilverTradeApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

import SwiftUI
import Foundation
import UIKit

// 淑楠点位（1.18构建20）：黄金/白银每日点位分析切换 + 三源现货K线
// （金十主/法布备/东财备自动切、K线北京时间桶对齐缺根自动补）+
// 每日点位画线，点「更新点位」联网拉最新点位。桌面与标题左上角
// 均显示「淑楠点位」。设置（品种/周期/历史线/可见根数）存本地，
// 覆盖装更新保留不重置。点位源顺序：中转主源 > GitHub Pages 兜底
// > GitHub raw 兜底（无登录可拉，不含账号信息）。一天更新4次：
// 08:10亚盘/14:30欧盘/20:00美盘/次日05:20复盘（北京时间）。
// 点位三种算法，切换栏下面三个按钮一排切换并记住，黄金白银都一样：
// 云端版=公式算（拉 levels-cloud 云端公式最新期，黄金白银同包）；
// 本地版=自动算（07:00交易日切分只用已收日线，金十法布昨日高低收互校，枢轴加结构校准并明示；东财只有当日分钟只校现价）。

let levelsURLString = "https://gold-levels.shunan.workers.dev/levels.json"
let levelsCacheKey = "gold_levels_cache_v3"
let levelsFallbackURLString = "https://nanshangjianan1999-debug.github.io/gold-daily-levels/levels.json"
let levelsRawFallbackURLString = "https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/levels.json"
let silverLevelsURLString = "https://gold-levels.shunan.workers.dev/levels-silver.json"
let silverLevelsCacheKey = "silver_levels_cache_v2"
let silverLevelsFallbackURLString = "https://nanshangjianan1999-debug.github.io/gold-daily-levels/levels-silver.json"
let silverLevelsRawFallbackURLString = "https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/levels-silver.json"
let cloudLevelsURLString = "https://levels-cloud.shunan.workers.dev/cloud-levels.json"

// 品种：黄金2位小数、白银3位小数独立算，切换记住选择
enum Metal: String, CaseIterable {
    case gold, silver
    var symbol: String { self == .silver ? "XAGUSD" : "XAUUSD" }
    var label: String { self == .silver ? "白银" : "黄金" }
    var decimals: Int { self == .silver ? 3 : 2 }
    static var current: Metal {
        Metal(rawValue: UserDefaults.standard.string(forKey: "goldLevelsMetalV1") ?? "") ?? .gold
    }
    static func save(_ m: Metal) {
        UserDefaults.standard.set(m.rawValue, forKey: "goldLevelsMetalV1")
    }
}

// 点位算法：云端版公式算 / 本地版自动算 / 网络版楠宝算，三按钮一排切换记住，黄金白银共用；旧值network/local兼容
enum CalcMode: String, CaseIterable {
    case cloud, local, network
    var label: String { self == .cloud ? "云端版" : self == .local ? "本地版" : "网络版" }
    var subtitle: String { self == .cloud ? "公式算" : self == .local ? "自动算" : "楠宝算" }
    static var current: CalcMode {
        CalcMode(rawValue: UserDefaults.standard.string(forKey: "goldLevelsCalcModeV1") ?? "") ?? .network
    }
    static func save(_ m: CalcMode) {
        UserDefaults.standard.set(m.rawValue, forKey: "goldLevelsCalcModeV1")
    }
}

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

struct SilverLevelsPayload: Codable {
    let issues: [LevelIssue]
}

struct LevelsPayload: Codable {
    let generatedAt: String?
    let symbol: String?
    let issues: [LevelIssue]
    let silverIssues: [LevelIssue]?
    let silver: SilverLevelsPayload?
    // 黄金包内嵌的白银点位（服务端上线后二选一即可）
    var embeddedSilverIssues: [LevelIssue] {
        silverIssues ?? silver?.issues ?? []
    }
}

struct ChartPeriod: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let peiod: Int
    let num: Int
    let seconds: Int64
    let baseSeconds: Int64 // 金十基础周期（15分=5分聚合、4时=1时聚合）
    let factor: Int
}

let chartPeriods: [ChartPeriod] = [
    ChartPeriod(name: "15分", peiod: 0, num: 15, seconds: 900, baseSeconds: 300, factor: 3),
    ChartPeriod(name: "1时", peiod: 1, num: 1, seconds: 3600, baseSeconds: 3600, factor: 1),
    ChartPeriod(name: "4时", peiod: 1, num: 4, seconds: 14400, baseSeconds: 3600, factor: 4),
    ChartPeriod(name: "日线", peiod: 2, num: 1, seconds: 86400, baseSeconds: 86400, factor: 1),
]

// 基础K聚合成目标周期，北京时间桶对齐（4时锚07:00、日线北京零点），
// 与空间 market.ts 同口径，三源同一根K同一个时间。
func aggregateCandles(_ base: [Candle], periodSec: Int64) -> [Candle] {
    var out: [Candle] = []
    for c in base.sorted(by: { $0.t < $1.t }) {
        let t = AltSources.align(t: c.t, sec: periodSec)
        if var last = out.last, last.t == t {
            last = Candle(t: t, o: last.o, h: max(last.h, c.h),
                          l: min(last.l, c.l), c: c.c, v: last.v + c.v)
            out[out.count - 1] = last
        } else {
            out.append(Candle(t: t, o: c.o, h: c.h, l: c.l, c: c.c, v: c.v))
        }
    }
    return out
}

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
    @Published var metal: Metal = Metal.current // 黄金/白银切换记住
    @Published var calcMode: CalcMode = CalcMode.current // 网络版/本地版切换记住
    @Published var candles: [Candle] = []
    @Published var bid: Double = 0
    @Published var ask: Double = 0
    // 设置保留：周期/历史线开关读本地存档，覆盖装不重置（旧键不改名）
    @Published var period: ChartPeriod =
        chartPeriods.first(where: { $0.name == UserDefaults.standard.string(forKey: "goldLevelsPeriodV1") })
        ?? chartPeriods[0]
    @Published var goldIssues: [LevelIssue] = seedIssues
    @Published var silverIssues: [LevelIssue] = [] // 网络版白银点位（服务端）
    @Published var computedIssues: [Metal: LevelIssue] = [:] // 本地版自动算（按品种存）
    @Published var cloudIssuesByMetal: [Metal: [LevelIssue]] = [:] // 云端版公式算（与网络版分开存不串）
    var computedIssue: LevelIssue? { computedIssues[metal] }
    // 当前点位列表：本地版只看本机自动算；网络版黄金看中转、
    // 白银看服务端（未上线为空并明示，不拿本地数冒充网络版）
    var issues: [LevelIssue] {
        if calcMode == .local { return computedIssue.map { [$0] } ?? [] }
        if calcMode == .cloud { return cloudIssuesByMetal[metal] ?? [] }
        return metal == .gold ? goldIssues : silverIssues
    }
    var isLocalComputed: Bool { calcMode == .local }
    private var selectedDates: [Metal: String] = [:]
    // 只有用户亲手点日历/历史才算选了历史期；没点过一律跟最新期，
    // 不能把内置种子日期当选中日期钉死在旧期（12月23旧数据BUG根源）
    private var userPickedDates: Set<Metal> = []
    @Published var selectedDate: String = "" {
        didSet { selectedDates[metal] = selectedDate }
    }
    @Published var showHistory: Bool =
        UserDefaults.standard.object(forKey: "goldLevelsShowHistoryV1") as? Bool ?? true
    @Published var sourceLabel: String = "选择自动·实际金十主源"
    @Published var sourceMode: SourceMode = SourceMode.current // 手动选源四档记住
    @Published var status: String = "加载中…"
    private var levelsStatusByKey: [String: String] = [:]
    private var statusKey: String { "\(metal.rawValue)|\(calcMode.rawValue)" }
    @Published var levelsStatus: String = "内置点位，点更新拉最新" {
        didSet { levelsStatusByKey[statusKey] = levelsStatus }
    }
    @Published var updating: Bool = false
    @Published var quoteUpdatedAt: Date? = nil
    // 破支撑一/阻力一自动重算：现价破位即标过期并自动重拉中转
    // 最新点位（服务端重算），同一期同一方向10分钟内只触发一次
    @Published var breakoutText: String = ""
    private var breakoutRecalcKey: String = ""
    private var breakoutRecalcAt: Date? = nil
    private var lastComputeAtByMetal: [Metal: Date] = [:]
    private var lastComputeDayByMetal: [Metal: Int64] = [:] // 交易日变了强制重算，不吃旧枢轴

    var midPrice: Double {
        if bid > 0 && ask > 0 { return (bid + ask) / 2 }
        return candles.last?.c ?? 0
    }

    var selectedIssue: LevelIssue? {
        let sorted = issues.sorted { $0.updatedAt > $1.updatedAt }
        if userPickedDates.contains(metal),
           let picked = sorted.first(where: { $0.date == selectedDate }) {
            return picked
        }
        return sorted.first
    }

    // 用户亲手点日历/历史卡片才锁定该期；自动更新不拽走，
    // 下次打开App重新跟最新期
    func pickDate(_ date: String) {
        userPickedDates.insert(metal)
        selectedDate = date
    }

    // 当前品种价格格式：黄金2位、白银3位
    func fmt(_ v: Double) -> String {
        String(format: "%.\(metal.decimals)f", v)
    }
    func fmtSigned(_ v: Double) -> String {
        String(format: "%+.\(metal.decimals)f", v)
    }

    private var quoteTask: Task<Void, Never>?

    func start() {
        loadCachedLevels()
        if calcMode == .local {
            levelsStatus = "本地版自动算加载中…"
        } else if calcMode == .cloud {
            levelsStatus = "云端版公式算加载中…"
        } else if metal == .silver {
            selectedDate = selectedDates[.silver] ?? selectedDate
            levelsStatus = levelsStatusByKey[statusKey] ?? "网络版白银点位加载中…"
        }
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

    // 黄金/白银切换：清旧品种K线报价防串品种，各自日期/点位状态保留
    func switchMetal(_ m: Metal) {
        guard m != metal else { return }
        Metal.save(m)
        metal = m
        candles = []; bid = 0; ask = 0; quoteUpdatedAt = nil
        breakoutText = ""; tickCount = 0
        selectedDate = userPickedDates.contains(m)
            ? (selectedDates[m] ?? issues.sorted { $0.updatedAt > $1.updatedAt }.first?.date ?? selectedDate)
            : (issues.sorted { $0.updatedAt > $1.updatedAt }.first?.date ?? selectedDate)
        levelsStatus = levelsStatusByKey["\(m.rawValue)|\(calcMode.rawValue)"]
            ?? (calcMode == .local ? "本地版自动算加载中…"
                : calcMode == .cloud ? "云端版公式算加载中…"
                : m == .silver ? "网络版白银点位加载中…" : "内置点位，点更新拉最新")
        status = "\(m.label)\(m.symbol)加载中…"
        Task {
            await updateLevels()
            await loadCandles()
        }
    }

    // 网络版/本地版切换：记住选择，黄金白银共用同一选择；
    // 切过去立刻按新算法出点位，不串旧算法的数
    func switchCalcMode(_ mode: CalcMode) {
        guard mode != calcMode else { return }
        CalcMode.save(mode)
        calcMode = mode
        breakoutText = ""
        if mode == .local {
            if let c = computedIssue { selectedDate = c.date }
            levelsStatus = computedIssue == nil
                ? "本地版自动算加载中…"
                : "本地版自动算：金十法布互校昨日高低收枢轴"
        } else {
            if !userPickedDates.contains(metal),
               let first = issues.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
                selectedDate = first.date
            }
            levelsStatus = levelsStatusByKey[statusKey]
                ?? (mode == .cloud ? "云端版公式算加载中…"
                    : metal == .silver ? "网络版白银点位加载中…" : "网络版点位加载中…")
        }
        Task { await updateLevels() }
    }

    func switchPeriod(_ p: ChartPeriod) {
        period = p
        UserDefaults.standard.set(p.name, forKey: "goldLevelsPeriodV1")
        candles = []
        status = "加载中…"
        Task { await loadCandles() }
    }

    func setSourceMode(_ m: SourceMode) {
        sourceMode = m
        Jin10Client.shared.setSourceMode(m)
        candles = []; bid = 0; ask = 0; quoteUpdatedAt = nil // 清旧源价格防串源
        sourceLabel = Jin10Client.shared.sourceStateText()
        status = "按\(m.label)源加载中…"
        Task { await loadCandles() }
    }
    func toggleHistory() {
        showHistory.toggle()
        UserDefaults.standard.set(showHistory, forKey: "goldLevelsShowHistoryV1")
    }

    // MARK: 点位联网更新（按当前品种拉，黄金包可内嵌白银）

    func loadCachedLevels() {
        if let data = UserDefaults.standard.data(forKey: levelsCacheKey),
           let payload = try? JSONDecoder().decode(LevelsPayload.self, from: data),
           !payload.issues.isEmpty {
            applyIssues(payload.issues, for: .gold)
            if !payload.embeddedSilverIssues.isEmpty {
                applyIssues(payload.embeddedSilverIssues, for: .silver)
            }
            if metal == .gold { levelsStatus = "已载入本地缓存点位" }
        }
        if let data = UserDefaults.standard.data(forKey: silverLevelsCacheKey),
           let payload = try? JSONDecoder().decode(LevelsPayload.self, from: data),
           !payload.issues.isEmpty {
            applyIssues(payload.issues, for: .silver)
            if metal == .silver { levelsStatus = "已载入本地缓存白银点位" }
        }
    }

    func applyIssues(_ list: [LevelIssue], for m: Metal) {
        let sorted = list.sorted { $0.updatedAt > $1.updatedAt }
        if m == .gold { goldIssues = sorted } else { silverIssues = sorted }
        guard let first = sorted.first else { return }
        // 没亲手选过历史期就永远跟最新期（拉到12月30美盘就显示美盘，
        // 不停在缓存/种子里的12月23旧期）；亲手选过且该期还在才保留
        let pickedDate = (m == metal) ? selectedDate : (selectedDates[m] ?? "")
        if userPickedDates.contains(m),
           sorted.contains(where: { $0.date == pickedDate }) {
            selectedDates[m] = pickedDate
            if m == metal { selectedDate = pickedDate }
        } else {
            userPickedDates.remove(m)
            selectedDates[m] = first.date
            if m == metal { selectedDate = first.date }
        }
    }

    private func fetchLevelsPayload(urlStrings: [String]) async -> (Data, LevelsPayload)? {
        var best: (Data, LevelsPayload)? = nil
        var bestKey = ""
        for baseString in urlStrings {
            guard let base = URL(string: baseString) else { continue }
            var comps = URLComponents(url: base, resolvingAgainstBaseURL: false)
            comps?.queryItems = [URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970)))]
            guard let url = comps?.url else { continue }
            var req = URLRequest(url: url, timeoutInterval: 15)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            guard let (data, resp) = try? await URLSession.shared.data(for: req),
                  (resp as? HTTPURLResponse)?.statusCode == 200,
                  let payload = try? JSONDecoder().decode(LevelsPayload.self, from: data),
                  !payload.issues.isEmpty else { continue }
            // 三源全查取最新一期，旧兜底源不许盖过中转新期
            let key = payload.generatedAt
                ?? payload.issues.map(\.updatedAt).max() ?? ""
            if best == nil || key > bestKey {
                best = (data, payload); bestKey = key
            }
        }
        return best
    }

    func updateLevels() async {
        updating = true
        defer { updating = false }
        if calcMode == .local {
            // 本地版自动算：黄金白银都本机三源日线枢轴，不联网拉点位
            let m = metal
            await recomputeLocal(force: true, for: m)
            if calcMode == .local && metal == m {
                levelsStatus = computedIssue == nil
                    ? "本地版自动算等K线加载"
                    : "本地版自动算：金十法布互校昨日高低收枢轴"
            }
            return
        }
        if calcMode == .cloud {
            // 云端版公式算：只拉云端最新包，不读旧缓存冒充；黄金issues、白银silverIssues分开存
            let m = metal
            if let (_, payload) = await fetchLevelsPayload(urlStrings: [cloudLevelsURLString]) {
                let list = m == .gold ? payload.issues : payload.embeddedSilverIssues
                if !list.isEmpty {
                    cloudIssuesByMetal[.gold] = payload.issues.sorted { $0.updatedAt > $1.updatedAt }
                    if !payload.embeddedSilverIssues.isEmpty {
                        cloudIssuesByMetal[.silver] = payload.embeddedSilverIssues.sorted { $0.updatedAt > $1.updatedAt }
                    }
                    if metal == m && calcMode == .cloud {
                        if !userPickedDates.contains(m), let first = list.sorted(by: { $0.updatedAt > $1.updatedAt }).first {
                            selectedDate = first.date
                        }
                        levelsStatus = "云端版公式算已更新，最新 \(list.sorted { $0.updatedAt > $1.updatedAt }.first?.date ?? "")"
                    }
                    return
                }
            }
            if metal == m && calcMode == .cloud {
                levelsStatus = "云端版公式算拉取失败，点更新重试，不拿旧缓存冒充"
            }
            return
        }
        if metal == .silver {
            // 网络版白银：服务端 levels-silver.json 三地址；
            // 拉不到明示未上线，不拿本地自动算冒充网络版
            if let (data, payload) = await fetchLevelsPayload(
                urlStrings: [silverLevelsURLString, silverLevelsFallbackURLString, silverLevelsRawFallbackURLString]),
               payload.symbol == nil || payload.symbol == "XAGUSD" {
                UserDefaults.standard.set(data, forKey: silverLevelsCacheKey)
                applyIssues(payload.issues, for: .silver)
                let latest = payload.issues.sorted { $0.updatedAt > $1.updatedAt }.first
                if metal == .silver && calcMode == .network {
                    levelsStatus = "网络版白银点位已更新，最新 \(latest?.date ?? "")"
                }
                return
            }
            if metal == .silver && calcMode == .network {
                levelsStatus = "网络版白银点位未上线（楠宝还没算），可切本地版自动算"
            }
            return
        }
        if let (data, payload) = await fetchLevelsPayload(
            urlStrings: [levelsURLString, levelsFallbackURLString, levelsRawFallbackURLString]) {
            UserDefaults.standard.set(data, forKey: levelsCacheKey)
            applyIssues(payload.issues, for: .gold)
            if !payload.embeddedSilverIssues.isEmpty {
                applyIssues(payload.embeddedSilverIssues, for: .silver)
            }
            let latest = payload.issues.sorted { $0.updatedAt > $1.updatedAt }.first
            if metal == .gold && calcMode == .network {
                levelsStatus = "网络版点位已更新，最新 \(latest?.date ?? "")"
            }
            return
        }
        if metal == .gold && calcMode == .network {
            levelsStatus = "网络版点位更新失败，显示缓存"
        }
    }

    // MARK: 本地版自动算（1.13构建15校准：交易日07:00切分、只用已收日线、
    // 金十/法布昨日高低收互校、枢轴+昨日今日高低+整数关口，阻力必在
    // 现价上方、支撑必在现价下方；东财只有当日1分钟聚合，只校现价，
    // 不拿当日未收聚合冒充昨日日线）

    private struct DailyCal {
        let prev: Candle
        let today: Candle?
        let prevDay: Int64
        let complete: [Candle]
        let source: String
    }

    // 日线校准：识别源时间戳口径（07:00交易日开始 / 零点日历日），
    // 只认已收完的日线作昨日。旧版按北京零点切，凌晨会把未收完的
    // 当日日线当昨日高低收，枢轴整天漂移，这是不准的主因之一。
    private func calibratedDaily(symbol: String, list: [Candle], source: String) -> DailyCal? {
        let off: Int64 = 28800
        let now = Int64(Date().timeIntervalSince1970)
        var clean: [Candle] = []
        for c in list where AltSources.sane(symbol: symbol, price: c.c)
            && AltSources.sane(symbol: symbol, price: c.h)
            && AltSources.sane(symbol: symbol, price: c.l) && c.h > c.l {
            clean.append(Candle(t: c.t, o: c.o,
                                h: max(c.h, max(c.o, c.c)),
                                l: min(c.l, min(c.o, c.c)), c: c.c, v: c.v))
        }
        clean.sort { $0.t < $1.t }
        guard clean.count >= 3 else { return nil }
        // 时间戳口径：多数日线落在北京时间07点=交易日开始戳；
        // 落在零点=日历日戳（该日07:00开盘、次日06:00收盘）
        let hours = clean.suffix(20).map { Int((($0.t + off) % 86400) / 3600) }
        let sessionStamp = hours.filter { $0 >= 6 && $0 <= 8 }.count >= max(1, hours.count / 2)
        func dayIndex(_ t: Int64) -> Int64 {
            let bj = t + off
            return bj >= 0 ? bj / 86400 : -((-bj + 86399) / 86400)
        }
        func completeAt(_ c: Candle) -> Int64 {
            // 07点戳：次日06:00收（+23时）；零点戳：当日07开次日06收（+30时）
            sessionStamp ? c.t + 23 * 3600 : dayIndex(c.t) * 86400 - off + 30 * 3600
        }
        // 同一交易日多根只留最后一根（最完整）
        var byDay: [Int64: Candle] = [:]
        for c in clean { byDay[dayIndex(c.t)] = c }
        let days = byDay.keys.sorted()
        var complete: [(day: Int64, bar: Candle)] = []
        var incomplete: [(day: Int64, bar: Candle)] = []
        for d in days {
            guard let bar = byDay[d] else { continue }
            if completeAt(bar) <= now { complete.append((d, bar)) }
            else { incomplete.append((d, bar)) }
        }
        // 剔除周末/假日极小波幅残根，避免拿残根当昨日
        if complete.count >= 8 {
            let ranges = complete.suffix(15).map { $0.bar.h - $0.bar.l }.sorted()
            let median = ranges[ranges.count / 2]
            let stubMax = symbol == "XAGUSD" ? 0.03 : 3.0
            complete = complete.filter { !($0.bar.h - $0.bar.l < median * 0.12 && $0.bar.h - $0.bar.l < stubMax) }
        }
        guard let prev = complete.last else { return nil }
        // 当前交易日（07:00切分）；昨日太旧说明源已过期，不硬算
        let curDay = dayIndex(now - 7 * 3600)
        guard curDay - prev.day <= 5, prev.day <= curDay else { return nil }
        let today = incomplete.last(where: { $0.day > prev.day })?.bar
        return DailyCal(prev: prev.bar, today: today, prevDay: prev.day,
                        complete: complete.map { $0.bar }, source: source)
    }

    func recomputeLocal(force: Bool, for m: Metal) async {
        let now = Date()
        let curDayKey = Int64((now.timeIntervalSince1970 + 28800 - 7 * 3600) / 86400)
        if !force, computedIssues[m] != nil,
           let at = lastComputeAtByMetal[m], now.timeIntervalSince(at) < 300,
           lastComputeDayByMetal[m] == curDayKey { return }
        let jin = Jin10Client.shared
        var cals: [DailyCal] = []
        if sourceMode == .eastmoney {
            // 东财只有当日1分钟聚合，没有昨日完整日线；手动锁东财不偷切
            if metal == m && calcMode == .local {
                levelsStatus = "本地版自动算：东财只有当日分钟、没有昨日完整日线，切自动/金十/法布才能算枢轴"
            }
            return
        }
        if let daily = await jin.candles(symbol: m.symbol, fetchSeconds: 86400,
                                         lmt: 60, subscribe: false, waitForDisk: true),
           let cal = calibratedDaily(symbol: m.symbol, list: daily,
                                     source: sourceMode == .fastbull ? "法布" : "金十") {
            cals.append(cal)
        }
        if sourceMode == .auto,
           let r = await AltSources.fetch(symbol: m.symbol, fetchSeconds: 86400,
                                          size: 60, only: .fastbull),
           let cal = calibratedDaily(symbol: m.symbol, list: r.candles, source: "法布") {
            cals.append(cal)
        }
        guard !cals.isEmpty else {
            if metal == m && calcMode == .local {
                levelsStatus = "本地版自动算等已收日线（不拿未收日线硬算）"
            }
            return
        }
        // 三源校准：金十法布同交易日互校取均值；差太多取金十主源并明示；
        // 交易日不同取较新的一家。东财只校现价，不参与昨日高低收。
        let base = cals.max { $0.prevDay < $1.prevDay }!
        var prev = base.prev
        var calNote = "\(base.source)昨日高低收"
        if cals.count >= 2 {
            let a = cals[0], b = cals[1]
            if a.prevDay == b.prevDay {
                let tol = max(m == .silver ? 0.02 : 2.0, (a.prev.h - a.prev.l) * 0.05)
                let diff = max(abs(a.prev.h - b.prev.h),
                               max(abs(a.prev.l - b.prev.l), abs(a.prev.c - b.prev.c)))
                if diff <= tol {
                    prev = Candle(t: a.prev.t, o: (a.prev.o + b.prev.o) / 2,
                                  h: (a.prev.h + b.prev.h) / 2,
                                  l: (a.prev.l + b.prev.l) / 2,
                                  c: (a.prev.c + b.prev.c) / 2, v: a.prev.v)
                    calNote = "金十法布互校取均值"
                } else {
                    prev = a.prev
                    calNote = "金十法布昨日高低收差\(String(format: "%.\(m.decimals)f", diff))，取金十主源"
                }
            } else {
                calNote = "\(base.source)日线较新，取\(base.source)昨日高低收"
            }
        }
        let todayBar = base.today ?? cals.compactMap { $0.today }.last
        let range = prev.h - prev.l
        guard range > 0 else { return }
        // ATR14（已收日线真实波幅）定带宽和最小间隔，不再用单日波幅放大
        let hist = base.complete
        var trs: [Double] = []
        for i in hist.indices where i > 0 {
            let b = hist[i], pc = hist[i - 1].c
            trs.append(max(b.h - b.l, max(abs(b.h - pc), abs(b.l - pc))))
        }
        let atr = trs.suffix(14).isEmpty ? range
            : trs.suffix(14).reduce(0, +) / Double(min(14, trs.count))
        let pivot = (prev.h + prev.l + prev.c) / 3
        let r1c = 2 * pivot - prev.l
        let s1c = 2 * pivot - prev.h
        let r2c = pivot + range
        let s2c = pivot - range
        let f3: (Double) -> String = { String(format: "%." + String(m.decimals) + "f", $0) }
        // 现价参考：实时中间价优先（报价新鲜才用），否则今日日线收/昨收
        var ref = todayBar?.c ?? prev.c
        if metal == m, bid > 0, ask > 0,
           let at = quoteUpdatedAt, Date().timeIntervalSince(at) < 180,
           AltSources.sane(symbol: m.symbol, price: midPrice),
           abs(midPrice - prev.c) < prev.c * 0.15 {
            ref = midPrice
        }
        // 结构校准：候选=经典枢轴档/昨日高低/今日高低/近5日高低/整数关口；
        // 阻力一取现价上方最近候选、支撑一取现价下方最近候选，破位后
        // 自动顺延下一档，绝不让阻力跑到现价下方、支撑跑到现价上方。
        let minGap = max(m == .silver ? 0.01 : 1.0, atr * 0.03)
        let step = m == .silver ? 0.5 : 10.0
        let last5 = Array(hist.suffix(5))
        let hi5 = last5.map { $0.h }.max() ?? prev.h
        let lo5 = last5.map { $0.l }.min() ?? prev.l
        let hi10 = hist.suffix(10).map { $0.h }.max() ?? hi5
        let lo10 = hist.suffix(10).map { $0.l }.min() ?? lo5
        var upCands = [r1c, r2c, prev.h, hi5, hi10, ceil(ref / step) * step,
                       ceil((ref + minGap) / step) * step]
        var dnCands = [s1c, s2c, prev.l, lo5, lo10, floor(ref / step) * step,
                       floor((ref - minGap) / step) * step]
        if let tb = todayBar { upCands.append(tb.h); dnCands.append(tb.l) }
        let r1 = upCands.filter { $0 > ref + minGap }.min() ?? (ref + max(atr * 0.5, minGap * 2))
        let s1 = dnCands.filter { $0 < ref - minGap }.max() ?? (ref - max(atr * 0.5, minGap * 2))
        let r2 = (upCands + [r2c, r1 + atr * 0.6]).filter { $0 > max(r1, pivot) + minGap }.min()
            ?? (max(r1, pivot) + max(atr * 0.6, minGap * 2))
        let s2 = (dnCands + [s2c, s1 - atr * 0.6]).filter { $0 < min(s1, pivot) - minGap }.max()
            ?? (min(s1, pivot) - max(atr * 0.6, minGap * 2))
        let band = min(max(atr * 0.07, m == .silver ? 0.008 : 0.8),
                       m == .silver ? 0.04 : 4.0)
        let sBand = min(band, max(0.001, (ref - minGap * 0.5) - s1))
        let nearPivot = abs(ref - pivot) <= atr * 0.06
        let direction: String
        let scenario: String
        if nearPivot {
            direction = "震荡，区间高抛低吸"
            scenario = "现价\(f3(ref))在多空分界\(f3(pivot))附近，站稳阻力一\(f3(r1))上方转强看\(f3(r2))；跌破支撑一\(f3(s1))转弱看\(f3(s2))，区间内不追单。"
        } else if ref > pivot {
            direction = "偏多，回调做多"
            scenario = "现价\(f3(ref))站上多空分界\(f3(pivot))，回调支撑一\(f3(s1))不破偏多，上看阻力一\(f3(r1))、阻力二\(f3(r2))；跌回分界下方转震荡。"
        } else {
            direction = "偏空，反弹做空"
            scenario = "现价\(f3(ref))在多空分界\(f3(pivot))下方，反弹阻力一\(f3(r1))承压偏空，下看支撑一\(f3(s1))、支撑二\(f3(s2))；站回分界上方转震荡。"
        }
        let df = DateFormatter()
        df.dateFormat = "MM-dd"
        df.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let prevDateText = df.string(from: Date(timeIntervalSince1970: TimeInterval(base.prevDay * 86400 - 28800 + 12 * 3600)))
        let note = "\(prevDateText)交易日昨日高\(f3(prev.h))低\(f3(prev.l))收\(f3(prev.c))，\(calNote)，枢轴\(f3(pivot))，ATR\(f3(atr))"
        let levels = [
            LevelItem(name: "阻力二", kind: "resistance", low: r2, high: r2 + band, note: "上方下一结构档，\(note)"),
            LevelItem(name: "阻力一", kind: "resistance", low: r1, high: r1 + band, note: "现价上方最近阻力（枢轴R1\(f3(r1c))/昨日今日高/整数关口校准），\(note)"),
            LevelItem(name: "多空分界", kind: "pivot", low: pivot, high: pivot, note: "日枢轴P=(昨高+昨低+昨收)/3，\(note)"),
            LevelItem(name: "支撑一", kind: "support", low: s1, high: s1 + sBand, note: "现价下方最近支撑（枢轴S1\(f3(s1c))/昨日今日低/整数关口校准），\(note)"),
            LevelItem(name: "支撑二", kind: "support", low: s2, high: s2 + band, note: "下方下一结构档，\(note)"),
        ]
        let sessions = [
            SessionAnalysis(name: "亚盘", time: "08:10", direction: direction,
                            scenario: "守多空分界\(f3(pivot))看阻力一\(f3(r1))，破支撑一\(f3(s1))转弱。",
                            keyLevel: "多空分界 \(f3(pivot))"),
            SessionAnalysis(name: "欧盘", time: "14:30", direction: direction,
                            scenario: "站稳阻力一\(f3(r1))看阻力二\(f3(r2))，跌破支撑一\(f3(s1))看支撑二\(f3(s2))。",
                            keyLevel: "阻力一 \(f3(r1)) / 支撑一 \(f3(s1))"),
            SessionAnalysis(name: "美盘", time: "20:00", direction: direction,
                            scenario: "美盘波动大，破位顺势、未破位区间内不追，止损放分界\(f3(pivot))另一侧。",
                            keyLevel: "多空分界 \(f3(pivot))"),
            SessionAnalysis(name: "复盘", time: "次日05:20", direction: direction,
                            scenario: "次日07:00新交易日按新已收日线高低收重算枢轴点位。",
                            keyLevel: "多空分界 \(f3(pivot))"),
        ]
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        computedIssues[m] = LevelIssue(
            date: dateText(Date()), direction: direction, scenario: scenario,
            event: "本地版自动算：07:00交易日切分只用已收日线，金十法布昨日高低收互校（东财只有当日分钟只校现价），枢轴加昨日今日高低与整数关口校准，仅供参考",
            updatedAt: iso.string(from: Date()), levels: levels,
            title: "\(m.label)每日点位（本地版自动算）", sessions: sessions,
            slot: "computed", kind: "computed")
        lastComputeAtByMetal[m] = Date()
        lastComputeDayByMetal[m] = curDayKey
        if metal == m && calcMode == .local {
            selectedDate = dateText(Date())
            levelsStatus = "本地版自动算：\(calNote)，\(prevDateText)昨日高低收枢轴"
        }
    }

    // MARK: 三源K线（金十主/法布备/东财备自动切，缺根自动补）

    private var tickCount = 0

    func loadCandles() async {
        let m = metal
        let p = period
        let want = 2000
        let jin = Jin10Client.shared
        if let base = await jin.candles(symbol: m.symbol,
                                        fetchSeconds: p.baseSeconds,
                                        lmt: want * p.factor,
                                        subscribe: true,
                                        waitForDisk: true),
           !base.isEmpty {
            guard metal == m, period == p else { return } // 切换后旧结果不串品种/周期
            candles = Array(aggregateCandles(base, periodSec: p.seconds).suffix(want))
            sourceLabel = jin.sourceStateText()
            status = "\(jin.statusText) · K线 \(candles.count) 根"
            if let q = await jin.quote(symbol: m.symbol) {
                guard metal == m else { return }
                bid = min(q.bid, q.ask); ask = max(q.bid, q.ask)
                quoteUpdatedAt = q.at
            }
            extendWithLivePrice()
            if calcMode == .local { await recomputeLocal(force: false, for: m) }
            return
        }
        guard metal == m, period == p else { return }
        // 手动选源没数据如实标未连接，不偷切；只有自动才法布→东财直拉兜底
        if sourceMode != .auto {
            sourceLabel = jin.sourceStateText()
            status = "\(jin.statusText) · K线暂无（手动不自动切源）"
            return
        }
        if let r = await AltSources.fetch(symbol: m.symbol,
                                          fetchSeconds: p.seconds,
                                          size: want),
           !r.candles.isEmpty {
            guard metal == m, period == p else { return }
            candles = Array(r.candles.suffix(want))
            sourceLabel = "选择自动·实际\(r.source)备用"
            status = "\(r.source)备用 · K线 \(candles.count) 根（金十恢复自动切回）"
            if let q = r.quote {
                bid = min(q.bid, q.ask); ask = max(q.bid, q.ask)
                quoteUpdatedAt = q.at
            }
            extendWithLivePrice()
            if calcMode == .local { await recomputeLocal(force: false, for: m) }
        } else {
            guard metal == m, period == p else { return }
            status = "三源K线都没拉到（未连接），下拉或点更新重试"
        }
    }

    func refreshQuote() async {
        let m = metal
        let jin = Jin10Client.shared
        if let q = await jin.quote(symbol: m.symbol), q.bid > 0, q.ask > 0 {
            guard metal == m else { return }
            bid = min(q.bid, q.ask); ask = max(q.bid, q.ask)
            quoteUpdatedAt = q.at
            sourceLabel = jin.sourceStateText()
            extendWithLivePrice()
        }
        checkBreakoutRecalc()
        // 每约15秒重拉K线尾部：新根进来、缺口补齐、源切换都跟上
        tickCount += 1
        if tickCount % 6 == 0 {
            await loadCandles()
        }
    }

    // 现价跌破支撑一/突破阻力一：本期点位标过期，自动重拉三源
    // 中转最新点位（服务端按现价重算）；没破位清提示不打扰。
    // 本地版自动算点位破位只提示看下一档，不联网拉网络版。
    func checkBreakoutRecalc() {
        let mid = midPrice
        guard mid > 0, let issue = issues.first else { return }
        var side = ""
        if let sup = issue.levels.first(where: { $0.name == "支撑一" }), mid < sup.low {
            side = "跌破支撑一\(fmt(sup.low))"
        } else if let res = issue.levels.first(where: { $0.name == "阻力一" }), mid > res.high {
            side = "突破阻力一\(fmt(res.high))"
        }
        guard !side.isEmpty else { breakoutText = ""; return }
        if isLocalComputed {
            breakoutText = "现价已\(side)，本地版自动算点位看下一档，仅供参考"
            return
        }
        breakoutText = "现价已\(side)，本期点位已过期，自动重算中…"
        let key = "\(metal.rawValue)|\(issue.updatedAt)|\(side)"
        if key == breakoutRecalcKey, let at = breakoutRecalcAt,
           Date().timeIntervalSince(at) < 600 { return }
        breakoutRecalcKey = key
        breakoutRecalcAt = Date()
        Task { await updateLevels() }
    }

    // 最新价实时续接：把实时中间价续到最后一根/新一根
    func extendWithLivePrice() {
        let mid = midPrice
        guard mid > 0, var last = candles.last else { return }
        let nowSec = Int64(Date().timeIntervalSince1970)
        let bucket = AltSources.align(t: nowSec, sec: period.seconds)
        if bucket > last.t {
            candles.append(Candle(t: bucket, o: mid, h: mid, l: mid, c: mid, v: 0))
        } else {
            last = Candle(t: last.t, o: last.o, h: max(last.h, mid), l: min(last.l, mid), c: mid, v: last.v)
            candles[candles.count - 1] = last
        }
    }
}

let goldAccent = Color(red: 0.96, green: 0.80, blue: 0.42)
let goldDeep = Color(red: 0.85, green: 0.62, blue: 0.20)
let cardBg = Color(red: 0.10, green: 0.07, blue: 0.20)
let purpleAccent = Color(red: 0.65, green: 0.38, blue: 1.0)
let purpleDeep = Color(red: 0.23, green: 0.10, blue: 0.48)
let purpleCard = Color(red: 0.11, green: 0.08, blue: 0.22)

func levelColor(_ kind: String) -> Color {
    switch kind {
    case "resistance": return Color(red: 0.95, green: 0.32, blue: 0.30)
    case "support": return Color(red: 0.20, green: 0.85, blue: 0.55)
    default: return purpleAccent
    }
}

func chineseTimeText(_ iso: String) -> String {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    var d = f.date(from: iso)
    if d == nil {
        f.formatOptions = [.withInternetDateTime]
        d = f.date(from: iso)
    }
    guard let date = d else { return iso }
    let out = DateFormatter()
    out.dateFormat = "yyyy年M月d日 HH:mm"
    out.timeZone = TimeZone(identifier: "Asia/Shanghai")
    return out.string(from: date)
}

func fmtPrice(_ v: Double, decimals: Int = 2) -> String {
    String(format: "%." + String(decimals) + "f", v)
}

func quoteTimeText(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "HH:mm:ss"
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    return f.string(from: date)
}

func distanceText(level: LevelItem, mid: Double, decimals: Int = 2) -> String {
    guard mid > 0 else { return "" }
    if mid >= level.low && mid <= level.high { return "现价在此区" }
    let target = mid < level.low ? level.low : level.high
    let diff = target - mid
    return "离现价\(diff > 0 ? "+" : "")\(fmtPrice(diff, decimals: decimals))点"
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

struct GoldLevelsScrollOffsetKey7: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct ContentView: View {
    @StateObject var store = LevelsStore()
    @AppStorage("goldLevelsVisibleBarsV1") var visibleBars: Double = 120
    @State var offsetBars: Double = 0
    @State var yScale: Double = 1
    @State var crosshair: CGPoint? = nil
    @State var dragStartOffset: Double = 0
    @State var dragStartBars: Double = 120
    @State var dragStartYScale: Double = 1
    @State var pinchStartBars: Double = 120
    @State var calendarMonth: Date = Date()
    // 1.9构建11：日历/全部历史点位折叠，默认折叠，点标题展开/收起并记住
    @AppStorage("goldLevelsCalendarExpandedV1") var calendarExpanded: Bool = false
    @AppStorage("goldLevelsHistoryExpandedV1") var historyExpanded: Bool = false
    @AppStorage("goldLevelsSessionsExpandedV1") var sessionsExpanded: Bool = false
    // app内更新（打开自动查、自动弹，只推最新）
    @State var updateInfo: GoldLevelsUpdateInfo? = nil
    @State var updateChecking: Bool = false
    @State var showUpdateAlert: Bool = false
    @State var updateMessage: String = ""
    @State var showUpdateMessage: Bool = false
    @State var showBackToTop7: Bool = false

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerView.id("goldLevelsTop7")
                metalBar
                calcModeBar
                directionCard
                scaleView
                keyLevelsView
                calendarSection
                issueList
                sessionSection
                VStack(spacing: 8) {
                    periodBar
                    chartView
                }
                .padding(10)
                .background(purpleCard)
                .cornerRadius(16)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.10), lineWidth: 1))
                sourceModeBar
                updateButton
                Button(updateChecking ? "检查更新中…" : "检查更新（当前版本 \(GoldLevelsUpdateChecker.currentVersion) 构建\(GoldLevelsUpdateChecker.currentBuild)）") {
                    checkForAppUpdate(manual: true)
                }
                .font(.footnote)
                .foregroundColor(goldAccent)
                Text("黄金/白银切换记住选择，两品种点位、K线、报价独立不串；白银3位小数。切换栏下面三个按钮选算法并记住，黄金白银都一样：云端版是公式算（拉云端最新期），网络版是楠宝算（联网拉最新期，白银网络版未上线时明示未上线），本地版是自动算（07:00交易日切分只用已收日线，金十法布昨日高低收互校，枢轴加昨日今日高低与整数关口校准，阻力在现价上方、支撑在现价下方；东财只有当日分钟只校现价）。手动选源四档记住选择：选自动才金十主、法布备（K线延迟约10-20分钟）、东财备（当日1分钟聚合、无买卖价）轮切；手动选哪家只看哪家，断了标未连接/已过期不偷切，选择与实际源在顶部标明。K线按北京时间周期桶对齐、缺根自动补齐，现价跌破支撑一或突破阻力一自动标过期并重算点位，现价实时买卖中间价每2-3秒刷新、最后一根K线实时续接。一天更新4次（北京时间）：08:10亚盘、14:30欧盘、20:00美盘、次日05:20复盘。周六周日为复盘报告+周一分析。打开App点「更新点位」即可，设置和历史点位覆盖装保留。")
                    .font(.footnote)
                    .foregroundColor(.gray)
                Text("淑楠点位 v\(GoldLevelsUpdateChecker.currentVersion) 构建\(GoldLevelsUpdateChecker.currentBuild)")
                    .font(.caption2).foregroundColor(.gray)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(GeometryReader { geo in
                Color.clear.preference(key: GoldLevelsScrollOffsetKey7.self, value: geo.frame(in: .named("goldLevelsScroll7")).minY)
            })
        }
        .coordinateSpace(name: "goldLevelsScroll7")
        .onPreferenceChange(GoldLevelsScrollOffsetKey7.self) { minY in
            let show = minY < -600
            if show != showBackToTop7 { withAnimation(.easeInOut(duration: 0.2)) { showBackToTop7 = show } }
        }
        .overlay(alignment: .bottomTrailing) {
            // 1.6构建8：真机滚动偏移回调没触发导致滑到底也没按钮，
            // 改常显悬浮，滑过一屏和底部都必可见，点一下回顶。
            Group {
                Button {
                    withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo("goldLevelsTop7", anchor: .top) }
                } label: {
                    VStack(spacing: 1) {
                        Image(systemName: "chevron.up")
                        Text("顶部").font(.caption2.bold())
                    }
                    .foregroundColor(.black)
                    .frame(width: 56, height: 56)
                    .background(goldAccent)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
                }
                .padding(.trailing, 16)
                .padding(.bottom, 22)
                .transition(.opacity)
            }
        }
        }
        .background(Color(red: 0.04, green: 0.02, blue: 0.09))
        .foregroundColor(.white)
        .onAppear {
            store.start()
            checkForAppUpdate(manual: false)
        }
        .alert("有新版", isPresented: $showUpdateAlert) {
            Button("下载更新") {
                if let url = updateInfo?.ipaUrl {
                    UIApplication.shared.open(url)
                }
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

    var dayChange: (diff: Double, pct: Double)? {
        let mid = store.midPrice
        guard mid > 0, !store.candles.isEmpty else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone.current
        let startOfDay = cal.startOfDay(for: Date())
        let openTime = cal.date(byAdding: .hour, value: 7, to: startOfDay) ?? startOfDay
        let target = Int64(openTime.timeIntervalSince1970)
        let base = store.candles.last(where: { $0.t <= target })?.c ?? store.candles.first?.o ?? 0
        guard base > 0 else { return nil }
        let diff = mid - base
        return (diff, diff / base * 100)
    }

    // 1.9构建11：5号大方向仪表盘，黄金/白银切换记住
    var metalBar: some View {
        HStack(spacing: 4) {
            ForEach(Metal.allCases, id: \.rawValue) { m in
                Button {
                    store.switchMetal(m)
                    offsetBars = 0; crosshair = nil; yScale = 1
                } label: {
                    Text(m.label)
                        .font(.headline).bold()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(store.metal == m ? purpleAccent : Color.clear)
                        .foregroundColor(store.metal == m ? Color.white : Color.white.opacity(0.55))
                        .cornerRadius(22)
                }
            }
        }
        .padding(4)
        .background(purpleDeep.opacity(0.55))
        .cornerRadius(26)
    }

    // 1.18构建20：黄金/白银切换栏正下方，云端版/本地版/网络版三个按钮一排，
    // 云端版公式算、本地版自动算、网络版楠宝算，切换记住，黄金白银共用
    var calcModeBar: some View {
        HStack(spacing: 4) {
            ForEach(CalcMode.allCases, id: \.rawValue) { mode in
                Button {
                    store.switchCalcMode(mode)
                } label: {
                    VStack(spacing: 1) {
                        Text(mode.label).font(.headline).bold()
                        Text(mode.subtitle).font(.caption2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(store.calcMode == mode ? purpleAccent : Color.clear)
                    .foregroundColor(store.calcMode == mode ? Color.white : Color.white.opacity(0.55))
                    .cornerRadius(20)
                }
                .accessibilityLabel("\(mode.label)\(mode.subtitle)")
            }
        }
        .padding(4)
        .background(purpleDeep.opacity(0.55))
        .cornerRadius(24)
    }

    var headerView: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center) {
                Text("淑楠点位").font(.system(size: 28, weight: .heavy)).foregroundColor(.white)
                Spacer()
                Button(store.updating ? "更新中…" : "更新点位") {
                    Task { await store.updateLevels(); await store.loadCandles() }
                }
                .font(.headline).bold().foregroundColor(purpleAccent)
                .disabled(store.updating)
            }
            HStack(spacing: 6) {
                Circle().fill(store.quoteUpdatedAt == nil ? Color.orange : Color.green).frame(width: 6, height: 6)
                Text("\(store.metal.symbol) · \(store.sourceLabel)\(store.quoteUpdatedAt.map { " · 更新 " + quoteTimeText($0) } ?? " · 等待实时价")")
                    .font(.caption2).foregroundColor(.gray).lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                if store.bid > 0 && store.ask > 0 {
                    Text("买 \(store.fmt(store.bid)) 卖 \(store.fmt(store.ask))")
                        .font(.caption2).foregroundColor(.gray)
                }
            }
        }
    }

    var directionCard: some View {
        VStack(spacing: 8) {
            if let issue = store.selectedIssue {
                let parts = issue.direction.split(separator: "，", maxSplits: 1).map(String.init)
                let head = parts.first ?? issue.direction
                let tail = parts.count > 1 ? parts[1] : ""
                let boundary = issue.levels.first(where: { $0.name == "多空分界" })
                Text("\(store.metal.label) · \(store.calcMode.label)（\(store.calcMode.subtitle)）")
                    .font(.headline).foregroundColor(Color.white.opacity(0.85))
                Text(head)
                    .font(.system(size: 46, weight: .heavy)).foregroundColor(.white)
                    .lineLimit(1).minimumScaleFactor(0.55)
                Text(store.midPrice > 0 ? store.fmt(store.midPrice) : "--.--")
                    .font(.system(size: 44, weight: .heavy))
                    .foregroundColor(Color(red: 1.0, green: 0.82, blue: 0.10))
                    .lineLimit(1).minimumScaleFactor(0.7)
                if let b = boundary {
                    Text("分界 \(store.fmt(b.low)) · 上方偏多 · 下方转弱")
                        .font(.subheadline).foregroundColor(Color.white.opacity(0.9))
                }
                if !tail.isEmpty {
                    Text(tail).font(.footnote).foregroundColor(Color.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                }
                Divider().background(Color.white.opacity(0.25))
                VStack(alignment: .leading, spacing: 5) {
                    Text("\(issue.date) · \(issue.scenario)")
                        .font(.footnote).lineSpacing(4).foregroundColor(Color.white.opacity(0.92))
                    if !issue.event.isEmpty {
                        Text(issue.event).font(.caption)
                            .foregroundColor(Color(red: 1.0, green: 0.75, blue: 0.35)).lineSpacing(3)
                    }
                    Text("点位更新于 \(chineseTimeText(issue.updatedAt)) · \(store.levelsStatus)")
                        .font(.caption2).foregroundColor(Color.white.opacity(0.65))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("\(store.metal.label) · \(store.calcMode.label)（\(store.calcMode.subtitle)）")
                    .font(.headline).foregroundColor(.white.opacity(0.85))
                Text(store.calcMode == .network && store.metal == .silver
                     ? "网络版白银未上线" : "点位加载中…")
                    .font(.system(size: 34, weight: .heavy)).foregroundColor(.white)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(store.levelsStatus).font(.caption)
                    .foregroundColor(Color.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                Text(store.midPrice > 0 ? store.fmt(store.midPrice) : "--.--")
                    .font(.system(size: 40, weight: .heavy))
                    .foregroundColor(Color(red: 1.0, green: 0.82, blue: 0.10))
            }
            if !store.breakoutText.isEmpty {
                Text(store.breakoutText).font(.caption).bold().foregroundColor(.orange)
            }
            Text(store.status).font(.caption2).foregroundColor(Color.white.opacity(0.6))
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [Color(red: 0.38, green: 0.16, blue: 0.78), Color(red: 0.25, green: 0.10, blue: 0.55)],
                                   startPoint: .top, endPoint: .bottom))
        .cornerRadius(28)
    }

    // 1.16构建18 颜色进度条标尺按价位排序+方向箭头在进度条上面：五档从低到高排在条上
    // 本地版分界可能高于阻力一（如分界3568、阻力一3534），不能写死
    // 支撑二/支撑一/分界/阻力一/阻力二顺序，否则价位看着倒挂。排序后
    // 标签、颜色、圆点、现价白点都跟着真实价位走，左低右高。
    var scaleView: some View {
        let issue = store.selectedIssue
        // 每档取显示价：支撑取下沿、阻力取上沿、分界取原值，再按价位排序
        let rawEntries: [(name: String, label: String, color: Color, price: Double)] = [
            ("支撑二", "支撑二", levelColor("support")),
            ("支撑一", "支撑一", levelColor("support")),
            ("多空分界", "分界", Color(red: 1.0, green: 0.82, blue: 0.10)),
            ("阻力一", "阻力一", levelColor("resistance")),
            ("阻力二", "阻力二", levelColor("resistance")),
        ].map { item in
            let lv = issue?.levels.first(where: { $0.name == item.0 })
            let price = lv.map { (item.0 == "阻力一" || item.0 == "阻力二") ? $0.high : $0.low } ?? 0
            return (name: item.0, label: item.1, color: item.2, price: price)
        }
        let entries = rawEntries.sorted { $0.price < $1.price }
        let labels = entries.map { $0.label }
        let colors = entries.map { $0.color }
        let prices = entries.map { $0.price }
        let mid = store.midPrice
        let hasScale = prices.allSatisfy { $0 > 0 } && prices[4] > prices[0]
        // 现价在标尺上的位置0到1：档位等距，档内按价格比例插值
        var fraction: Double = 0.5
        var zoneText = "现价位置"
        if hasScale && mid > 0 {
            if mid <= prices[0] {
                fraction = 0
                zoneText = "现价在\(labels[0])下方"
            } else if mid >= prices[4] {
                fraction = 1
                zoneText = "现价在\(labels[4])上方"
            } else {
                for i in 0..<4 where mid >= prices[i] && mid <= prices[i + 1] {
                    let span = prices[i + 1] - prices[i]
                    let inner = span > 0 ? (mid - prices[i]) / span : 0
                    fraction = (Double(i) + inner) / 4.0
                    zoneText = "现价在\(labels[i])与\(labels[i + 1])之间"
                    break
                }
            }
        }
        // 渐变跟着排序后的五档颜色走，分界黄点在哪一档黄就落在哪
        let gradient = LinearGradient(
            stops: (0..<5).map { .init(color: colors[$0], location: CGFloat($0) / 4.0) },
            startPoint: .leading, endPoint: .trailing)
        // 进度条方向大字：左边低价支撑绿、右边高价阻力红，分界黄按价位落位
        // 白点在分界左边偏空转弱，右边偏多，一眼看清方向
        let boundaryPrice = entries.first(where: { $0.name == "多空分界" })?.price ?? 0
        let directionBig = (hasScale && mid > 0 && boundaryPrice > 0)
            ? (mid >= boundaryPrice ? "偏多" : "偏空") : "方向"
        let directionColor: Color = directionBig == "偏多" ? levelColor("resistance")
            : directionBig == "偏空" ? levelColor("support") : .white
        let directionHint = (hasScale && mid > 0 && boundaryPrice > 0)
            ? (mid >= boundaryPrice ? "白点在分界右边 · 站上分界偏多" : "白点在分界左边 · 分界下方偏空转弱")
            : "白点是现价 · 左边支撑 · 右边阻力"
        return VStack(spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Text(directionBig)
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundColor(directionColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(zoneText).font(.footnote).bold().foregroundColor(.white.opacity(0.9))
                    Text(directionHint).font(.caption2).foregroundColor(.white.opacity(0.65))
                }
                Spacer()
                Text(mid > 0 ? "现价 \(store.fmt(mid))" : "现价 --")
                    .font(.footnote).bold()
                    .foregroundColor(Color(red: 1.0, green: 0.82, blue: 0.10))
            }
            HStack(spacing: 0) {
                Text("低 ← 支撑").font(.caption).bold().foregroundColor(levelColor("support"))
                Spacer()
                Text("按价位从低到高").font(.caption2).foregroundColor(.white.opacity(0.55))
                Spacer()
                Text("阻力 → 高").font(.caption).bold().foregroundColor(levelColor("resistance"))
            }
            // 方向箭头在进度条上面：偏空大箭头向左（绿），偏多向右（红）
            HStack(spacing: 8) {
                if directionBig == "偏空" {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 30, weight: .heavy))
                    Text("方向箭头 偏空向左").font(.headline).bold()
                    Image(systemName: "arrow.left")
                        .font(.system(size: 30, weight: .heavy))
                } else if directionBig == "偏多" {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 30, weight: .heavy))
                    Text("方向箭头 偏多向右").font(.headline).bold()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 30, weight: .heavy))
                } else {
                    Image(systemName: "arrow.left.and.right")
                        .font(.system(size: 26, weight: .heavy))
                    Text("方向箭头 待现价").font(.headline).bold()
                }
            }
            .foregroundColor(directionColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(directionColor.opacity(0.16))
            .cornerRadius(12)
            GeometryReader { geo in
                let w = geo.size.width
                let inset: CGFloat = 18
                let trackW = max(w - inset * 2, 1)
                let markerX = inset + trackW * CGFloat(fraction)
                ZStack(alignment: .leading) {
                    // 底条：整条渐变压暗
                    Capsule().fill(gradient).opacity(0.28)
                        .frame(width: trackW, height: 14)
                        .offset(x: inset)
                    // 进度：现价走到的部分亮色填满
                    Capsule().fill(gradient)
                        .frame(width: max(trackW * CGFloat(fraction), 14), height: 14)
                        .offset(x: inset)
                    // 五档圆点
                    ForEach(0..<5, id: \.self) { i in
                        Circle().fill(colors[i])
                            .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                            .frame(width: 16, height: 16)
                            .position(x: inset + trackW * CGFloat(i) / 4.0, y: 11)
                    }
                    // 现价白点标记
                    if hasScale && mid > 0 {
                        Circle().fill(Color.white)
                            .overlay(Circle().stroke(Color.black.opacity(0.55), lineWidth: 2))
                            .frame(width: 20, height: 20)
                            .shadow(color: .black.opacity(0.45), radius: 3, y: 1)
                            .position(x: markerX, y: 11)
                    }
                }
            }
            .frame(height: 22)
            HStack(spacing: 0) {
                ForEach(0..<5, id: \.self) { i in
                    VStack(spacing: 1) {
                        Text(labels[i]).font(.subheadline).bold().foregroundColor(colors[i])
                        Text(prices[i] > 0 ? store.fmt(prices[i]) : "--")
                            .font(.caption2).foregroundColor(.white.opacity(0.65))
                            .lineLimit(1).minimumScaleFactor(0.65)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .background(purpleCard.opacity(0.65))
        .cornerRadius(16)
    }

    func sparkline(color: Color) -> some View {
        Canvas { ctx, size in
            let closes = store.candles.suffix(80).map { $0.c }
            guard closes.count > 1, let lo = closes.min(), let hi = closes.max(), hi > lo else { return }
            var path = Path()
            for (i, v) in closes.enumerated() {
                let x = size.width * CGFloat(i) / CGFloat(closes.count - 1)
                let y = size.height - CGFloat((v - lo) / (hi - lo)) * (size.height - 4) - 2
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            ctx.stroke(path, with: .color(color.opacity(0.75)), lineWidth: 1.2)
        }
        .frame(height: 22)
    }

    var keyLevelsView: some View {
        VStack(spacing: 8) {
            if let issue = store.selectedIssue {
                let order = ["多空分界", "阻力一", "阻力二", "支撑一", "支撑二"]
                let sorted = issue.levels.sorted {
                    (order.firstIndex(of: $0.name) ?? 99) < (order.firstIndex(of: $1.name) ?? 99)
                }
                ForEach(sorted) { lv in
                    HStack(spacing: 10) {
                        Circle().fill(levelColor(lv.kind)).frame(width: 12, height: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lv.name).font(.headline).foregroundColor(.white)
                            Text(lv.high != lv.low ? "\(store.fmt(lv.low)) - \(store.fmt(lv.high))" : store.fmt(lv.low))
                                .font(.headline).bold().foregroundColor(levelColor(lv.kind))
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 4)
                        Text(lv.name == "多空分界" ? "站稳偏多，跌破转弱" : lv.name == "阻力一" ? "反抽承压" :
                             lv.name == "阻力二" ? "突破打开上行" : lv.name == "支撑一" ? "回踩看承接" : "失守防加速下行")
                            .font(.footnote).foregroundColor(Color.white.opacity(0.55))
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(purpleCard).cornerRadius(16)
                }
            }
        }
    }

    var sourceModeBar: some View {
        HStack(spacing: 8) {
            Text("数据源").font(.footnote).foregroundColor(.gray)
            HStack(spacing: 4) {
                ForEach(SourceMode.allCases, id: \.rawValue) { m in
                    Button(m.label) { store.setSourceMode(m) }
                        .font(.footnote).bold()
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(store.sourceMode == m ? goldAccent : Color.clear)
                        .foregroundColor(store.sourceMode == m ? Color.black : Color.white.opacity(0.85))
                        .cornerRadius(16)
                }
            }
            .padding(4)
            .background(Color.white.opacity(0.08))
            .cornerRadius(20)
            Spacer()
            Text(store.updating ? "更新中…" : "已更新")
                .font(.caption).foregroundColor(.gray)
        }
    }

    var updateButton: some View {
        Button(action: {
            Task {
                await store.updateLevels()
                await store.loadCandles()
            }
        }) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.clockwise")
                Text(store.updating ? "更新中…" : "更新点位")
            }
            .font(.headline).bold()
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(purpleAccent)
            .foregroundColor(.white)
            .cornerRadius(14)
            .shadow(color: goldAccent.opacity(0.35), radius: 10, y: 4)
        }
        .disabled(store.updating)
    }

    var periodBar: some View {
        // 1.6构建8：周期一行等宽横排、根数/历史线/回到最新第二行，
        // 不再一整行塞满把15分1时4时日线压成竖排。
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(chartPeriods) { p in
                    Button(p.name) { store.switchPeriod(p) }
                        .font(.footnote).bold()
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(store.period == p ? goldAccent : Color.clear)
                        .foregroundColor(store.period == p ? Color.black : Color.white.opacity(0.8))
                        .cornerRadius(14)
                }
            }
            .padding(4)
            .background(Color.white.opacity(0.08))
            .cornerRadius(18)
            HStack(spacing: 6) {
                Text("K线 \(store.candles.count)根 ●")
                    .font(.caption2).foregroundColor(goldAccent)
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(Color.white.opacity(0.08)).cornerRadius(12)
                Spacer(minLength: 4)
                Button(store.showHistory ? "历史线开" : "历史线关") { store.toggleHistory() }
                    .font(.caption2).foregroundColor(.white.opacity(0.85))
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(Color.white.opacity(0.08)).cornerRadius(12)
                Button("回到最新") {
                    visibleBars = 120; offsetBars = 0; yScale = 1; crosshair = nil
                }
                .font(.caption2).foregroundColor(.white.opacity(0.85))
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(Color.white.opacity(0.08)).cornerRadius(12)
            }
        }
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


    struct ChartLabel: Identifiable {
        var id: String { text }
        let text: String
        let kind: String
        let y: CGFloat
    }

    func makeChartLabels(issue: LevelIssue, height: CGFloat, yFor: (Double) -> CGFloat) -> [ChartLabel] {
        var items: [ChartLabel] = issue.levels.map { lv in
            ChartLabel(text: "\(lv.name)  \(store.fmt(lv.low))\(lv.high != lv.low ? "-\(store.fmt(lv.high))" : "")",
                       kind: lv.kind,
                       y: max(12, min(height - 40, yFor((lv.low + lv.high) / 2))))
        }
        if store.midPrice > 0 {
            items.append(ChartLabel(text: "现价  \(store.fmt(store.midPrice))", kind: "pivot",
                                    y: max(12, min(height - 40, yFor(store.midPrice)))))
        }
        items.sort { $0.y < $1.y }
        var placed: [CGFloat] = []
        var out: [ChartLabel] = []
        for item in items {
            var y = item.y
            for py in placed where abs(y - py) < 24 { y = py + 24 }
            y = min(y, height - 40)
            placed.append(y)
            out.append(ChartLabel(text: item.text, kind: item.kind, y: y))
        }
        return out
    }

    var chartView: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height: CGFloat = 360
            let axisW: CGFloat = store.metal == .silver ? 58 : 46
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
                                ctx.fill(Path(rect), with: .color(levelColor(lv.kind).opacity(0.05)))
                            }
                        }
                    }
                    // 当天/选中点位色带+线
                    if let issue = store.selectedIssue {
                        for lv in issue.levels {
                            let y1 = yFor(lv.high)
                            let y2 = yFor(lv.low)
                            let rect = CGRect(x: 0, y: min(y1, y2), width: plotW, height: max(1.5, abs(y2 - y1)))
                            ctx.fill(Path(rect), with: .color(levelColor(lv.kind).opacity(0.13)))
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
                // 点位标签在图内右侧完整显示，纵向避让不重叠不裁切
                if let issue = store.selectedIssue {
                    ForEach(makeChartLabels(issue: issue, height: height, yFor: yFor)) { item in
                        Text(item.text)
                            .font(.system(size: 11, weight: .bold))
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(levelColor(item.kind).opacity(0.88))
                            .foregroundColor(.white)
                            .cornerRadius(7)
                            .frame(width: store.metal == .silver ? 196 : 172, alignment: .trailing)
                            .position(x: plotW - (store.metal == .silver ? 102 : 90), y: item.y)
                    }
                    ForEach(0..<5, id: \.self) { i in
                        let price = pHi - (pHi - pLo) * Double(i) / 4
                        Text(store.fmt(price))
                            .font(.system(size: 9)).foregroundColor(.gray)
                            .position(x: plotW + axisW / 2, y: 12 + (height - 52) * CGFloat(i) / 4)
                    }
                }
                if let cp = crosshair {
                    let price = pHi - Double(cp.y / height) * (pHi - pLo)
                    let idx = Int(cp.x / slotW)
                    let timeText = (idx >= 0 && idx < bars.count) ? fmtTime(bars[idx].t) : ""
                    Text("\(timeText)  \(store.fmt(price))")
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
        .frame(height: 360)
    }

    var sessionSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { sessionsExpanded.toggle() }
            } label: {
                HStack {
                    Text("三盘分析与复盘").font(.headline).foregroundColor(.white)
                    Spacer()
                    Text(sessionsExpanded ? "折叠 ⌄" : "展开 >").font(.footnote).foregroundColor(Color.white.opacity(0.6))
                }
                .padding(.horizontal, 14).padding(.vertical, 14)
                .background(purpleCard).cornerRadius(16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if sessionsExpanded, let issue = store.selectedIssue {
                if isWeekendDate(issue.date) || issue.reportType == "weekend" {
                    Text(issue.reviewText ?? issue.scenario).font(.footnote)
                    Text("周一分析").font(.subheadline).bold().foregroundColor(.yellow)
                    Text(issue.mondayText ?? "周一分析待周末复盘更新后显示，点「更新点位」拉最新。").font(.footnote)
                }
                let defaults: [(String, String)] = [("亚盘", "08:10"), ("欧盘", "14:30"), ("美盘", "20:00"), ("复盘", "次日05:20")]
                ForEach(defaults, id: \.0) { pair in
                    let found = issue.sessions?.first(where: { $0.name.contains(pair.0) })
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Image(systemName: pair.0 == "亚盘" ? "sun.max.fill" : pair.0 == "欧盘" ? "globe" : pair.0 == "美盘" ? "moon.fill" : "doc.text.fill")
                                .foregroundColor(pair.0 == "亚盘" ? goldAccent : pair.0 == "欧盘" ? Color.cyan : Color.purple)
                            Text(pair.0).bold().foregroundColor(goldAccent)
                            Text(found?.time ?? pair.1).font(.caption).foregroundColor(.gray)
                            Spacer()
                            Text(found?.direction ?? "待更新").font(.footnote).bold()
                                .multilineTextAlignment(.trailing)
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
                    .background(cardBg)
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.10), lineWidth: 1))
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
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { calendarExpanded.toggle() }
            } label: {
                HStack {
                    Text("日历  点日期看当日分析").font(.headline).foregroundColor(.white)
                    Spacer()
                    Text(calendarExpanded ? "折叠" : "展开").font(.footnote).foregroundColor(Color.white.opacity(0.6))
                    Image(systemName: calendarExpanded ? "chevron.up" : "chevron.down")
                        .font(.footnote).foregroundColor(Color.white.opacity(0.6))
                }
                .padding(.horizontal, 14).padding(.vertical, 14)
                .background(purpleCard).cornerRadius(16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if calendarExpanded {
            HStack {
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
                                    store.pickDate(cellText)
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
    }

    var issueList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { historyExpanded.toggle() }
            } label: {
                HStack {
                    Text("全部历史点位 · \(store.metal.label)").font(.headline).foregroundColor(.white)
                    Spacer()
                    Text(historyExpanded ? "折叠" : "展开").font(.footnote).foregroundColor(Color.white.opacity(0.6))
                    Image(systemName: historyExpanded ? "chevron.up" : "chevron.down")
                        .font(.footnote).foregroundColor(Color.white.opacity(0.6))
                }
                .padding(.horizontal, 14).padding(.vertical, 14)
                .background(purpleCard).cornerRadius(16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if historyExpanded {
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
                            Text("\(lv.name) \(store.fmt(lv.low))\(lv.high != lv.low ? "-\(store.fmt(lv.high))" : "")")
                                .font(.footnote)
                            if issue.date == store.selectedDate && store.midPrice > 0 {
                                Text(distanceText(level: lv, mid: store.midPrice, decimals: store.metal.decimals))
                                    .font(.caption).bold().foregroundColor(.yellow)
                            }
                            if let note = lv.note {
                                Text(note).font(.caption).foregroundColor(.gray)
                            }
                        }
                    }
                    Text("更新于 \(chineseTimeText(issue.updatedAt))").font(.caption2).foregroundColor(.gray)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(issue.date == store.selectedDate ? Color.yellow.opacity(0.15) : Color.gray.opacity(0.15))
                .cornerRadius(10)
                .onTapGesture { store.pickDate(issue.date) }
            }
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

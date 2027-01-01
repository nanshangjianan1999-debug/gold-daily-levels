import Foundation
import CryptoKit
import Compression

// 金十数据（交易侠行情网关）客户端：游客登录 + WebSocket 高级报价/K线订阅 +
// 历史目录文件下载。协议为小端二进制，字符串=u16LE长度+UTF8，价格=i64/1e6。
// 2026-12-24 沙盒实测通：报价含买卖价、首批/实时K线、历史文件（单文件≤1000根）。
// 非官方逆向协议，官网升级后版本串可能要跟着改；游客账号持久化复用不反复注册。

struct JinQuote {
    let latest: Double
    let bid: Double
    let ask: Double
    let open: Double
    let prevClose: Double
    let at: Date
}

private struct BinWriter {
    var bytes: [UInt8] = []
    mutating func u8(_ v: UInt8) { bytes.append(v) }
    mutating func i8(_ v: Int8) { bytes.append(UInt8(bitPattern: v)) }
    mutating func u16(_ v: UInt16) { bytes += [UInt8(v & 0xff), UInt8(v >> 8)] }
    mutating func i32(_ v: Int32) { u32(UInt32(bitPattern: v)) }
    mutating func u32(_ v: UInt32) {
        bytes += [UInt8(v & 0xff), UInt8((v >> 8) & 0xff), UInt8((v >> 16) & 0xff), UInt8(v >> 24)]
    }
    mutating func i64(_ v: Int64) {
        var x = UInt64(bitPattern: v)
        for _ in 0..<8 { bytes.append(UInt8(x & 0xff)); x >>= 8 }
    }
    mutating func str(_ s: String) {
        let utf = Array(s.utf8)
        u16(UInt16(min(utf.count, 65535)))
        bytes += utf
    }
}

private struct BinReader {
    let bytes: [UInt8]
    var pos = 0
    var remaining: Int { bytes.count - pos }
    mutating func u8() -> UInt8 { defer { pos += 1 }; return pos < bytes.count ? bytes[pos] : 0 }
    mutating func i8() -> Int8 { Int8(bitPattern: u8()) }
    mutating func u16() -> UInt16 {
        let a = UInt16(u8()); let b = UInt16(u8()); return a | (b << 8)
    }
    mutating func i16() -> Int16 { Int16(bitPattern: u16()) }
    mutating func u32() -> UInt32 {
        var v: UInt32 = 0
        for i in 0..<4 { v |= UInt32(u8()) << (8 * i) }
        return v
    }
    mutating func i32() -> Int32 { Int32(bitPattern: u32()) }
    mutating func u64() -> UInt64 {
        var v: UInt64 = 0
        for i in 0..<8 { v |= UInt64(u8()) << (8 * i) }
        return v
    }
    mutating func i64() -> Int64 { Int64(bitPattern: u64()) }
    mutating func str() -> String {
        let n = Int(u16())
        guard n > 0, pos + n <= bytes.count else { pos = bytes.count; return "" }
        defer { pos += n }
        return String(bytes: bytes[pos..<(pos + n)], encoding: .utf8) ?? ""
    }
    mutating func price() -> Double { Double(i64()) / 1_000_000 }
    mutating func candle() -> Candle {
        let t = i64(); let h = price(); let o = price(); let l = price(); let c = price()
        let v = Double(i64()) / 1_000_000
        return Candle(t: t, o: o, h: h, l: l, c: c, v: v)
    }
}

private func xorBytes(_ data: [UInt8], key: String) -> [UInt8] {
    let k = Array(key.utf8)
    guard !k.isEmpty else { return data }
    return data.enumerated().map { $0.element ^ k[$0.offset % k.count] }
}

final class Jin10Client: @unchecked Sendable {
    static let shared = Jin10Client()
    private let lock = NSLock()
    private var ws: URLSessionWebSocketTask?
    private var xorKey: String?
    private var gatewayReady = false
    private var connecting = false
    private var quotes: [String: JinQuote] = [:] // code -> quote
    private var bars: [String: [Int64: Candle]] = [:] // "code|type" -> t -> candle
    private var barsSorted: [String: [Candle]] = [:] // 排序缓存：构建48删每秒全表排序
    private var barsDirty: Set<String> = [] // merge后标脏，下次读取才重排一次
    private var currentSub: (code: String, type: Int)?
    private var historyWanted: [String: Int] = [:]
    private var historyFetching: Set<String> = []
    private var historyAnchor: [String: Int64] = [:] // 下一页目录锚点（已翻到的最早文件起始-1），增量翻页不重下旧页
    private var historySeenFiles: [String: Set<String>] = [:]
    private var historyExhausted: Set<String> = [] // 目录返回空=金十该周期真没有更早
    private var dirWaiters: [Int: CheckedContinuation<[String]?, Never>] = [:]
    private var dirSeq = 0
    private(set) var statusText = "金十连接中…"
    // 构建167三源：金十主/法布备/东财备。lastJinQuoteAt只记金十真报价，
    // 备用报价写入quotes不冒充金十健康；altAttempt节流防每秒打备用源。
    private var lastJinQuoteAt: [String: Date] = [:]
    private var altAttemptAt: [String: Date] = [:]
    private var altBusy: Set<String> = []
    private(set) var activeSourceText = "金十主源"
    // 手动选源四档（自动/金十/法布/东财）记住选择；手动法布/东财用
    // 独立缓存只看那一家，断了标未连接/过期不偷切；自动才三源轮切。
    private var sourceMode: SourceMode = SourceMode.current
    private var manualBars: [String: [Int64: Candle]] = [:]
    private var manualQuotes: [String: JinQuote] = [:]
    private var manualAttemptAt: [String: Date] = [:]
    private var manualBusy: Set<String> = []
    private var pausedFlag = false
    // 构建56 K线持久缓存（楠哥：退出软件K线从0重新读、疯狂重复读取）：
    // 旧版 bars 只在内存，进程一退全丢，重开从最新一页往更早整段重翻。
    // 现按品种|周期把K线+翻页锚点+已见文件+到最早标记存本地文件，
    // 重开先读缓存秒出图，只增量补最新缺口+继续往更早分页，已存区间
    // 文件靠已见标记跳过不重复下载。文件在 Application Support，
    // 覆盖装保留、删App才清；坏文件自愈丢弃重拉不闪退。
    private var diskLoaded: Set<String> = []
    private var diskLoading: Set<String> = []
    private var recentSynced: Set<String> = [] // 本次运行已补过最新缺口
    // 构建166漏K修复：内部缺口检测+分页回填。旧逻辑根数够wanted就停、
    // 最新缺口补齐整页已见就停，缓存旧段+实时新段中间整段（如
    // 12-28 02:06→12:49）永远没人补。现扫描内部大缺口，按缺口
    // 区间锚点分页下载覆盖文件（已见也强制重下，防已见标记与缓存
    // 实际根对不上），去重合并排序落盘；停盘/周末/每日07:00开市
    // 前的正常缺口不误报，补不到的缺口本轮标记防死循环重试。
    private var gapAttempted: [String: Set<String>] = [:]
    private var gapScanCount: [String: Int] = [:]
    private var pendingGaps: [String: [(Int64, Int64)]] = [:]
    private var diskLastT: [String: Int64] = [:] // 缓存最后一根时间（补缺口边界）
    private var saveWork: [String: DispatchWorkItem] = [:]
    private var lastDiskSaveAt: [String: Date] = [:]
    private let diskQueue = DispatchQueue(label: "fabu.candlecache", qos: .utility)
    private var autoReconnectFlag = UserDefaults.standard.object(forKey: "jinAutoReconnectV1") as? Bool ?? true
    // 构建103无限历史闸：关时不再往更早翻页（最新缺口补齐照常），
    // 与模型开关同存档键，重启状态一致
    private var historyPagingEnabled = UserDefaults.standard.object(forKey: "infiniteHistoryOnV1") as? Bool ?? true
    func setHistoryPagingEnabled(_ on: Bool) {
        lock.lock(); historyPagingEnabled = on; lock.unlock()
    }

    func controlState() -> (connected: Bool, paused: Bool, reconnecting: Bool) {
        lock.lock(); defer { lock.unlock() }
        return (gatewayReady, pausedFlag, connecting && !gatewayReady && !pausedFlag)
    }
    func sourceModeValue() -> SourceMode {
        lock.lock(); defer { lock.unlock() }
        return sourceMode
    }
    // 当前选择与实际源明示：选择自动/金十/法布/东财 · 实际xxx
    func sourceStateText() -> String {
        lock.lock(); defer { lock.unlock() }
        return "选择\(sourceMode.label)·实际\(activeSourceText)"
    }
    func setSourceMode(_ m: SourceMode) {
        SourceMode.save(m)
        lock.lock()
        sourceMode = m
        manualAttemptAt = [:]
        altAttemptAt = [:]
        switch m {
        case .auto: activeSourceText = "金十主源"; statusText = "自动选源：金十主、法布东财备"
        case .jin10: activeSourceText = "金十（手动）"; statusText = "手动金十：断线不自动切源"
        case .fastbull: activeSourceText = "法布连接中（手动）"; statusText = "手动法布连接中，不自动切源"
        case .eastmoney: activeSourceText = "东财连接中（手动）"; statusText = "手动东财连接中，不自动切源"
        }
        lock.unlock()
        if m == .auto || m == .jin10 { ensureStarted() }
    }
    // 手动法布/东财：只拉选的那一家，对齐去重合并独立缓存，失败标未连接
    private func fetchManual(symbol: String, fetchSeconds sec: Int64, want: Int) {
        let code = Self.code(symbol)
        let type = Self.timeType(fetchSeconds: sec)
        let key = "\(code)|\(type)"
        lock.lock()
        let mode = sourceMode
        let throttled = manualAttemptAt[key].map { Date().timeIntervalSince($0) < 8 } ?? false
        let busy = manualBusy.contains(key)
        if mode.isManualAlt && !throttled && !busy {
            manualAttemptAt[key] = Date(); manualBusy.insert(key)
        }
        lock.unlock()
        guard mode.isManualAlt, !throttled, !busy else { return }
        Task {
            let r = await AltSources.fetch(symbol: symbol, fetchSeconds: sec,
                                           size: max(want, 600), only: mode)
            self.lock.lock(); self.manualBusy.remove(key)
            guard self.sourceMode == mode else { self.lock.unlock(); return }
            guard let r, let last = r.candles.last else {
                self.activeSourceText = "\(mode.label)未连接（手动）"
                self.statusText = "手动\(mode.label)未连接/已过期，不自动切源；改选自动可三源轮切"
                self.lock.unlock(); return
            }
            var dict = self.manualBars[key] ?? [:]
            for c in r.candles { dict[c.t] = c } // 对齐去重，同根以新拉为准补缺
            self.manualBars[key] = dict
            if let q = r.quote { self.manualQuotes[code] = q }
            else {
                self.manualQuotes[code] = JinQuote(
                    latest: last.c, bid: last.c, ask: last.c, open: 0, prevClose: 0,
                    at: Date(timeIntervalSince1970: TimeInterval(last.t + max(sec, 60))))
            }
            let now = Int64(Date().timeIntervalSince1970)
            let stale = sec <= 3600 && now - last.t > max(3 * sec, 240)
            if stale {
                self.activeSourceText = "\(mode.label)已过期（手动）"
                self.statusText = "手动\(mode.label)K线已过期（尾根停在旧时间），不自动切源"
            } else {
                self.activeSourceText = "\(mode.label)（手动）"
                self.statusText = mode == .fastbull
                    ? "手动法布已连接（K线有延迟，不自动切源）"
                    : "手动东财已连接（无买卖价，不自动切源）"
            }
            self.lock.unlock()
        }
    }
    func setAutoReconnect(_ on: Bool) {
        lock.lock(); autoReconnectFlag = on; lock.unlock()
    }
    func pause() {
        lock.lock()
        pausedFlag = true
        let task = ws; ws = nil; xorKey = nil; gatewayReady = false; connecting = false
        lock.unlock()
        task?.cancel()
        statusText = "金十已暂停"
    }
    func resume() {
        lock.lock(); pausedFlag = false; lock.unlock()
        ensureStarted()
    }
    func reconnect() {
        lock.lock()
        pausedFlag = false
        let task = ws; ws = nil; xorKey = nil; gatewayReady = false; connecting = false
        lock.unlock()
        task?.cancel()
        statusText = "金十重连中…"
        ensureStarted()
    }

    static func code(_ symbol: String) -> String { symbol == "XAGUSD" ? "XAGUSD.GOODS" : "XAUUSD.GOODS" }
    static func timeType(fetchSeconds: Int64) -> Int {
        switch fetchSeconds {
        case 60: return 1
        case 300: return 2
        case 1800: return 3
        case 3600: return 4
        case 86400: return 5
        case 604800: return 6
        default: return 7 // 月线基础（季/年由月线聚合）
        }
    }

    // MARK: 对外接口（模型每秒轮询缓存，连接/订阅/历史在后台自理）

    func ensureStarted() {
        lock.lock()
        let need = !pausedFlag && !gatewayReady && !connecting
        if need { connecting = true }
        lock.unlock()
        if need { Task { await self.connectLoop() } }
    }

    func quote(symbol: String) async -> JinQuote? {
        if sourceModeValue().isManualAlt {
            fetchManual(symbol: symbol, fetchSeconds: 60, want: 600)
            let code = Self.code(symbol)
            for _ in 0..<20 {
                lock.lock(); let q = manualQuotes[code]; lock.unlock()
                if let q { return q }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            lock.lock(); defer { lock.unlock() }
            return manualQuotes[code]
        }
        ensureStarted()
        maybeFallback(symbol: symbol, fetchSeconds: 60, want: 600)
        let code = Self.code(symbol)
        for _ in 0..<20 {
            lock.lock(); let q = quotes[code]; lock.unlock()
            if let q, Date().timeIntervalSince(q.at) < 15 { return q }
            if q != nil { return q } // 有旧价也先给，状态栏秒数会如实变大
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        lock.lock(); defer { lock.unlock() }
        return quotes[code]
    }

    // waitForHistory=false：报价tick只读缓存立刻返回，不等翻页；
    // =true：等到根数够 lmt / 金十目录翻完（真没有更早）/ 多次失败才返回，
    // 不能像旧版那样缓存里有第一页1314根就立刻返回，假装历史加载完了。
    func candles(symbol: String, fetchSeconds: Int64, lmt: Int, subscribe: Bool,
                 waitForHistory: Bool = false, waitForDisk: Bool = false) async -> [Candle]? {
        ensureStarted()
        let code = Self.code(symbol)
        let type = Self.timeType(fetchSeconds: fetchSeconds)
        let key = "\(code)|\(type)"
        if sourceModeValue().isManualAlt {
            let want = max(1, lmt)
            fetchManual(symbol: symbol, fetchSeconds: fetchSeconds, want: want)
            for _ in 0..<25 {
                lock.lock(); let dict = manualBars[key]; lock.unlock()
                if let dict, !dict.isEmpty { break }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            lock.lock()
            let sorted = (manualBars[key] ?? [:]).values.sorted { $0.t < $1.t }
            lock.unlock()
            guard !sorted.isEmpty else { return nil }
            return Array(sorted.suffix(want))
        }
        if subscribe { setSubscription(code: code, type: type) }
        // 构建57：只有首屏/历史等磁盘缓存；每秒tick不等盘（先拿内存/
        // 网络最近根轻量出图），旧版每秒tick都 await 磁盘加载轮询，
        // 磁盘慢/坏时报价整秒被拖住。磁盘只读一次、并发合并等待。
        await ensureDiskLoaded(key: key, wait: waitForDisk || waitForHistory)
        let want = max(1, lmt) // 构建54无限历史：不再26000封顶，左拉要多少翻多少（锚点增量翻页不重下旧页）
        lock.lock()
        historyWanted[key] = max(historyWanted[key] ?? 0, want)
        lock.unlock()
        kickHistory(key: key, code: code, type: type)
        maybeFallback(symbol: symbol, fetchSeconds: fetchSeconds, want: want)
        if waitForHistory {
            var retries = 0
            let deadline = Date().addingTimeInterval(180)
            while Date() < deadline {
                lock.lock()
                let have = bars[key]?.count ?? 0
                let done = historyExhausted.contains(key)
                let fetching = historyFetching.contains(key)
                lock.unlock()
                if have >= want || done { break }
                if !fetching {
                    if retries >= 3 { break }
                    retries += 1
                    kickHistory(key: key, code: code, type: type)
                }
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        } else {
            for _ in 0..<25 {
                lock.lock(); let dict = bars[key]; lock.unlock()
                if let dict, !dict.isEmpty { break }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
        // 构建48：旧版每秒tick把最多13万条字典全量排序再取尾90根，
        // 主线程每秒白排一次。改排序缓存：只有merge进新根才重排，
        // 平时直接取尾部；重排也只在历史合并后发生几次。
        lock.lock()
        if barsDirty.contains(key) || barsSorted[key] == nil {
            barsSorted[key] = (bars[key] ?? [:]).values.sorted { $0.t < $1.t }
            barsDirty.remove(key)
        }
        let sorted = barsSorted[key] ?? []
        lock.unlock()
        guard !sorted.isEmpty else { return nil }
        return Array(sorted.suffix(max(1, want)))
    }

    // 金十不健康（断线/报价过期>20秒/尾根过期）或有内部漏段时，
    // 后台拉法布→东财补K对齐合并；金十恢复后报价帧自动切回主源。
    func maybeFallback(symbol: String, fetchSeconds sec: Int64, want: Int) {
        // 手动选源不自动切：手动金十只看金十，手动法布/东财走独立缓存
        guard sourceModeValue() == .auto else {
            if sourceModeValue() == .jin10 {
                lock.lock()
                if !gatewayReady {
                    activeSourceText = "金十未连接（手动）"
                    statusText = "手动金十未连接/已过期，不自动切源；改选自动可三源轮切"
                }
                lock.unlock()
            }
            return
        }
        let code = Self.code(symbol)
        let type = Self.timeType(fetchSeconds: sec)
        let key = "\(code)|\(type)"
        lock.lock()
        let paused = pausedFlag
        let jinFresh = gatewayReady && (lastJinQuoteAt[code].map { Date().timeIntervalSince($0) < 20 } ?? false)
        // 构建20防跳价：金十最近价（30分钟内真报价）作基准，
        // 备源价偏差过大不切不用（黄金>2、白银>0.05），防东财3584跳金十3577
        let jinRef: Double? = (lastJinQuoteAt[code].map { Date().timeIntervalSince($0) < 1800 } ?? false)
            ? quotes[code]?.latest : nil
        let lastT = barsSorted[key]?.last?.t ?? 0
        let now = Int64(Date().timeIntervalSince1970)
        let tailStale = sec <= 3600 && (lastT == 0 || now - lastT > max(3 * sec, 240))
        let hasGap = !(pendingGaps[key]?.isEmpty ?? true)
        let throttled = altAttemptAt[key].map { Date().timeIntervalSince($0) < 20 } ?? false
        let busy = altBusy.contains(key)
        let need = !paused && (!jinFresh || tailStale || hasGap)
        if need && !throttled && !busy {
            altAttemptAt[key] = Date(); altBusy.insert(key)
        }
        lock.unlock()
        guard need, !throttled, !busy else { return }
        Task {
            let r = await AltSources.fetch(symbol: symbol, fetchSeconds: sec, size: max(want, 600))
            self.lock.lock(); self.altBusy.remove(key); self.lock.unlock()
            guard let r else {
                self.lock.lock()
                if !self.gatewayReady { self.statusText = "金十/法布/东财均未连接，自动重试…" }
                self.lock.unlock(); return
            }
            // 偏差校验：备源最新价与金十最近价差太多整包不用，不合并K线不切源
            if let ref = jinRef, ref > 0 {
                let altPrice = r.quote?.latest ?? r.candles.last?.c ?? 0
                let limit = symbol == "XAGUSD" ? 0.05 : 2.0
                if altPrice > 0 && abs(altPrice - ref) > limit {
                    self.lock.lock()
                    self.statusText = "\(r.source)价偏差过大已拦截，继续等金十主源"
                    self.lock.unlock(); return
                }
            }
            self.mergeAlt(code: code, type: type, list: r.candles, jinStale: !jinFresh || tailStale)
            self.lock.lock()
            if let q = r.quote, !(self.lastJinQuoteAt[code].map { Date().timeIntervalSince($0) < 20 } ?? false) {
                self.quotes[code] = q
            }
            if !jinFresh || tailStale {
                self.activeSourceText = "\(r.source)备用"
                self.statusText = r.source == "法布" ? "金十断线·法布备用（K线有延迟）" : "金十/法布断线·东财备用"
            }
            self.gapScanCount[key] = nil // 补完重扫漏段
            self.lock.unlock()
        }
    }

    // 备用K只补缺失根；金十过期时尾根允许备用续接，不覆盖金十历史
    private func mergeAlt(code: String, type: Int, list: [Candle], jinStale: Bool) {
        let key = "\(code)|\(type)"
        lock.lock()
        let existing = bars[key] ?? [:]
        let maxT = existing.keys.max() ?? 0
        let add = list.filter { existing[$0.t] == nil || (jinStale && $0.t >= maxT) }
        lock.unlock()
        if !add.isEmpty { mergeBars(code: code, type: type, list: add) }
    }

    func isHistoryExhausted(symbol: String, fetchSeconds: Int64) -> Bool {
        if sourceModeValue().isManualAlt { return true }
        let key = "\(Self.code(symbol))|\(Self.timeType(fetchSeconds: fetchSeconds))"
        lock.lock(); defer { lock.unlock() }
        return historyExhausted.contains(key)
    }

    // 构建55内存有界回收（模型在用户回到最新附近且超14万根时调用）：
    // 只回收最远一段缓存到 keep 根，锚点退回保留段首根时间、已见
    // 文件与已到最早标记清掉、wanted 降回 keep 防后台立刻自动回填；
    // 用户再左拉时 loadEarlier 重新分页把回收段拉回显示，不是封顶。
    func trimHistory(symbol: String, fetchSeconds: Int64, keep: Int) {
        let key = "\(Self.code(symbol))|\(Self.timeType(fetchSeconds: fetchSeconds))"
        // 构建57：锁内只改状态、锁外落盘调度；旧版 defer+手动解锁/
        // 再上锁的计数靠默契，改一处就死锁/重复解锁崩
        lock.lock()
        guard var sorted = barsSorted[key], sorted.count > keep, keep > 0 else {
            lock.unlock(); return
        }
        sorted = Array(sorted.suffix(keep))
        barsSorted[key] = sorted
        bars[key] = Dictionary(uniqueKeysWithValues: sorted.map { ($0.t, $0) })
        if let first = sorted.first { historyAnchor[key] = first.t }
        historySeenFiles[key] = []
        historyExhausted.remove(key)
        historyWanted[key] = keep
        barsDirty.remove(key)
        lock.unlock()
        scheduleDiskSave(key: key) // 回收后落盘，重开读保留段不从0
    }

    // MARK: 连接与登录

    private var hardwareId: String {
        if let s = UserDefaults.standard.string(forKey: "jin10HardwareId") { return s }
        let s = UUID().uuidString
        UserDefaults.standard.set(s, forKey: "jin10HardwareId")
        return s
    }

    private func encryptLogin(_ plain: [UInt8]) -> Data {
        let keyVal = Int64(Int.random(in: 0...999999)) + Int64(Date().timeIntervalSince1970)
        var out = xorBytes(plain, key: String(keyVal))
        var w = BinWriter(); w.i32(Int32(keyVal))
        out += w.bytes
        return Data(out)
    }

    private func decryptLogin(_ data: Data) -> [UInt8]? {
        let bytes = [UInt8](data)
        guard bytes.count > 4 else { return nil }
        var r = BinReader(bytes: Array(bytes.suffix(4)))
        let key = r.i32()
        return xorBytes(Array(bytes.dropLast(4)), key: String(key))
    }

    private func postLogin(path: String, plain: [UInt8]) async -> [UInt8]? {
        guard let url = URL(string: "https://login.jiaoyixia.com/\(path)") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 8)
        req.httpMethod = "POST"
        req.httpBody = encryptLogin(plain)
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.setValue("https://www.tradinghero.com/", forHTTPHeaderField: "Origin")
        req.setValue("https://www.tradinghero.com/", forHTTPHeaderField: "Referer")
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
        return decryptLogin(data)
    }

    private struct GuestSession {
        let gatewayKey: String
        let guestId: UInt32
        let userId: UInt32
    }

    private func guestLogin() async -> GuestSession? {
        let hw = hardwareId
        var account = UserDefaults.standard.string(forKey: "jin10GuestAccount") ?? ""
        var password = UserDefaults.standard.string(forKey: "jin10GuestPassword") ?? ""
        for attempt in 0..<2 {
            if account.isEmpty || password.isEmpty {
                var w = BinWriter()
                w.i8(0); w.str("web"); w.str(hw); w.str("1.10.4"); w.i32(3264)
                guard let resp = await postLogin(path: "fast-register", plain: w.bytes) else { return nil }
                var r = BinReader(bytes: resp)
                guard r.i16() == 1 else { return nil }
                account = r.str(); password = r.str()
                guard !account.isEmpty, !password.isEmpty else { return nil }
                UserDefaults.standard.set(account, forKey: "jin10GuestAccount")
                UserDefaults.standard.set(password, forKey: "jin10GuestPassword")
            }
            let md5 = Insecure.MD5.hash(data: Data(password.utf8))
                .map { String(format: "%02x", $0) }.joined()
            var w = BinWriter()
            w.i8(7); w.str(account); w.str(md5); w.str("web"); w.str(hw); w.str("1.10.4")
            w.u8(1); w.u8(1); w.u32(0); w.str("CN"); w.u8(0)
            if let resp = await postLogin(path: "login", plain: w.bytes) {
                var r = BinReader(bytes: resp)
                if r.i16() == 1 {
                    let guestId = r.u32(); let userId = r.u32()
                    let gatewayKey = r.str()
                    if !gatewayKey.isEmpty {
                        return GuestSession(gatewayKey: gatewayKey, guestId: guestId, userId: userId)
                    }
                }
            }
            // 旧游客账号失效：清掉重新注册一次
            if attempt == 0 {
                account = ""; password = ""
                UserDefaults.standard.removeObject(forKey: "jin10GuestAccount")
                UserDefaults.standard.removeObject(forKey: "jin10GuestPassword")
            }
        }
        return nil
    }

    private func connectLoop() async {
        while true {
            lock.lock(); let ready = gatewayReady; let paused = pausedFlag
            let auto = autoReconnectFlag; lock.unlock()
            if ready || paused { lock.lock(); connecting = false; lock.unlock(); return }
            if !auto {
                // 自动重连关：只试一轮，失败停下等手动重新连接
                statusText = "金十连接中…"
                if let session = await guestLogin(), await openGateway(session: session) {
                    lock.lock(); connecting = false; lock.unlock()
                    return
                }
                statusText = "金十未连接（自动重连关）"
                lock.lock(); connecting = false; lock.unlock()
                return
            }
            statusText = "金十游客登录中…"
            if let session = await guestLogin(), await openGateway(session: session) {
                lock.lock(); connecting = false; lock.unlock()
                return
            }
            statusText = "金十连接失败，自动重试…"
            try? await Task.sleep(nanoseconds: 3_000_000_000)
        }
    }

    private func sendRaw(_ bytes: [UInt8]) {
        lock.lock(); let task = ws; let key = xorKey; lock.unlock()
        guard let task else { return }
        let payload = key.map { xorBytes(bytes, key: $0) } ?? bytes
        task.send(.data(Data(payload)), completionHandler: { _ in })
    }

    private func openGateway(session: GuestSession) async -> Bool {
        guard let url = URL(string: "wss://tm-qtg.jiaoyixia.com/") else { return false }
        var req = URLRequest(url: url)
        req.setValue("https://www.tradinghero.com/", forHTTPHeaderField: "Origin")
        let task = URLSession.shared.webSocketTask(with: req)
        lock.lock(); ws = task; xorKey = nil; gatewayReady = false; lock.unlock()
        task.resume()
        // 明文握手
        var hello = BinWriter(); hello.u16(912); hello.u32(3063)
        task.send(.data(Data(hello.bytes)), completionHandler: { _ in })
        // 收密钥帧
        guard let first = try? await task.receive() else { task.cancel(); return false }
        let firstBytes: [UInt8]
        switch first {
        case .data(let d): firstBytes = [UInt8](d)
        case .string(let s): firstBytes = Array(s.utf8)
        @unknown default: firstBytes = []
        }
        guard firstBytes.count >= 4 else { task.cancel(); return false }
        var kr = BinReader(bytes: firstBytes)
        let key = String(kr.u32())
        lock.lock(); xorKey = key; lock.unlock()
        // 网关登录
        var w = BinWriter()
        w.u16(21100); w.str(session.gatewayKey); w.i8(7); w.str(""); w.str(hardwareId)
        w.u32(3264); w.u32(UInt32.random(in: 1...100000)); w.i64(122)
        w.u32(session.userId); w.u32(session.guestId); w.u8(2); w.u8(0)
        sendRaw(w.bytes)
        // 等登录回包（其间可能混入心跳等帧，逐帧处理）
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            guard let msg = try? await task.receive() else { break }
            if handleFrame(msg) == .gatewayLoggedIn {
                lock.lock(); gatewayReady = true; lock.unlock()
                statusText = "金十已连接"
                subscribeQuotes()
                lock.lock(); let sub = currentSub; lock.unlock()
                if let sub { subscribeKline(code: sub.code, type: sub.type, change: false) }
                Task { await self.receiveLoop(task: task) }
                Task { await self.heartbeatLoop(task: task) }
                return true
            }
        }
        task.cancel()
        lock.lock(); if ws === task { ws = nil; xorKey = nil }; lock.unlock()
        return false
    }

    private func heartbeatLoop(task: URLSessionWebSocketTask) async {
        while true {
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            lock.lock(); let alive = ws === task && gatewayReady; lock.unlock()
            guard alive else { return }
            var w = BinWriter(); w.u16(1210)
            sendRaw(w.bytes)
        }
    }

    private func receiveLoop(task: URLSessionWebSocketTask) async {
        while true {
            guard let msg = try? await task.receive() else { break }
            _ = handleFrame(msg)
        }
        lock.lock()
        if ws === task { ws = nil; xorKey = nil; gatewayReady = false }
        let needReconnect = !connecting && !pausedFlag && autoReconnectFlag
        if needReconnect { connecting = true }
        let wasPaused = pausedFlag
        lock.unlock()
        statusText = wasPaused ? "金十已暂停" : "金十断线，自动重连…"
        if needReconnect {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await connectLoop()
        }
    }

    // MARK: 订阅

    private func subscribeQuotes() {
        var w = BinWriter()
        w.u16(10003); w.u32(1000); w.u16(2)
        w.str("XAUUSD.GOODS"); w.str("XAGUSD.GOODS")
        sendRaw(w.bytes)
    }

    private func setSubscription(code: String, type: Int) {
        lock.lock()
        let old = currentSub
        let changed = old?.code != code || old?.type != type
        if changed { currentSub = (code, type) }
        let ready = gatewayReady
        lock.unlock()
        guard changed, ready else { return }
        if let old {
            var w = BinWriter()
            w.u16(10013); w.i32(1000); w.str(old.code); w.u16(UInt16(old.type))
            w.str(code); w.u16(UInt16(type))
            sendRaw(w.bytes)
        } else {
            subscribeKline(code: code, type: type, change: false)
        }
    }

    private func subscribeKline(code: String, type: Int, change: Bool) {
        var w = BinWriter()
        w.u16(10002); w.u32(1000); w.u16(1); w.str(code); w.u16(UInt16(type)); w.u8(0)
        sendRaw(w.bytes)
    }

    // MARK: 帧处理

    private enum FrameResult { case gatewayLoggedIn, other }

    private func handleFrame(_ msg: URLSessionWebSocketTask.Message) -> FrameResult {
        let raw: [UInt8]
        switch msg {
        case .data(let d): raw = [UInt8](d)
        case .string(let s): raw = Array(s.utf8)
        @unknown default: return .other
        }
        lock.lock(); let key = xorKey; lock.unlock()
        let bytes = key.map { xorBytes(raw, key: $0) } ?? raw
        var r = BinReader(bytes: bytes)
        guard r.remaining >= 2 else { return .other }
        let opcode = r.u16()
        switch opcode {
        case 21100:
            return r.u16() == 1 ? .gatewayLoggedIn : .other
        case 10005: // 高级报价
            let code = r.str()
            let cur = r.price(); let bid = r.price(); let ask = r.price()
            _ = r.i64() // volume
            _ = r.price() // high
            let open = r.price()
            _ = r.price() // low
            let prevClose = r.price()
            guard cur > 0, !code.isEmpty else { return .other }
            let q = JinQuote(latest: cur, bid: bid, ask: ask, // 缺一侧保持0，显示--不双边同价
                             open: open, prevClose: prevClose, at: Date())
            lock.lock(); quotes[code] = q; lastJinQuoteAt[code] = Date()
            if sourceMode == .auto && activeSourceText != "金十主源" { activeSourceText = "金十主源"; statusText = "金十已连接" }
            if sourceMode == .jin10 { activeSourceText = "金十（手动）"; statusText = "手动金十已连接，不自动切源" }
            lock.unlock()
        case 10007: // 首批K线
            let code = r.str(); let type = Int(r.i8()); let count = Int(r.u32())
            var list: [Candle] = []
            for _ in 0..<count where r.remaining >= 48 { list.append(r.candle()) }
            mergeBars(code: code, type: type, list: list)
        case 10004: // 实时K线
            let code = r.str(); let type = Int(r.i32())
            guard r.remaining >= 48 else { return .other }
            mergeBars(code: code, type: type, list: [r.candle()])
        case 10006: // 历史目录回包
            _ = r.str(); let idx = Int(r.u16()); _ = r.i8(); _ = r.u8(); _ = r.u64()
            let count = Int(r.i8())
            var files: [String] = []
            for _ in 0..<max(0, count) { files.append(r.str()) }
            lock.lock(); let waiter = dirWaiters.removeValue(forKey: idx); lock.unlock()
            waiter?.resume(returning: files)
        default:
            break // 心跳/ack/无关推送忽略
        }
        return .other
    }

    private func mergeBars(code: String, type: Int, list: [Candle]) {
        guard !code.isEmpty, type >= 1, type <= 7 else { return }
        let key = "\(code)|\(type)"
        let clean = list.filter { $0.c > 0 }
        guard !clean.isEmpty else { return }
        lock.lock()
        var dict = bars[key] ?? [:]
        for c in clean { dict[c.t] = c }
        bars[key] = dict
        // 构建54无限历史：不再26000封顶删最旧（删了左拉就断档）。
        // 排序缓存增量维护，不再标脏等下次读取全表排序（历史越拉
        // 越多时每秒tick全表排序是卡死源）：实时单根走尾部快路径
        // O(1)追加/替换；历史页与已有序表双指针线性合并 O(n+m)，
        // 且在本后台任务里跑，不占主线程。
        var sorted = barsSorted[key] ?? []
        if clean.count == 1, let c = clean.first, let last = sorted.last, c.t >= last.t {
            if c.t == last.t { sorted[sorted.count - 1] = c } else { sorted.append(c) }
            barsSorted[key] = sorted
        } else if sorted.isEmpty {
            barsSorted[key] = Array(dict.values).sorted { $0.t < $1.t }
        } else {
            var incomingByT: [Int64: Candle] = [:]
            for c in clean { incomingByT[c.t] = c }
            let incoming = incomingByT.values.sorted { $0.t < $1.t }
            var out: [Candle] = []
            out.reserveCapacity(sorted.count + incoming.count)
            var i = 0, j = 0
            while i < sorted.count, j < incoming.count {
                if sorted[i].t < incoming[j].t { out.append(sorted[i]); i += 1 }
                else if incoming[j].t < sorted[i].t { out.append(incoming[j]); j += 1 }
                else { out.append(incoming[j]); i += 1; j += 1 } // 同时间新数据优先
            }
            while i < sorted.count { out.append(sorted[i]); i += 1 }
            while j < incoming.count { out.append(incoming[j]); j += 1 }
            barsSorted[key] = out
        }
        barsDirty.remove(key)
        lock.unlock()
        scheduleDiskSave(key: key) // 构建56增量落盘（节流合并，见下）
    }

    // MARK: 构建56 K线磁盘缓存

    private func cacheFileURL(key: String) -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                                  in: .userDomainMask).first else { return nil }
        let dir = base.appendingPathComponent("FabuCandleCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = key.replacingOccurrences(of: "|", with: "_")
            .replacingOccurrences(of: ".", with: "_")
        return dir.appendingPathComponent("\(safe).bin")
    }

    // 二进制格式：魔数FBC1 + u32根数 + 每根48字节(t/o/h/l/c/v各i64，
    // 价格存Double位模式无损)。24万根约11MB，解析在后台不占主线程。
    private static func encodeCandles(_ list: [Candle]) -> Data {
        var data = Data()
        data.reserveCapacity(8 + list.count * 48)
        data.append(contentsOf: [0x46, 0x42, 0x43, 0x31]) // FBC1
        var n = UInt32(list.count).littleEndian
        withUnsafeBytes(of: &n) { data.append(contentsOf: $0) }
        for c in list {
            for v in [c.t, Int64(bitPattern: c.o.bitPattern), Int64(bitPattern: c.h.bitPattern),
                      Int64(bitPattern: c.l.bitPattern), Int64(bitPattern: c.c.bitPattern),
                      Int64(bitPattern: c.v.bitPattern)] {
                var x = v.littleEndian
                withUnsafeBytes(of: &x) { data.append(contentsOf: $0) }
            }
        }
        return data
    }

    // 构建57缓存有界解码：最多解最近10万根（与内存回收同量级），
    // 更早段左拉时按锚点重置重新分页，不整文件复制成字节数组再
    // 全量解码——旧版上限200万根、Data+字节副本+蜡烛+字典多份
    // 内存叠加，缓存大时启动即被系统杀（闪退）。truncated=true
    // 表示只读了尾段，调用方须重置锚点/已见防历史中间缺段。
    static let diskCacheMaxBars = 100_000
    private static func decodeCandles(_ data: Data) -> (candles: [Candle], truncated: Bool)? {
        guard data.count >= 8 else { return nil }
        return data.withUnsafeBytes { raw -> (candles: [Candle], truncated: Bool)? in
            let bytes = raw.bindMemory(to: UInt8.self)
            guard bytes[0] == 0x46, bytes[1] == 0x42,
                  bytes[2] == 0x43, bytes[3] == 0x31 else { return nil }
            func i64(at off: Int) -> Int64 {
                var v: UInt64 = 0
                for i in 0..<8 { v |= UInt64(bytes[off + i]) << (8 * i) }
                return Int64(bitPattern: v)
            }
            let n = Int(UInt32(bytes[4]) | (UInt32(bytes[5]) << 8)
                        | (UInt32(bytes[6]) << 16) | (UInt32(bytes[7]) << 24))
            guard n > 0, n <= 2_000_000, data.count >= 8 + n * 48 else { return nil }
            let start = max(0, n - diskCacheMaxBars)
            var out: [Candle] = []
            out.reserveCapacity(n - start)
            var prevT: Int64 = 0
            for i in start..<n {
                let off = 8 + i * 48
                let t = i64(at: off)
                let o = Double(bitPattern: UInt64(bitPattern: i64(at: off + 8)))
                let h = Double(bitPattern: UInt64(bitPattern: i64(at: off + 16)))
                let l = Double(bitPattern: UInt64(bitPattern: i64(at: off + 24)))
                let c = Double(bitPattern: UInt64(bitPattern: i64(at: off + 32)))
                let v = Double(bitPattern: UInt64(bitPattern: i64(at: off + 40)))
                // 坏根剔除：时间不递增/价格非有限非正的整根丢，不污染图
                guard t > prevT, t < 4_102_444_800, o.isFinite, h.isFinite,
                      l.isFinite, c.isFinite, o > 0, h > 0, l > 0, c > 0,
                      h >= l else { continue }
                prevT = t
                out.append(Candle(t: t, o: o, h: h, l: l, c: c, v: v.isFinite ? v : 0))
            }
            return out.isEmpty ? nil : (out, start > 0)
        }
    }

    // 首次用某品种|周期时读缓存（后台解析，合并时内存新根优先）；
    // 并发调用合并等待，不重复读文件。构建57：wait=false 的调用
    // （每秒tick）不轮询等盘、立刻返回走内存/网络；等待者最多等
    // 15秒超时降级（加载任务继续跑、完成后再合并），绝不无限
    // 轮询把启动拖死。合并改有序双指针线性合并，不再锁内建大
    // 字典+全表排序堵住报价/实时根。
    private func ensureDiskLoaded(key: String, wait: Bool) async {
        let deadline = Date().addingTimeInterval(15)
        while true {
            lock.lock()
            if diskLoaded.contains(key) { lock.unlock(); return }
            if diskLoading.contains(key) {
                lock.unlock()
                if !wait || Date() >= deadline { return }
                try? await Task.sleep(nanoseconds: 30_000_000)
                continue
            }
            diskLoading.insert(key)
            lock.unlock()
            if !wait {
                // tick 不当加载者等盘：后台加载合并，tick 先走内存/网络
                Task { await self.loadDiskCache(key: key) }
                return
            }
            break
        }
        await loadDiskCache(key: key)
    }

    // 真正读盘合并（调用方已把 key 放入 diskLoading，防重复读）
    private func loadDiskCache(key: String) async {
        let url = cacheFileURL(key: key)
        // 文件过大（>约64MB）视为坏缓存不整读进内存，自愈删掉重拉
        let loaded: (candles: [Candle], truncated: Bool)? =
            await Task.detached(priority: .userInitiated) {
                guard let url,
                      let size = (try? FileManager.default.attributesOfItem(
                        atPath: url.path))?[.size] as? NSNumber,
                      size.intValue <= 64 * 1024 * 1024,
                      let data = try? Data(contentsOf: url) else { return nil }
                return Jin10Client.decodeCandles(data)
            }.value
        let defaults = UserDefaults.standard
        lock.lock()
        if let loaded, !loaded.candles.isEmpty {
            // 有序合并：缓存段与内存实时根都按时间升序，同时间内存优先
            let existing = barsSorted[key] ?? []
            var merged: [Candle] = []
            merged.reserveCapacity(loaded.candles.count + existing.count)
            var i = 0, j = 0
            while i < loaded.candles.count, j < existing.count {
                if loaded.candles[i].t < existing[j].t {
                    merged.append(loaded.candles[i]); i += 1
                } else if existing[j].t < loaded.candles[i].t {
                    merged.append(existing[j]); j += 1
                } else {
                    merged.append(existing[j]); i += 1; j += 1
                }
            }
            while i < loaded.candles.count { merged.append(loaded.candles[i]); i += 1 }
            while j < existing.count { merged.append(existing[j]); j += 1 }
            barsSorted[key] = merged
            bars[key] = Dictionary(uniqueKeysWithValues: merged.map { ($0.t, $0) })
            barsDirty.remove(key)
            diskLastT[key] = loaded.candles.last?.t
            if loaded.truncated {
                // 只读了尾段：锚点退回保留段首根、已见/到最早清掉，
                // 左拉重新分页把更早段拉回，不留中间缺段（同回收口径）
                if let first = loaded.candles.first { historyAnchor[key] = first.t }
                historySeenFiles[key] = []
                historyExhausted.remove(key)
            } else {
                // 锚点按 NSNumber 读（Int64 存入后类型桥接不保证 as? Int64）
                if let anchor = (defaults.object(forKey: "jinCacheAnchor|\(key)")
                                    as? NSNumber)?.int64Value,
                   anchor > 0, anchor < 4_102_444_800 {
                    historyAnchor[key] = anchor
                }
                if let seen = defaults.array(forKey: "jinCacheSeen|\(key)") as? [String] {
                    historySeenFiles[key] = Set(seen.suffix(4000))
                }
                if defaults.bool(forKey: "jinCacheExhausted|\(key)") {
                    historyExhausted.insert(key)
                }
            }
        } else if url != nil {
            // 无缓存/坏缓存：清掉对不上的进度标记，从网络正常翻页重建
            defaults.removeObject(forKey: "jinCacheAnchor|\(key)")
            defaults.removeObject(forKey: "jinCacheSeen|\(key)")
            defaults.removeObject(forKey: "jinCacheExhausted|\(key)")
            if let url { try? FileManager.default.removeItem(at: url) }
        }
        diskLoading.remove(key)
        diskLoaded.insert(key)
        lock.unlock()
    }

    // 节流落盘：实时根每秒合并只排一个延时写；距上次落盘超30秒
    // 缩短到1秒，退出/切后台 flush 立刻写。快照在锁内取、编码写
    // 文件在后台队列，不占主线程不卡手势。
    private func scheduleDiskSave(key: String, immediate: Bool = false) {
        lock.lock()
        guard diskLoaded.contains(key) else { lock.unlock(); return }
        saveWork[key]?.cancel()
        let sinceLast = Date().timeIntervalSince(lastDiskSaveAt[key] ?? .distantPast)
        let delay: TimeInterval = immediate ? 0 : (sinceLast > 30 ? 1 : 4)
        let work = DispatchWorkItem { [weak self] in self?.writeDiskCache(key: key) }
        saveWork[key] = work
        lock.unlock()
        diskQueue.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func writeDiskCache(key: String) {
        lock.lock()
        let sorted = barsSorted[key] ?? []
        let anchor = historyAnchor[key]
        let seen = historySeenFiles[key].map { Array($0) }
        let exhausted = historyExhausted.contains(key)
        lastDiskSaveAt[key] = Date()
        lock.unlock()
        guard !sorted.isEmpty, let url = cacheFileURL(key: key) else { return }
        // 构建57落盘有界：只存最近10万根（与解码上限一致），超段
        // 时锚点/已见/到最早按保留段重置，左拉可重新分页拉回更早，
        // 缓存文件不再无限膨胀拖垮下次启动
        let kept = Array(sorted.suffix(Self.diskCacheMaxBars))
        let truncated = kept.count < sorted.count
        let data = Self.encodeCandles(kept)
        try? data.write(to: url, options: [.atomic])
        let defaults = UserDefaults.standard
        if truncated {
            if let first = kept.first {
                defaults.set(NSNumber(value: first.t), forKey: "jinCacheAnchor|\(key)")
            }
            defaults.set([String](), forKey: "jinCacheSeen|\(key)")
            defaults.set(false, forKey: "jinCacheExhausted|\(key)")
        } else {
            if let anchor {
                defaults.set(NSNumber(value: anchor), forKey: "jinCacheAnchor|\(key)")
            }
            if let seen { defaults.set(Array(seen.suffix(4000)), forKey: "jinCacheSeen|\(key)") }
            defaults.set(exhausted, forKey: "jinCacheExhausted|\(key)")
        }
    }

    // 切后台/暂停时立刻落盘，杀进程重开也不丢已读历史
    func flushDiskCache() {
        lock.lock(); let keys = Array(diskLoaded); lock.unlock()
        for key in keys { scheduleDiskSave(key: key, immediate: true) }
    }

    // MARK: 历史文件

    static func periodSeconds(type: Int) -> Int64 {
        switch type {
        case 1: return 60
        case 2: return 300
        case 3: return 1800
        case 4: return 3600
        case 5: return 86400
        case 6: return 604800
        default: return 2592000
        }
    }

    // 内部大缺口：相邻根间隔>3个周期，且不是停盘正常间隔。
    // 正常间隔判定（北京时间）：下一根在07:00开市点（每日/周一/
    // 节假日后重开）且上一根在其之前——这类不算漏；截图漏段
    // 下一根11:44不在开市点，照常报缺口回填07:00起整段。
    static func detectGaps(sorted: [Candle], type: Int) -> [(Int64, Int64)] {
        guard sorted.count > 1 else { return [] }
        let period = periodSeconds(type: type)
        var gaps: [(Int64, Int64)] = []
        for i in 1..<sorted.count {
            let prev = sorted[i - 1].t, next = sorted[i].t
            guard next - prev > period * 3 else { continue }
            if type <= 4 {
                // 北京时间下一根时分
                let bj = next + 8 * 3600
                let minuteOfDay = (bj % 86400) / 60
                if minuteOfDay >= 7 * 60 && minuteOfDay < 7 * 60 + period / 60 {
                    continue // 开市点重开，停盘间隔正常
                }
            }
            gaps.append((prev, next))
        }
        return gaps
    }

    private func kickHistory(key: String, code: String, type: Int) {
        lock.lock()
        let wanted = historyWanted[key] ?? 0
        let have = bars[key]?.count ?? 0
        let busy = historyFetching.contains(key)
        let exhausted = historyExhausted.contains(key)
        // 构建56：缓存够根数也要补退出期间的最新缺口（只下未见文件，
        // 已存区间跳过）；在途合并去重靠 historyFetching 一把锁
        let needRecent = diskLastT[key] != nil && have > 0 && !recentSynced.contains(key)
        // 缺口扫描只在根数变化时做（每秒tick不全表扫）
        if gapScanCount[key] != have {
            gapScanCount[key] = have
            pendingGaps[key] = Self.detectGaps(sorted: barsSorted[key] ?? [], type: type)
                .filter { !(gapAttempted[key]?.contains("\($0.0)-\($0.1)") ?? false) }
        }
        let hasGap = !(pendingGaps[key]?.isEmpty ?? true)
        let shouldFetch = !busy && (hasGap || needRecent || (historyPagingEnabled && !exhausted && have < wanted))
        if shouldFetch { historyFetching.insert(key) }
        lock.unlock()
        guard shouldFetch else { return }
        Task { await self.fetchHistory(key: key, code: code, type: type) }
    }

    // 返回 nil=超时/网关没就绪（可重试）；返回 []=金十目录真空（没有更早历史）
    private func requestDirectory(code: String, type: Int, iTime: Int64) async -> [String]? {
        // 等网关就绪（最多约8秒）
        for _ in 0..<80 {
            lock.lock(); let ready = gatewayReady; lock.unlock()
            if ready { break }
            ensureStarted()
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        lock.lock(); dirSeq += 1; let idx = dirSeq; lock.unlock()
        let files: [String]? = await withCheckedContinuation { cont in
            lock.lock(); dirWaiters[idx] = cont; lock.unlock()
            var w = BinWriter()
            w.u16(10006); w.str(code); w.u8(UInt8(type)); w.i64(iTime)
            w.u16(UInt16(idx & 0xffff)); w.i8(-1)
            sendRaw(w.bytes)
            Task {
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                self.lock.lock()
                let waiter = self.dirWaiters.removeValue(forKey: idx)
                self.lock.unlock()
                waiter?.resume(returning: nil)
            }
        }
        return files
    }

    private func fetchHistory(key: String, code: String, type: Int) async {
        defer {
            lock.lock(); historyFetching.remove(key); lock.unlock()
            scheduleDiskSave(key: key) // 本轮翻页进度落盘，下次接着翻不重读
        }
        // 构建166第零阶段补内部缺口：逐缺口从缺口末端往回分页，
        // 覆盖缺口区间的文件强制下载（不管已见标记），翻到缺口
        // 起点或目录空为止；超时/下载失败不标记，下次kick重试。
        lock.lock(); let gaps = pendingGaps[key] ?? []; lock.unlock()
        for (gapStart, gapEnd) in gaps.prefix(5) {
            var iTime = gapEnd - 1
            var pages = 0
            var completed = false
            while pages < 60 {
                pages += 1
                guard let files = await requestDirectory(code: code, type: type, iTime: iTime) else { break }
                if files.isEmpty { completed = true; break }
                var oldestStart: Int64?
                var pageFailed = false
                for name in files {
                    let parts = name.split(separator: ".").map(String.init)
                    guard let hash = parts.first, !hash.isEmpty else { continue }
                    var fStart: Int64?, fEnd: Int64?
                    if parts.count >= 4 { fStart = Int64(parts[2]); fEnd = Int64(parts[3]) }
                    if let fStart { oldestStart = min(oldestStart ?? fStart, fStart) }
                    let overlaps = (fEnd ?? Int64.max) >= gapStart && (fStart ?? 0) <= gapEnd
                    if !overlaps { continue }
                    var list = await downloadHistoryFile(code: code, type: type, hash: hash)
                    if list == nil { list = await downloadHistoryFile(code: code, type: type, hash: hash) }
                    if let list {
                        mergeBars(code: code, type: type, list: list)
                        lock.lock(); historySeenFiles[key, default: []].insert(hash); lock.unlock()
                    } else { pageFailed = true }
                }
                if pageFailed { break }
                guard let oldest = oldestStart else { completed = true; break }
                if oldest <= gapStart { completed = true; break }
                guard oldest - 1 < iTime else { completed = true; break }
                iTime = oldest - 1
            }
            if completed {
                lock.lock()
                gapAttempted[key, default: []].insert("\(gapStart)-\(gapEnd)")
                gapScanCount[key] = nil // 补完强制重扫确认连续
                lock.unlock()
            }
        }
        // 构建56第一阶段补最新缺口：从现在往回翻目录，只下载没见过的
        // 文件（已存区间整页跳过），翻到缓存最后一根之前或整页已见
        // 就停；超时/失败不标已同步，下次 kick 重试同一缺口。
        lock.lock()
        let needRecent = diskLastT[key] != nil && !recentSynced.contains(key) && !(bars[key]?.isEmpty ?? true)
        let gapBoundary = diskLastT[key] ?? 0
        lock.unlock()
        if needRecent {
            var iTime = Int64(Date().timeIntervalSince1970)
            var pages = 0
            var synced = false
            while pages < 40 {
                pages += 1
                guard let files = await requestDirectory(code: code, type: type, iTime: iTime) else { break }
                if files.isEmpty { synced = true; break }
                var oldestStart: Int64?
                var anyNew = false
                var pageFailed = false
                for name in files {
                    let parts = name.split(separator: ".").map(String.init)
                    guard let hash = parts.first, !hash.isEmpty else { continue }
                    if parts.count >= 3, let start = Int64(parts[2]) {
                        oldestStart = min(oldestStart ?? start, start)
                    }
                    lock.lock(); let seen = historySeenFiles[key]?.contains(hash) ?? false; lock.unlock()
                    if seen { continue }
                    anyNew = true
                    var list = await downloadHistoryFile(code: code, type: type, hash: hash)
                    if list == nil { list = await downloadHistoryFile(code: code, type: type, hash: hash) }
                    if let list {
                        mergeBars(code: code, type: type, list: list)
                        lock.lock(); historySeenFiles[key, default: []].insert(hash); lock.unlock()
                    } else { pageFailed = true }
                }
                if pageFailed { break }
                guard let oldest = oldestStart else { synced = true; break }
                // 构建166：整页已见不等于更早已补齐（已见标记可能与
                // 缓存实际根对不上），继续往回翻到缓存边界才停
                _ = anyNew
                if oldest <= gapBoundary { synced = true; break }
                guard oldest - 1 < iTime else { synced = true; break }
                iTime = oldest - 1
            }
            if synced {
                lock.lock(); recentSynced.insert(key); lock.unlock()
            }
        }
        // 从上次翻到的锚点继续往更早翻，不从现在重翻、旧文件不重下；
        // 一直翻到根数够 wanted 或目录为空（真没有更早），不设14页假上限。
        lock.lock(); var iTime = historyAnchor[key] ?? Int64(Date().timeIntervalSince1970); lock.unlock()
        while true {
            lock.lock()
            let wanted = historyWanted[key] ?? 0
            let have = bars[key]?.count ?? 0
            let exhausted = historyExhausted.contains(key)
            let pagingOn = historyPagingEnabled
            lock.unlock()
            if !pagingOn { return } // 无限历史关：停往更早翻，锚点不动再开续翻
            if have >= wanted || exhausted { return }
            guard let files = await requestDirectory(code: code, type: type, iTime: iTime) else {
                return // 超时/断线：锚点不动，下次 kick 从同一页重试
            }
            if files.isEmpty {
                lock.lock(); historyExhausted.insert(key); lock.unlock()
                return
            }
            var oldestStart: Int64?
            var pageFailed = false
            for name in files {
                // 文件名: <hash>.<根数>.<起始ts>.<结束ts>.<fileId>
                let parts = name.split(separator: ".").map(String.init)
                guard let hash = parts.first, !hash.isEmpty else { continue }
                if parts.count >= 3, let start = Int64(parts[2]) {
                    oldestStart = min(oldestStart ?? start, start)
                }
                lock.lock(); let seen = historySeenFiles[key]?.contains(hash) ?? false; lock.unlock()
                if seen { continue }
                var list = await downloadHistoryFile(code: code, type: type, hash: hash)
                if list == nil { list = await downloadHistoryFile(code: code, type: type, hash: hash) }
                if let list {
                    mergeBars(code: code, type: type, list: list)
                    lock.lock(); historySeenFiles[key, default: []].insert(hash); lock.unlock()
                } else {
                    pageFailed = true // 这页有文件没下下来：不推进锚点，免得历史中间缺一段
                }
            }
            if pageFailed { return }
            guard let oldest = oldestStart, oldest - 1 < iTime else {
                lock.lock(); historyExhausted.insert(key); lock.unlock()
                return
            }
            iTime = oldest - 1
            lock.lock(); historyAnchor[key] = iTime; lock.unlock()
        }
    }

    private func downloadHistoryFile(code: String, type: Int, hash: String) async -> [Candle]? {
        guard let url = URL(string: "https://jiaoyixia-market.jin10.com/\(code)/\(type)/\(hash)") else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let plain = Self.gunzip(data) else { return nil }
        var r = BinReader(bytes: plain)
        var list: [Candle] = []
        while r.remaining >= 48 { list.append(r.candle()) }
        return list.isEmpty ? nil : list
    }

    // gzip 解压：剥头尾后用 Compression 的裸 deflate 解
    static func gunzip(_ data: Data) -> [UInt8]? {
        let bytes = [UInt8](data)
        guard bytes.count > 18, bytes[0] == 0x1f, bytes[1] == 0x8b, bytes[2] == 8 else {
            return bytes.count % 48 == 0 ? bytes : nil
        }
        let flg = bytes[3]
        var pos = 10
        if flg & 0x04 != 0 { // FEXTRA
            guard pos + 2 <= bytes.count else { return nil }
            let xlen = Int(bytes[pos]) | (Int(bytes[pos + 1]) << 8)
            pos += 2 + xlen
        }
        if flg & 0x08 != 0 { // FNAME
            while pos < bytes.count, bytes[pos] != 0 { pos += 1 }
            pos += 1
        }
        if flg & 0x10 != 0 { // FCOMMENT
            while pos < bytes.count, bytes[pos] != 0 { pos += 1 }
            pos += 1
        }
        if flg & 0x02 != 0 { pos += 2 } // FHCRC
        guard pos < bytes.count - 8 else { return nil }
        let deflate = Array(bytes[pos..<(bytes.count - 8)])
        var capacity = max(1 << 20, deflate.count * 24)
        while capacity <= 64 << 20 {
            var out = [UInt8](repeating: 0, count: capacity)
            let written = deflate.withUnsafeBufferPointer { src in
                out.withUnsafeMutableBufferPointer { dst in
                    compression_decode_buffer(dst.baseAddress!, capacity,
                                              src.baseAddress!, deflate.count,
                                              nil, COMPRESSION_ZLIB)
                }
            }
            if written > 0, written < capacity { return Array(out.prefix(written)) }
            if written == 0 { return nil }
            capacity *= 2
        }
        return nil
    }
}

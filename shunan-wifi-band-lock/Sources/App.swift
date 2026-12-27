import SwiftUI
import Network

// 淑楠随身WiFi锁频 1.3 / 构建3
// 1.3：后台接口工厂探测（全只读GET，不写入）：扒后台首页与JS找
// goform/cgi/api/工厂/调试接口路径，试隐藏页，扫常用端口找AT/ADB通道。
// 工厂模式本身是AT指令AT*PROD=1，没有AT通道进不去，先找后台接口。
// 路线：iPhone 连上随身WiFi 后，经局域网 TCP 8090 网络AT通道发指令。
// 1.2：8090不通时自动找设备（常见网关×8090/23只读AT探测）+网页后台探测，
// 并提醒连错网（家里路由器5GHz WiFi不是随身WiFi）。网页后台本身无锁频选项，
// 只能确认连对设备；锁频仍走AT通道，查不到频段绝不写入。
// 安全门：必须先只读查询 AT*BAND? 并解析出 8 个参数，才允许写入；
// 写入只改第4位(TDD掩码)与第5位(FDD掩码)，其余原样写回；
// 首次查询的原始参数自动保存，可一键恢复。8090 不通时只报错，不乱发。

struct BandInfo: Identifiable {
    let id: String
    let name: String
    let isTDD: Bool
    let bit: Int
}

let allBands: [BandInfo] = [
    BandInfo(id: "B1", name: "B1", isTDD: false, bit: 1),
    BandInfo(id: "B3", name: "B3", isTDD: false, bit: 4),
    BandInfo(id: "B5", name: "B5", isTDD: false, bit: 16),
    BandInfo(id: "B8", name: "B8", isTDD: false, bit: 128),
    BandInfo(id: "B38", name: "B38", isTDD: true, bit: 32),
    BandInfo(id: "B39", name: "B39", isTDD: true, bit: 64),
    BandInfo(id: "B40", name: "B40", isTDD: true, bit: 128),
    BandInfo(id: "B41", name: "B41", isTDD: true, bit: 256),
]

enum ATError: LocalizedError {
    case timeout(String)
    case failed(String)
    var errorDescription: String? {
        switch self {
        case .timeout(let m): return m
        case .failed(let m): return m
        }
    }
}

final class ATSession {
    private var conn: NWConnection?
    private let queue = DispatchQueue(label: "at.session")
    private var buffer = ""
    private var waiter: CheckedContinuation<String, Error>?
    private var timeoutWork: DispatchWorkItem?

    func connect(host: String, port: UInt16, timeout: TimeInterval = 5) async throws {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            throw ATError.failed("端口不对")
        }
        let c = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
        conn = c
        buffer = ""
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            var done = false
            let work = DispatchWorkItem {
                if !done { done = true; cont.resume(throwing: ATError.timeout("连接超时：通道没回应，先确认连的是随身WiFi的WiFi（不是家里路由器），再点自动找设备")) }
            }
            queue.asyncAfter(deadline: .now() + timeout, execute: work)
            c.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if !done { done = true; work.cancel(); cont.resume() }
                case .failed(let e):
                    if !done { done = true; work.cancel(); cont.resume(throwing: ATError.failed("连接失败：\(e.localizedDescription)")) }
                case .cancelled:
                    if !done { done = true; work.cancel(); cont.resume(throwing: ATError.failed("连接已取消")) }
                default:
                    break
                }
            }
            c.start(queue: queue)
        }
        receiveLoop()
    }

    private func receiveLoop() {
        conn?.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty, let s = String(data: data, encoding: .utf8) {
                self.buffer += s
                self.checkWaiter()
            }
            if isComplete || error != nil {
                if let w = self.waiter {
                    self.waiter = nil
                    self.timeoutWork?.cancel()
                    if self.buffer.isEmpty {
                        w.resume(throwing: ATError.failed("设备断开连接"))
                    } else {
                        let out = self.buffer; self.buffer = ""
                        w.resume(returning: out)
                    }
                }
                return
            }
            self.receiveLoop()
        }
    }

    private func checkWaiter() {
        guard let w = waiter else { return }
        let up = buffer.uppercased()
        if up.contains("\nOK") || up.hasPrefix("OK") || up.contains("ERROR") {
            waiter = nil
            timeoutWork?.cancel()
            let out = buffer; buffer = ""
            w.resume(returning: out)
        }
    }

    func send(_ command: String, timeout: TimeInterval = 6) async throws -> String {
        guard let conn else { throw ATError.failed("还没连接") }
        buffer = ""
        let line = command + "\r\n"
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            conn.send(content: line.data(using: .utf8), completion: .contentProcessed { err in
                if let err { cont.resume(throwing: ATError.failed("发送失败：\(err.localizedDescription)")) }
                else { cont.resume() }
            })
        }
        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
            waiter = cont
            let work = DispatchWorkItem { [weak self] in
                guard let self, let w = self.waiter else { return }
                self.waiter = nil
                if self.buffer.isEmpty {
                    w.resume(throwing: ATError.timeout("等回应超时：\(command) 没回话"))
                } else {
                    let out = self.buffer; self.buffer = ""
                    w.resume(returning: out)
                }
            }
            timeoutWork = work
            queue.asyncAfter(deadline: .now() + timeout, execute: work)
            checkWaiter()
        }
    }

    func close() {
        timeoutWork?.cancel()
        conn?.cancel()
        conn = nil
        waiter = nil
    }
}

@MainActor
final class Model: ObservableObject {
    @AppStorage("gatewayIP") var ip: String = "192.168.0.1"
    @AppStorage("atPort") var portText: String = "8090"
    @AppStorage("originalBand") var originalBand: String = ""
    @Published var busy = false
    @Published var status = "先连上随身WiFi，再点查询"
    @Published var currentParams: [Int] = []
    @Published var selected: Set<String> = ["B3"]
    @Published var log: [String] = []

    var port: UInt16 { UInt16(portText) ?? 8090 }
    var canWrite: Bool { currentParams.count == 8 && !busy }

    func addLog(_ s: String) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        log.insert("[\(f.string(from: Date()))] \(s)", at: 0)
        if log.count > 120 { log.removeLast(log.count - 120) }
    }

    static func parseBand(_ text: String) -> [Int]? {
        guard let r = text.range(of: "*BAND:") else { return nil }
        let rest = text[r.upperBound...]
        let line = rest.split(whereSeparator: { $0 == "\n" || $0 == "\r" }).first.map(String.init) ?? ""
        let nums = line.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        return nums.count == 8 ? nums : nil
    }

    static func decode(_ p: [Int]) -> [String] {
        guard p.count == 8 else { return [] }
        var out: [String] = []
        for b in allBands {
            let mask = b.isTDD ? p[3] : p[4]
            if mask & b.bit != 0 { out.append(b.name) }
        }
        if p[3] & 2 != 0 { out.append("B34") }
        return out
    }

    func query() async {
        busy = true; defer { busy = false }
        status = "正在连 \(ip):\(port) 查询…"
        let s = ATSession()
        do {
            try await s.connect(host: ip, port: port)
            addLog("已连上 \(ip):\(port)")
            let at = try await s.send("AT")
            addLog("AT 回应：\(at.trimmingCharacters(in: .whitespacesAndNewlines))")
            let resp = try await s.send("AT*BAND?")
            addLog("AT*BAND? 回应：\(resp.trimmingCharacters(in: .whitespacesAndNewlines))")
            guard let p = Self.parseBand(resp) else {
                status = "通道通了，但频段回应看不懂，先截图日志给我"
                s.close(); return
            }
            currentParams = p
            selected = Set(Self.decode(p).filter { $0 != "B34" })
            if originalBand.isEmpty {
                originalBand = p.map(String.init).joined(separator: ",")
                addLog("已保存原始频段参数，可一键恢复")
            }
            status = "当前频段：\(Self.decode(p).joined(separator: "、"))"
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
        s.close()
    }


    // 网页后台探测：只读GET网关80/8080，看标题判断连的是不是随身WiFi后台
    func probeWeb() async {
        busy = true; defer { busy = false }
        status = "正在探测网页后台…"
        for urlText in ["http://\(ip)/", "http://\(ip):8080/"] {
            guard let url = URL(string: urlText) else { continue }
            var req = URLRequest(url: url); req.timeoutInterval = 4
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let html = String(data: data.prefix(65536), encoding: .utf8) ?? ""
                var title = ""
                if let a = html.range(of: "<title", options: .caseInsensitive),
                   let b = html.range(of: ">", range: a.upperBound..<html.endIndex),
                   let c = html.range(of: "</title>", options: .caseInsensitive, range: b.upperBound..<html.endIndex) {
                    title = String(html[b.upperBound..<c.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                addLog("网页后台 \(urlText) 状态\(code) 标题：\(title.isEmpty ? "无" : title)")
                status = "网页后台能打开（\(urlText)）。后台里只有仅4G、没有锁频，锁频点自动找设备走AT通道"
                return
            } catch {
                addLog("网页后台 \(urlText) 打不开：\(error.localizedDescription)")
            }
        }
        status = "网页后台也打不开：多半连错WiFi了。连上随身WiFi自己的WiFi（2.4G那个），关掉连接助理和VPN再试"
    }

    // 后台接口工厂探测：全只读。扒首页/JS接口路径+隐藏页+端口扫描，找开AT的门
    func probeBackend() async {
        busy = true; defer { busy = false }
        status = "正在探测后台接口（只读，不改设备）…"
        let base = "http://\(ip)"
        func get(_ urlText: String, timeout: TimeInterval = 4) async -> (Int, String) {
            guard let url = URL(string: urlText) else { return (0, "") }
            var req = URLRequest(url: url); req.timeoutInterval = timeout
            req.setValue(base + "/", forHTTPHeaderField: "Referer")
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                return (code, String(data: data.prefix(262144), encoding: .utf8) ?? "")
            } catch { return (0, "") }
        }
        func extract(_ pattern: String, _ text: String) -> [String] {
            guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
            let ns = text as NSString
            return re.matches(in: text, range: NSRange(location: 0, length: ns.length))
                .map { ns.substring(with: $0.range) }
        }
        let keywords = ["goform", "cgi", "/api", "atcmd", "at_cmd", "factory", "debug",
                        "prod", "band", "telnet", "adb", "8090", "net_mode", "lock"]
        var found = Set<String>()
        func scanText(_ label: String, _ text: String) {
            for p in extract("[\"'`](/[A-Za-z0-9_./?=&%\\-]{3,90})[\"'`]", text) {
                let clean = p.trimmingCharacters(in: CharacterSet(charactersIn: "\"'`"))
                let low = clean.lowercased()
                if keywords.contains(where: { low.contains($0) }) { found.insert(clean) }
            }
            for k in ["8090", "AT*PROD", "AT*BAND", "factory", "telnet", "adbd"] {
                if text.lowercased().contains(k.lowercased()) {
                    addLog("\(label) 含关键词 \(k)")
                }
            }
        }
        let (code, home) = await get(base + "/")
        addLog("后台首页 状态\(code) 大小\(home.count)")
        if code == 0 {
            status = "后台首页打不开，先确认连的是随身WiFi、网关IP对不对"
            addLog(status); return
        }
        scanText("首页", home)
        // 首页引用的JS逐个扒（最多10个）
        var assets: [String] = []
        for a in extract("(?:src|href)=[\"']([^\"']+\\.js[^\"']*)[\"']", home) {
            let v = a.replacingOccurrences(of: "src=", with: "")
                .replacingOccurrences(of: "href=", with: "")
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            if !assets.contains(v) { assets.append(v) }
        }
        addLog("首页JS文件\(assets.count)个")
        for a in assets.prefix(10) {
            let urlText = a.hasPrefix("http") ? a : base + (a.hasPrefix("/") ? a : "/" + a)
            let (c, js) = await get(urlText)
            addLog("JS \(a) 状态\(c) 大小\(js.count)")
            if c == 200 { scanText(a, js) }
        }
        if found.isEmpty {
            addLog("首页和JS里没找到接口路径（可能要登录后才加载）")
        } else {
            for p in found.sorted().prefix(40) { addLog("接口候选 \(p)") }
        }
        // 隐藏页只读试探
        for page in ["debug.html", "factory.html", "test.html", "advanced.html",
                     "band_lock.html", "net_adv.html", "system_debug.html",
                     "wifi_advanced.html", "hidden.html", "engineer.html"] {
            let (c, body) = await get(base + "/" + page, timeout: 3)
            if c == 200 && body.count > 200 {
                addLog("隐藏页 \(page) 能打开 大小\(body.count)")
                scanText(page, body)
            }
        }
        // 常用端口扫描（只连接不发送）
        var openPorts: [UInt16] = []
        for pt: UInt16 in [23, 5555, 2323, 8080, 8888, 9000, 10000, 2000,
                           3000, 5000, 7000, 8000, 8081, 8091, 8889, 1234] {
            let s = ATSession()
            if (try? await s.connect(host: ip, port: pt, timeout: 2)) != nil {
                openPorts.append(pt)
                addLog("端口 \(pt) 开着")
            }
            s.close()
        }
        status = "探测完：接口候选\(found.count)个，开着的端口\(openPorts.map(String.init).joined(separator: "、"))。日志截图发我，我按接口做下一版"
        addLog(status)
    }

    // 自动找设备：常见网关×AT端口逐个只读探测，查到频段才算找到
    func autoFind() async {
        busy = true; defer { busy = false }
        status = "正在自动找随身WiFi…"
        var candidates: [(String, UInt16)] = [(ip, port)]
        for g in ["192.168.0.1", "192.168.1.1", "192.168.8.1", "192.168.100.1"] {
            for pt: UInt16 in [8090, 23] { candidates.append((g, pt)) }
        }
        var seen = Set<String>()
        for (g, pt) in candidates {
            let key = "\(g):\(pt)"
            if seen.contains(key) { continue }
            seen.insert(key)
            let s = ATSession()
            do {
                try await s.connect(host: g, port: pt, timeout: 3)
                let resp = try await s.send("AT*BAND?", timeout: 4)
                if let p = Self.parseBand(resp) {
                    ip = g; portText = String(pt)
                    currentParams = p
                    selected = Set(Self.decode(p).filter { $0 != "B34" })
                    if originalBand.isEmpty {
                        originalBand = p.map(String.init).joined(separator: ",")
                    }
                    status = "找到随身WiFi \(g):\(pt)，当前频段：\(Self.decode(p).joined(separator: "、"))，可以直接锁"
                    addLog(status)
                    s.close(); return
                }
                addLog("\(key) 通了但不是AT频段通道")
            } catch {
                addLog("\(key) 不通")
            }
            s.close()
        }
        status = "没找到：确认连的是随身WiFi自己的WiFi（不是家里路由器5G WiFi），关连接助理/VPN，允许本地网络，再点自动找设备。还不行就是这台固件没开网络AT，只能电脑USB锁"
        addLog(status)
    }

    func apply(selectedBands: Set<String>, label: String) async {
        guard currentParams.count == 8 else {
            status = "先查询当前频段，查到才能锁"
            return
        }
        var p = currentParams
        var tdd = 0, fdd = 0
        for b in allBands where selectedBands.contains(b.name) {
            if b.isTDD { tdd |= b.bit } else { fdd |= b.bit }
        }
        p[3] = tdd; p[4] = fdd
        await write(params: p, label: label)
    }

    func restore() async {
        let nums = originalBand.split(separator: ",").compactMap { Int($0) }
        guard nums.count == 8 else {
            status = "还没有保存的原始参数，先查询一次"
            return
        }
        await write(params: nums, label: "恢复原始频段")
    }

    private func write(params: [Int], label: String) async {
        busy = true; defer { busy = false }
        let cmd = "AT*BAND=" + params.map(String.init).joined(separator: ",")
        status = "正在\(label)…"
        addLog("准备写入：\(cmd)")
        let s = ATSession()
        do {
            try await s.connect(host: ip, port: port)
            _ = try? await s.send("AT*PROD=1", timeout: 4)
            let resp = try await s.send(cmd, timeout: 10)
            addLog("写入回应：\(resp.trimmingCharacters(in: .whitespacesAndNewlines))")
            _ = try? await s.send("AT*PROD=0", timeout: 4)
            if resp.uppercased().contains("ERROR") {
                status = "写入被设备拒绝，看日志截图给我"
                s.close(); return
            }
            // 写入后设备可能重扫/断开，等一下再复查
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if let resp2 = try? await s.send("AT*BAND?", timeout: 6),
               let p = Self.parseBand(resp2) {
                currentParams = p
                status = "\(label)完成，复查频段：\(Self.decode(p).joined(separator: "、"))。等1分钟测速"
                addLog(status)
            } else {
                status = "\(label)已写入，设备重扫中断开是正常的，等1分钟再点查询复查"
                addLog(status)
            }
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
        s.close()
    }

    func reboot() async {
        busy = true; defer { busy = false }
        let s = ATSession()
        do {
            try await s.connect(host: ip, port: port)
            _ = try? await s.send("AT+RESET", timeout: 4)
            status = "已发重启，等设备回来再连WiFi查询"
            addLog(status)
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
        s.close()
    }
}

struct ContentView: View {
    @StateObject var m = Model()
    @State private var confirm: (title: String, action: () -> Void)?

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("淑楠随身WiFi锁频").font(.title2).bold()
                    Text("版本1.3 构建3 · 连上随身WiFi就能锁，不用电脑")
                        .font(.footnote).foregroundColor(.secondary)

                    GroupBox(label: Text("连接")) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("网关IP")
                                TextField("192.168.0.1", text: $m.ip)
                                    .keyboardType(.decimalPad)
                                    .textFieldStyle(.roundedBorder)
                                Text("端口")
                                TextField("8090", text: $m.portText)
                                    .keyboardType(.numberPad)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 80)
                            }
                            HStack {
                                ForEach(["192.168.0.1", "192.168.1.1", "192.168.8.1"], id: \.self) { ip in
                                    Button(ip) { m.ip = ip }
                                        .buttonStyle(.bordered)
                                        .font(.caption)
                                }
                            }
                            Text("先连随身WiFi自己的WiFi（一般2.4G），不要连家里路由器5G WiFi。网关IP看WiFi详情里路由器那一项。")
                                .font(.caption).foregroundColor(.orange)
                            Text("网关IP在手机WiFi详情里看路由器那一项，填那个。")
                                .font(.caption).foregroundColor(.secondary)
                            Button(m.busy ? "处理中…" : "查询当前频段") {
                                Task { await m.query() }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(m.busy)
                            HStack {
                                Button("自动找设备") { Task { await m.autoFind() } }
                                    .buttonStyle(.borderedProminent).disabled(m.busy)
                                Button("探测网页后台") { Task { await m.probeWeb() } }
                                    .buttonStyle(.bordered).disabled(m.busy)
                                if let u = URL(string: "http://\(m.ip)/") {
                                    Link("打开后台", destination: u).font(.callout)
                                }
                            }
                            Button("后台接口工厂探测（只读）") { Task { await m.probeBackend() } }
                                .buttonStyle(.borderedProminent).disabled(m.busy)
                            Text(m.status).font(.callout)
                        }
                    }

                    GroupBox(label: Text("一键锁频（联通）")) {
                        VStack(alignment: .leading, spacing: 10) {
                            preset("只锁B3（先试这个）", ["B3"])
                            preset("锁B3+B8", ["B3", "B8"])
                            preset("锁B1+B3+B8", ["B1", "B3", "B8"])
                            preset("只锁B8", ["B8"])
                            Text("只锁B1你试过卡，就不放了。每次锁完等1分钟，同一位置测速对比。")
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }

                    GroupBox(label: Text("自选频段")) {
                        VStack(alignment: .leading, spacing: 10) {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))], spacing: 10) {
                                ForEach(allBands) { b in
                                    Button(b.name) {
                                        if m.selected.contains(b.name) { m.selected.remove(b.name) }
                                        else { m.selected.insert(b.name) }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(m.selected.contains(b.name) ? .blue : .gray)
                                }
                            }
                            Button("锁定自选频段") {
                                let sel = m.selected
                                confirm = ("锁定 \(sel.sorted().joined(separator: "、"))？", {
                                    Task { await m.apply(selectedBands: sel, label: "锁定自选频段") }
                                })
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(!m.canWrite || m.selected.isEmpty)
                        }
                    }

                    GroupBox(label: Text("恢复与重启")) {
                        VStack(alignment: .leading, spacing: 10) {
                            if !m.originalBand.isEmpty {
                                Text("已保存原始参数：\(m.originalBand)")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            HStack {
                                Button("恢复原始频段") {
                                    confirm = ("恢复原始频段？", { Task { await m.restore() } })
                                }
                                .buttonStyle(.bordered)
                                .disabled(m.busy || m.originalBand.isEmpty)
                                Button("重启设备") {
                                    confirm = ("重启随身WiFi？", { Task { await m.reboot() } })
                                }
                                .buttonStyle(.bordered)
                                .disabled(m.busy)
                            }
                        }
                    }

                    GroupBox(label: Text("日志")) {
                        VStack(alignment: .leading, spacing: 6) {
                            if m.log.isEmpty {
                                Text("暂无日志").font(.caption).foregroundColor(.secondary)
                            }
                            ForEach(Array(m.log.enumerated()), id: \.offset) { _, line in
                                Text(line).font(.caption).textSelection(.enabled)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationBarHidden(true)
        }
        .alert(confirm?.title ?? "", isPresented: Binding(
            get: { confirm != nil },
            set: { if !$0 { confirm = nil } }
        )) {
            Button("取消", role: .cancel) { confirm = nil }
            Button("确定") { confirm?.action(); confirm = nil }
        } message: {
            Text("锁频后会断网重扫几十秒，属正常。")
        }
    }

    func preset(_ title: String, _ bands: Set<String>) -> some View {
        Button(title) {
            confirm = ("\(title)？", {
                Task { await m.apply(selectedBands: bands, label: title) }
            })
        }
        .buttonStyle(.bordered)
        .disabled(!m.canWrite)
    }
}

@main
struct ShunanWifiBandLockApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

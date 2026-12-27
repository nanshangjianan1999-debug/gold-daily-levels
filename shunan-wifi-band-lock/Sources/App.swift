import SwiftUI
import Network
import CryptoKit

// 淑楠随身WiFi锁频 1.9 / 构建9
// 1.8：一键全路探测（一次查完，只读不写入）。1.7真机：json_engineering_info通、
// 当前lte.band=8、base.js写侧file清单为空、锁频关键词全无。
// 本版一次查：①当前频段②全部json_info+device_management全部字段名
// ③全部xml候选含隐藏file直读(net_advace_set/wan_choose_net/app_fun_support_list等)
// ④base.js全部写入口(method/POST/ajax/xml_action/form/save)⑤首页表单链接
// ⑥当前网关全部常用TCP端口+AT只读查询⑦常见网关8090/23 AT。
// 绝不调用restart/restore_factory/upgrade/backfile/lock_cell_clear等动作GET。
// 1.7：多路只读探测。1.6真机日志扒出callJSON定义：jsonName="json_"+名字，
// url=xml_action.cgi?method=get&module=duster&file=json_<名字>+时间戳(无分隔符)。
// 1.6试的file=engineering_info少了json_前缀所以全404/400。本版一次查多路：
// ①正确地址file=json_engineering_info(带/不带时间戳)读工程信息全字段；
// ②其余17个*_info动作同样json_前缀逐个只读(绝不调用device_restart/
// device_restore_factory)；③base.js写侧扫描method=set的file清单+锁频关键词
// (net_advace_set/wan_choose_net/app_fun_support_list只在JS里出现才只读GET)；
// ④首页其他JS逐个扫写侧/锁频关键词。全只读不写入、不发set。
// 1.6：engineering_info接口。1.5真机日志：全部xml无AT命令字段，但base.js里有
// 1.6：engineering_info接口。1.5真机日志：全部xml无AT命令字段，但base.js里有
// callJSON("engineering_info")返回json.lte.band/ECGI/ulEuArfcn，另有callJSON动作
// device_restore_factory(危险，绝不调用)。本版扒callJSON定义+全部动作名清单，
// 逐个只读试engineering_info候选地址(json_action/protected/xml file等)，
// 读回JSON全字段记日志；只读不写入、不调用恢复出厂等动作。
// 1.5：工程模式AT透传探测。1.4真机日志：wan里Engineering_mode=1已开、
// NW_mode=2、prefer_lte_type=1、network_param=30、init1/init2为空，wan无频段字段。
// 登录后逐个读全部duster xml文件(wan/statistics/diagnostic/detailed_log/admin/acs/
// device_management/message/sysinfo等+at/engineering/factory/debug/modem候选)，
// 找at/cmd/command/engineering/band/init等透传字段；base.js全量扒file=/页面/AT上下文。
// 只读不写入；只有真找到空的命令字段才允许发只读AT*BAND?透传查询。
// 1.4：xml_action接口锁频。1.3探测确认这台是Marvell duster后台：
// /login.cgi Digest登录(realm Highwmg) + /xml_action.cgi?method=get/set&module=duster&file=wan/status1。
// 登录后读status1当前频段与wan全部字段；只写wan里设备自己报出的频段字段
// (逗号频段表/逐频段开关)，格式不明绝不乱写，字段全记日志截图定版。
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


// MARK: - Marvell duster xml_action 接口
final class DusterClient {
    let host: String; let user: String; let password: String
    private var realm = "Highwmg"; private var nonce = ""; private var qop = "auth"
    private var nc = 0
    init(host: String, user: String, password: String) {
        self.host = host; self.user = user; self.password = password
    }
    static func md5(_ s: String) -> String {
        Insecure.MD5.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    private func cnonce() -> String {
        String(Self.md5("\(Int.random(in: 0...100000))\(Int(Date().timeIntervalSince1970 * 1000))").prefix(16))
    }
    private func authHeader(_ method: String) -> String {
        nc += 1
        let ncs = String(format: "%08X", nc)
        let cn = cnonce()
        let ha1 = Self.md5("\(user):\(realm):\(password)")
        let ha2 = Self.md5("\(method):/cgi/xml_action.cgi")
        let resp = Self.md5("\(ha1):\(nonce):\(ncs):\(cn):\(qop):\(ha2)")
        return "Digest username=\"\(user)\", realm=\"\(realm)\", nonce=\"\(nonce)\", uri=\"/cgi/xml_action.cgi\", response=\"\(resp)\", qop=\(qop), nc=\(ncs), cnonce=\"\(cn)\""
    }
    private func http(_ path: String, method: String = "GET", body: String? = nil,
                      auth: Bool = false) async throws -> (Int, [String: String], String) {
        guard let url = URL(string: "http://\(host)\(path)") else {
            throw ATError.failed("地址不对")
        }
        var req = URLRequest(url: url); req.timeoutInterval = 8
        req.httpMethod = method
        req.setValue("http://\(host)/", forHTTPHeaderField: "Referer")
        if auth { req.setValue(authHeader(method), forHTTPHeaderField: "Authorization") }
        if let body {
            req.httpBody = body.data(using: .utf8)
            req.setValue("application/xml", forHTTPHeaderField: "Content-Type")
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let http = resp as? HTTPURLResponse
        var headers: [String: String] = [:]
        for (k, v) in http?.allHeaderFields ?? [:] {
            headers[String(describing: k).lowercased()] = String(describing: v)
        }
        return (http?.statusCode ?? 0, headers,
                String(data: data.prefix(524288), encoding: .utf8) ?? "")
    }
    func login() async throws -> String {
        let (_, headers, _) = try await http("/login.cgi")
        let wa = headers["www-authenticate"] ?? ""
        guard wa.contains("Digest") else {
            throw ATError.failed("后台没给Digest登录挑战，返回头：\(wa.isEmpty ? "无" : wa)")
        }
        for part in wa.replacingOccurrences(of: "Digest ", with: "").split(separator: ",") {
            let kv = part.split(separator: "=", maxSplits: 1)
            guard kv.count == 2 else { continue }
            let k = kv[0].trimmingCharacters(in: .whitespaces)
            let v = kv[1].trimmingCharacters(in: CharacterSet(charactersIn: " \""))
            if k == "realm" { realm = v }
            if k == "nonce" { nonce = v }
            if k == "qop" { qop = v }
        }
        guard !nonce.isEmpty else { throw ATError.failed("登录挑战里没nonce") }
        let cn = cnonce()
        let ha1 = Self.md5("\(user):\(realm):\(password)")
        let ha2 = Self.md5("GET:/cgi/protected.cgi")
        let resp = Self.md5("\(ha1):\(nonce):00000001:\(cn):\(qop):\(ha2)")
        let q = "/login.cgi?Action=Digest&username=\(user)&realm=\(realm)&nonce=\(nonce)&response=\(resp)&qop=\(qop)&cnonce=\(cn)&temp=marvell&client=APP"
        let (_, _, body) = try await http(q, auth: true)
        guard body.contains("200 OK") else {
            throw ATError.failed("后台登录被拒：账号密码不对？后台返回：\(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120))")
        }
        return body.lowercased().contains("super") ? "super" : "normal"
    }
    func get(_ file: String) async throws -> String {
        let (_, _, body) = try await http(
            "/xml_action.cgi?method=get&module=duster&file=\(file)", auth: true)
        if body.contains("UNAUTHORIZED") {
            throw ATError.failed("读\(file)未授权，登录可能被后台踢了，再点一次")
        }
        return body
    }
    func set(_ file: String, _ xml: String) async throws -> String {
        let body = "<?xml version=\"1.0\" encoding=\"US-ASCII\"?> " + xml
        let (_, _, resp) = try await http(
            "/xml_action.cgi?method=set&module=duster&file=\(file)",
            method: "POST", body: body, auth: true)
        if resp.contains("UNAUTHORIZED") {
            throw ATError.failed("写\(file)未授权，登录可能被后台踢了，再点一次")
        }
        return resp
    }
    func rawGet(_ path: String) async throws -> String {
        let (_, _, body) = try await http(path, auth: true)
        return body
    }
    func rawGetStatus(_ path: String, auth: Bool = true) async throws -> (Int, String) {
        let (code, _, body) = try await http(path, auth: auth)
        return (code, body)
    }
}

@MainActor
final class Model: ObservableObject {
    @AppStorage("gatewayIP") var ip: String = "192.168.0.1"
    @AppStorage("atPort") var portText: String = "8090"
    @AppStorage("originalBand") var originalBand: String = ""
    @AppStorage("adminUser") var adminUser: String = "admin"
    @AppStorage("adminPass") var adminPass: String = "admin"
    @Published var xmlBandFields: [(String, String)] = []
    @Published var xmlReady = false
    @Published var atCmdField: (String, String)? = nil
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
        if log.count > 800 { log.removeLast(log.count - 800) }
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


    // MARK: xml_action 接口锁频
    static func xmlLeaves(_ xml: String) -> [(String, String)] {
        guard let re = try? NSRegularExpression(
            pattern: "<([A-Za-z0-9_\\-]+)>([^<>]*)</\\1>") else { return [] }
        let ns = xml as NSString
        return re.matches(in: xml, range: NSRange(location: 0, length: ns.length)).map {
            (ns.substring(with: $0.range(at: 1)),
             ns.substring(with: $0.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }
    static func redact(_ xml: String) -> String {
        var out = xml
        for tag in ["IMEI", "IMSI", "ICCID", "imei", "imsi", "iccid",
                    "password", "passwd", "wifi_key", "psk", "key"] {
            if let re = try? NSRegularExpression(
                pattern: "(<\(tag)>)[^<>]*(</\(tag)>)", options: .caseInsensitive) {
                out = re.stringByReplacingMatches(
                    in: out, range: NSRange(location: 0, length: (out as NSString).length),
                    withTemplate: "$1***$2")
            }
        }
        return out
    }

    func xmlQuery() async {
        busy = true; defer { busy = false }
        status = "正在登录后台读xml_action…"
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        do {
            let kind = try await c.login()
            addLog("后台登录成功，类型\(kind)")
            let st = try await c.get("status1")
            let stLeaves = Self.xmlLeaves(st)
            func pick(_ tag: String) -> String {
                stLeaves.first { $0.0.lowercased() == tag }?.1 ?? ""
            }
            addLog("当前频段band=\(pick("band")) sys_mode=\(pick("sys_mode")) rsrp=\(pick("rsrp")) 运营商=\(pick("network_name"))")
            let wan = try await c.get("wan")
            let leaves = Self.xmlLeaves(wan)
            addLog("wan字段共\(leaves.count)个")
            let keys = ["band", "mode", "net", "lte", "rat", "freq", "lock", "cell"]
            xmlBandFields = leaves.filter { leaf in
                keys.contains { leaf.0.lowercased().contains($0) }
            }
            for (t, v) in xmlBandFields { addLog("wan字段 \(t)=\(v)") }
            // 全字段记日志（脱敏、分段），截图发回定版
            let safe = Self.redact(wan).replacingOccurrences(of: "\n", with: "")
            var idx = safe.startIndex
            var part = 1
            while idx < safe.endIndex {
                let end = safe.index(idx, offsetBy: 900, limitedBy: safe.endIndex) ?? safe.endIndex
                addLog("wan原文\(part)：\(safe[idx..<end])")
                idx = end; part += 1
                if part > 8 { break }
            }
            // 登录后扒base.js里的file=与页面名，找网络设置入口
            if let js = try? await c.rawGet("/js/base.js") {
                var names = Set<String>()
                if let re = try? NSRegularExpression(
                    pattern: "file=([A-Za-z0-9_\\-]+)|([A-Za-z0-9_\\-]+\\.html)") {
                    let ns = js as NSString
                    for m in re.matches(in: js, range: NSRange(location: 0, length: ns.length)) {
                        for g in 1...2 where m.range(at: g).location != NSNotFound {
                            names.insert(ns.substring(with: m.range(at: g)))
                        }
                    }
                }
                let hits = names.filter { n in
                    ["wan", "net", "band", "mode", "smart", "cell", "lte"]
                        .contains { n.lowercased().contains($0) }
                }.sorted()
                addLog("base.js网络相关入口：\(hits.joined(separator: "、"))")
            }
            xmlReady = true
            let writable = xmlWritableField()
            if let w = writable {
                status = "xml接口通了，找到可写频段字段\(w.0)=\(w.1)，下面选频段点xml锁频"
            } else {
                status = "xml接口通了，当前band=\(pick("band"))，但wan里没认出可写频段字段，日志截图发我定版"
            }
            addLog(status)
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
    }


    // MARK: 工程模式AT透传探测（只读）
    func probeEngineering() async {
        busy = true; defer { busy = false }
        status = "正在工程模式AT透传探测（只读）…"
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        do {
            let kind = try await c.login()
            addLog("后台登录成功，类型\(kind)")
            let files = ["wan","status1","statistics","pin_puk","device_management",
                "custom_fw","message","wlan_setting","wlan_security","firewall","locale",
                "management","detailed_log","diagnostic","sysinfo","admin","acs","lan",
                "theme","time_setting","internet_access_control","phonebook",
                "at","atcmd","at_cmd","engineering","engineer","factory","debug",
                "modem","cellular","network","radio","rf","band","ussd","smart",
                "status","status2","wan2","net","lte","cell","test","advanced"]
            let keys = ["at","cmd","command","engineer","factory","debug","band","freq",
                        "lock","telnet","adb","shell","diag","init","network_param",
                        "nw_mode","prefer","prod","uart","serial","console"]
            var hits = 0
            for f in files {
                guard let body = try? await c.get(f), body.contains("<RGW>") else { continue }
                let leaves = Self.xmlLeaves(body)
                if leaves.isEmpty { continue }
                let interesting = leaves.filter { leaf in
                    keys.contains { leaf.0.lowercased().contains($0) }
                }
                addLog("xml文件 \(f)：\(body.count)字节 字段\(leaves.count)个")
                for (t, v) in interesting.prefix(30) {
                    hits += 1
                    let safeV = ["imei","imsi","iccid","password","passwd","psk"]
                        .contains { t.lowercased().contains($0) } ? "***" : v
                    addLog("  \(f).\(t)=\(safeV)")
                    let low = t.lowercased()
                    if (low.contains("atcmd") || low.contains("at_cmd") ||
                        low == "at" || low.contains("command") || low.hasSuffix("_cmd")) && v.isEmpty {
                        atCmdField = (f, t)
                        addLog("  找到空命令字段 \(f).\(t)，可透传只读查询")
                    }
                }
            }
            // base.js 全量：file=清单、页面清单、AT/工程上下文
            if let js = try? await c.rawGet("/js/base.js"), js.count > 1000 {
                addLog("base.js \(js.count)字节")
                func allMatches(_ pattern: String) -> [String] {
                    guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
                    let ns = js as NSString
                    return re.matches(in: js, range: NSRange(location: 0, length: ns.length))
                        .compactMap { m in
                            for g in 1..<m.numberOfRanges where m.range(at: g).location != NSNotFound {
                                return ns.substring(with: m.range(at: g))
                            }
                            return nil
                        }
                }
                let fileNames = Array(Set(allMatches("file=([A-Za-z0-9_\\-]+)"))).sorted()
                addLog("base.js file清单：\(fileNames.joined(separator: "、"))")
                let pages = Array(Set(allMatches("([A-Za-z0-9_\\-/]+\\.html)"))).sorted()
                addLog("base.js页面清单：\(pages.prefix(60).joined(separator: "、"))")
                for kw in ["Engineering", "engineering", "AT*", "atcmd", "diagnostic",
                           "factory", "debug", "band", "init1", "network_param"] {
                    var start = js.startIndex; var shown = 0
                    while shown < 3, let r = js.range(of: kw, range: start..<js.endIndex) {
                        let a = js.index(r.lowerBound, offsetBy: -60, limitedBy: js.startIndex) ?? js.startIndex
                        let b = js.index(r.upperBound, offsetBy: 80, limitedBy: js.endIndex) ?? js.endIndex
                        addLog("base.js含\(kw)：…\(js[a..<b].replacingOccurrences(of: "\n", with: " "))…")
                        start = r.upperBound; shown += 1
                    }
                }
            }
            status = atCmdField != nil
                ? "找到AT透传命令字段\(atCmdField!.0).\(atCmdField!.1)，点下面透传查询"
                : "透传探测完：相关字段\(hits)条，没找到现成AT命令字段。日志截图发我定版"
            addLog(status)
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
    }


    // MARK: engineering_info 接口探测（只读）
    static func jsonLeaves(_ obj: Any, _ prefix: String = "") -> [(String, String)] {
        if let d = obj as? [String: Any] {
            return d.keys.sorted().flatMap { k in
                jsonLeaves(d[k]!, prefix.isEmpty ? k : "\(prefix).\(k)")
            }
        }
        if let a = obj as? [Any] {
            return a.enumerated().flatMap { i, v in jsonLeaves(v, "\(prefix)[\(i)]") }
        }
        return [(prefix, String(describing: obj))]
    }

    func probeEngineeringInfo() async {
        busy = true; defer { busy = false }
        status = "正在engineering_info接口探测（只读）…"
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        do {
            let kind = try await c.login()
            addLog("后台登录成功，类型\(kind)")
            // 1) base.js：callJSON定义、全部动作名、engineering_info上下文
            if let js = try? await c.rawGet("/js/base.js"), js.count > 1000 {
                addLog("base.js \(js.count)字节")
                func ctx(_ kw: String, _ before: Int, _ after: Int, _ maxShow: Int) {
                    var start = js.startIndex; var shown = 0
                    while shown < maxShow, let r = js.range(of: kw, range: start..<js.endIndex) {
                        let a = js.index(r.lowerBound, offsetBy: -before, limitedBy: js.startIndex) ?? js.startIndex
                        let b = js.index(r.upperBound, offsetBy: after, limitedBy: js.endIndex) ?? js.endIndex
                        let text = String(js[a..<b]).replacingOccurrences(of: "\n", with: " ")
                        var i = text.startIndex
                        while i < text.endIndex {
                            let j = text.index(i, offsetBy: 480, limitedBy: text.endIndex) ?? text.endIndex
                            addLog("base.js[\(kw)] …\(text[i..<j])…")
                            i = j
                        }
                        start = r.upperBound; shown += 1
                    }
                    if shown == 0 { addLog("base.js里没找到 \(kw)") }
                }
                ctx("function callJSON", 20, 700, 2)
                ctx("callJSON=", 20, 700, 2)
                ctx("callJSON =", 20, 700, 2)
                ctx("engineering_info", 300, 900, 3)
                // 全部 callJSON("动作") 清单——看有没有锁频/设置类动作
                if let re = try? NSRegularExpression(pattern: "callJSON\\(\\s*[\"']([A-Za-z0-9_\\-]+)[\"']") {
                    let ns = js as NSString
                    let actions = Array(Set(re.matches(in: js, range: NSRange(location: 0, length: ns.length))
                        .map { ns.substring(with: $0.range(at: 1)) })).sorted()
                    addLog("base.js callJSON动作共\(actions.count)个：\(actions.joined(separator: "、"))")
                }
                // json/cgi 相关路径清单
                if let re = try? NSRegularExpression(pattern: "([A-Za-z0-9_\\-/]+\\.cgi)") {
                    let ns = js as NSString
                    let cgis = Array(Set(re.matches(in: js, range: NSRange(location: 0, length: ns.length))
                        .map { ns.substring(with: $0.range(at: 1)) })).sorted()
                    addLog("base.js cgi清单：\(cgis.joined(separator: "、"))")
                }
            } else {
                addLog("base.js没读到，跳过定义扒取，直接试候选地址")
            }
            // 2) 逐个只读试 engineering_info 候选地址（绝不调用device_restore_factory等动作）
            let candidates = [
                "/xml_action.cgi?method=get&module=duster&file=engineering_info",
                "/cgi/xml_action.cgi?method=get&module=duster&file=engineering_info",
                "/cgi/json_action.cgi?Action=engineering_info",
                "/json_action.cgi?Action=engineering_info",
                "/cgi/json_action.cgi?action=engineering_info",
                "/json_action.cgi?action=engineering_info",
                "/cgi/protected.cgi?Action=engineering_info",
                "/protected.cgi?Action=engineering_info",
                "/xml_action.cgi?method=get&module=json&file=engineering_info",
                "/cgi/json.cgi?Action=engineering_info",
                "/json.cgi?Action=engineering_info",
            ]
            var found = ""
            for path in candidates {
                guard let (code, body) = try? await c.rawGetStatus(path) else {
                    addLog("试 \(path)：请求失败"); continue
                }
                let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
                addLog("试 \(path)：HTTP\(code) \(body.count)字节 前缀\(Self.redact(String(trimmed.prefix(160))))")
                if code == 200, trimmed.hasPrefix("{") || trimmed.hasPrefix("[") {
                    if let data = trimmed.data(using: .utf8),
                       let obj = try? JSONSerialization.jsonObject(with: data) {
                        let leaves = Self.jsonLeaves(obj)
                        addLog("engineering_info JSON字段\(leaves.count)个：")
                        for (k, v) in leaves.prefix(80) {
                            let safeV = ["imei","imsi","iccid","password","passwd","psk"]
                                .contains { k.lowercased().contains($0) } ? "***" : v
                            addLog("  \(k)=\(safeV)")
                        }
                        if leaves.contains(where: { $0.0.lowercased().contains("band") }) {
                            found = path
                        }
                    }
                } else if code == 200, body.contains("<RGW>") {
                    let leaves = Self.xmlLeaves(body)
                    addLog("engineering_info XML字段\(leaves.count)个：")
                    for (t, v) in leaves.prefix(80) { addLog("  \(t)=\(v)") }
                    if leaves.contains(where: { $0.0.lowercased().contains("band") }) {
                        found = path
                    }
                }
            }
            status = found.isEmpty
                ? "engineering_info探测完：候选地址没读回band字段，日志截图发我定版"
                : "engineering_info通了：\(found) 读回band字段，日志截图发我"
            addLog(status)
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
    }


    // MARK: 1.7 多路只读探测（json_正确地址 + 全部info + 写侧扫描）
    func probeV17() async {
        busy = true; defer { busy = false }
        status = "正在1.7多路只读探测…"
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        func masked(_ k: String, _ v: String) -> String {
            ["imei","imsi","iccid","password","passwd","psk","serial","mac"]
                .contains { k.lowercased().contains($0) } ? "***" : v
        }
        func dumpJSON(_ label: String, _ body: String, all: Bool) -> Bool {
            let t = body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard t.hasPrefix("{") || t.hasPrefix("["),
                  let data = t.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) else { return false }
            let leaves = Self.jsonLeaves(obj)
            let keys = ["band","earfcn","cell","rsrp","rsrq","sinr","mode","mcc","mnc",
                        "tac","ecgi","freq","pci","lock","rat","lte","nr","channel"]
            let show = all ? leaves : leaves.filter { leaf in
                keys.contains { leaf.0.lowercased().contains($0) }
            }
            addLog("\(label) JSON字段\(leaves.count)个，显示\(show.count)个：")
            for (k, v) in show.prefix(80) { addLog("  \(k)=\(masked(k, v))") }
            return leaves.contains { $0.0.lowercased().contains("band") }
        }
        do {
            let kind = try await c.login()
            addLog("后台登录成功，类型\(kind)")
            let ms = Int(Date().timeIntervalSince1970 * 1000)
            // ① 正确地址：file=json_engineering_info（1.6少了json_前缀）
            var engOK = false
            for path in [
                "/xml_action.cgi?method=get&module=duster&file=json_engineering_info",
                "/xml_action.cgi?method=get&module=duster&file=json_engineering_info\(ms)",
                "/xml_action.cgi?method=get&module=duster&file=json_engineering_info&\(ms)",
            ] {
                guard let (code, body) = try? await c.rawGetStatus(path) else {
                    addLog("试 \(path)：请求失败"); continue
                }
                addLog("试 \(path)：HTTP\(code) \(body.count)字节 前缀\(Self.redact(String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160))))")
                if code == 200 && dumpJSON("json_engineering_info", body, all: true) { engOK = true }
                if engOK { break }
            }
            // ② 其余 *_info 动作逐个只读（不调用 restart / restore_factory）
            let infos = ["account_management_info","custom_fw_info","device_management_info",
                         "dhcp_info","firmware_info","homepage_info","login_info","mss_status",
                         "mss_support_info","status_info","wan_apn_profile_info","wan_info",
                         "wan_pdp_context_info","wlan_info","wlan_mac_filters_info",
                         "wlan_security_info","wlan_wps_info"]
            for a in infos {
                let path = "/xml_action.cgi?method=get&module=duster&file=json_\(a)"
                guard let (code, body) = try? await c.rawGetStatus(path) else {
                    addLog("json_\(a)：请求失败"); continue
                }
                addLog("json_\(a)：HTTP\(code) \(body.count)字节")
                if code == 200 { _ = dumpJSON("json_\(a)", body, all: false) }
            }
            // ③ base.js 写侧扫描：method=set 的 file 清单 + 锁频关键词
            var jsAll = ""
            if let js = try? await c.rawGet("/js/base.js"), js.count > 1000 {
                jsAll = js
                addLog("base.js \(js.count)字节，写侧扫描：")
                var setFiles = Set<String>()
                var start = js.startIndex; var shown = 0
                while let r = js.range(of: "method=set", range: start..<js.endIndex) {
                    let a = js.index(r.lowerBound, offsetBy: -80, limitedBy: js.startIndex) ?? js.startIndex
                    let b = js.index(r.upperBound, offsetBy: 120, limitedBy: js.endIndex) ?? js.endIndex
                    let ctxText = String(js[a..<b])
                    if let re = try? NSRegularExpression(pattern: "file=([A-Za-z0-9_\\-]+)") {
                        let ns = ctxText as NSString
                        for m in re.matches(in: ctxText, range: NSRange(location: 0, length: ns.length)) {
                            setFiles.insert(ns.substring(with: m.range(at: 1)))
                        }
                    }
                    if shown < 12 {
                        addLog("base.js[method=set] …\(ctxText.replacingOccurrences(of: "\n", with: " "))…")
                        shown += 1
                    }
                    start = r.upperBound
                }
                addLog("base.js写侧file清单：\(setFiles.sorted().joined(separator: "、"))")
                for kw in ["net_advace_set","wan_choose_net","app_fun_support_list",
                           "engineering_set","band_lock","lock_band","lock_cell",
                           "at_cmd","AT*BAND","callXML","super"] {
                    addLog("base.js关键词 \(kw)：\(js.contains(kw) ? "有" : "无")")
                }
                // 同族高级网络文件：只在他自己JS里出现才只读GET
                for f in ["net_advace_set","wan_choose_net","app_fun_support_list"] where js.contains(f) {
                    let path = "/xml_action.cgi?method=get&module=duster&file=\(f)"
                    if let (code, body) = try? await c.rawGetStatus(path) {
                        addLog("只读GET \(f)：HTTP\(code) \(body.count)字节 前缀\(Self.redact(String(body.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))))")
                        if code == 200 {
                            _ = dumpJSON(f, body, all: true)
                            if body.contains("<RGW>") {
                                for (t, v) in Self.xmlLeaves(body).prefix(60) {
                                    addLog("  \(f).\(t)=\(masked(t, v))")
                                }
                            }
                        }
                    }
                }
            } else {
                addLog("base.js没读到，跳过写侧扫描")
            }
            // ④ 首页其他JS逐个扫写侧/锁频关键词
            if let home = try? await c.rawGet("/") {
                var srcs = Set<String>()
                if let re = try? NSRegularExpression(pattern: "src=[\"']([^\"']+\\.js)[\"']") {
                    let ns = home as NSString
                    for m in re.matches(in: home, range: NSRange(location: 0, length: ns.length)) {
                        srcs.insert(ns.substring(with: m.range(at: 1)))
                    }
                }
                addLog("首页JS共\(srcs.count)个：\(srcs.sorted().joined(separator: "、"))")
                for src in srcs.sorted().prefix(10) where !src.contains("base.js") {
                    let path = src.hasPrefix("/") ? src : "/" + src
                    guard let js = try? await c.rawGet(path), js.count > 100 else { continue }
                    let hits = ["method=set","band_lock","lock_band","lock_cell","at_cmd",
                                "AT*BAND","net_advace","wan_choose","engineering"]
                        .filter { js.contains($0) }
                    addLog("\(src) \(js.count)字节 命中：\(hits.isEmpty ? "无" : hits.joined(separator: "、"))")
                    jsAll += js
                }
            }
            status = engOK
                ? "1.7探测完：json_engineering_info通了读回band，日志截图发我定版"
                : "1.7探测完：日志截图发我，看写侧清单里有没有锁频入口"
            addLog(status)
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
    }


    // MARK: 1.8 一键全路探测（一次查完，只读）
    func probeV18() async {
        busy = true; defer { busy = false }
        status = "正在1.8一键全路探测（一次查完，只读）…"
        addLog("===1.8一键全路探测开始，只读不写入===")
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        var atFound = ""
        var hiddenHit: [String] = []
        var writeFiles: [String] = []
        var bandWriteHit: [String] = []
        func masked(_ k: String, _ v: String) -> String {
            ["imei","imsi","iccid","password","passwd","psk","serial","mac","key"]
                .contains { k.lowercased().contains($0) } ? "***" : v
        }
        let interest = ["band","earfcn","cell","rsrp","rsrq","sinr","mode","mcc","mnc",
                        "tac","ecgi","freq","pci","lock","rat","lte","channel","init",
                        "network_param","prefer","plmn","cmd","command","engineer",
                        "factory","debug","telnet","adb","shell","diag","prod","uart",
                        "acs","tr069","custom","cloud","super","manual","choose","advance","atcmd","at_cmd"]
        func dumpJSON(_ label: String, _ body: String, allKeys: Bool) {
            let t = body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard t.hasPrefix("{") || t.hasPrefix("["),
                  let data = t.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) else { return }
            let leaves = Self.jsonLeaves(obj)
            if allKeys {
                let keys = leaves.map { $0.0 }
                var i = 0
                while i < keys.count {
                    let chunk = Array(keys[i..<min(i + 25, keys.count)])
                    addLog("\(label)字段名：\(chunk.joined(separator: "、"))")
                    i += 25
                }
            }
            let show = leaves.filter { leaf in
                interest.contains { leaf.0.lowercased().contains($0) }
            }
            addLog("\(label) JSON字段\(leaves.count)个，相关\(show.count)个：")
            for (k, v) in show.prefix(100) { addLog("  \(k)=\(masked(k, v))") }
        }
        do {
            let kind = try await c.login()
            addLog("【1/7】后台登录成功，类型\(kind)，网关\(ip)")
            // ① 当前频段
            if let (code, body) = try? await c.rawGetStatus(
                "/xml_action.cgi?method=get&module=duster&file=json_engineering_info"),
               code == 200 {
                dumpJSON("当前工程信息", body, allKeys: false)
            } else { addLog("当前工程信息没读到") }
            // wan关键字段（含init1/init2，只读看不写）
            if let wan = try? await c.get("wan") {
                for (t, v) in Self.xmlLeaves(wan) where
                    ["init","network_param","nw_mode","prefer","engineering","band","mode"]
                    .contains(where: { t.lowercased().contains($0) }) {
                    addLog("wan.\(t)=\(masked(t, v))")
                }
            }
            // ② 全部json_info，device_management全字段名
            addLog("【2/7】全部json_info只读…")
            let infos = ["account_management_info","custom_fw_info","device_management_info",
                         "dhcp_info","firmware_info","homepage_info","login_info","mss_status",
                         "mss_support_info","status_info","wan_apn_profile_info","wan_info",
                         "wan_pdp_context_info","wlan_info","wlan_mac_filters_info",
                         "wlan_security_info","wlan_wps_info","engineering_info"]
            for a in infos {
                let path = "/xml_action.cgi?method=get&module=duster&file=json_\(a)"
                guard let (code, body) = try? await c.rawGetStatus(path) else {
                    addLog("json_\(a)：请求失败"); continue
                }
                addLog("json_\(a)：HTTP\(code) \(body.count)字节")
                if code == 200 {
                    dumpJSON("json_\(a)", body, allKeys: a == "device_management_info")
                }
            }
            // ③ 全部xml候选含隐藏file直读（排除动作型GET）
            addLog("【3/7】全部xml候选+隐藏file直读…")
            let files = ["wan","status1","status2","statistics","pin_puk","device_management",
                "custom_fw","message","wlan_setting","wlan_security","firewall","locale",
                "management","detailed_log","diagnostic","sysinfo","admin","acs","lan",
                "theme","time_setting","internet_access_control","phonebook",
                "net_advace_set","net_advance_set","wan_choose_net","app_fun_support_list",
                "net_advance","advanced_network","network_setting","wan_setting",
                "mobile_network","cellular_setting","lte_setting","band_setting",
                "lock_band","band_lock","engineering_setting","debug_setting",
                "factory_setting","at_setting","modem_setting","radio_setting",
                "rf_setting","smart_network","choose_net","prefer_network",
                "manual_network","plmn","at","atcmd","at_cmd","engineering","engineer",
                "factory","debug","modem","cellular","network","radio","rf","band",
                "ussd","smart","status","wan2","net","lte","cell","test","advanced",
                "hidden","super","cloud","tr069","cwmp","snmp","upnp","adb","telnet"]
            for f in files {
                guard let (code, body) = try? await c.rawGetStatus(
                    "/xml_action.cgi?method=get&module=duster&file=\(f)") else { continue }
                if body.contains("<RGW>") {
                    let leaves = Self.xmlLeaves(body)
                    if leaves.isEmpty { continue }
                    let show = leaves.filter { leaf in
                        interest.contains { leaf.0.lowercased().contains($0) }
                    }
                    addLog("xml \(f)：HTTP\(code) \(body.count)字节 字段\(leaves.count)个 相关\(show.count)个")
                    if ["net_advace_set","net_advance_set","wan_choose_net",
                        "app_fun_support_list"].contains(f) { hiddenHit.append(f) }
                    for (t, v) in show.prefix(40) {
                        addLog("  \(f).\(t)=\(masked(t, v))")
                        let low = t.lowercased()
                        if low.contains("band") &&
                           (v.contains(",") || v == "0" || v == "1") {
                            bandWriteHit.append("\(f).\(t)=\(v)")
                        }
                        if (low.contains("atcmd") || low.contains("at_cmd") ||
                            low == "at" || low.contains("command") ||
                            low.hasSuffix("_cmd")) && v.isEmpty {
                            atCmdField = (f, t)
                            addLog("  找到空命令字段 \(f).\(t)")
                        }
                    }
                } else if code == 200 && body.trimmingCharacters(
                    in: .whitespacesAndNewlines).hasPrefix("{") {
                    addLog("xml \(f)：HTTP200 JSON \(body.count)字节")
                    dumpJSON(f, body, allKeys: false)
                    hiddenHit.append(f)
                }
            }
            addLog("隐藏file命中：\(hiddenHit.isEmpty ? "无" : hiddenHit.joined(separator: "、"))")
            // ④ base.js全部写入口
            addLog("【4/7】base.js全部写入口扫描…")
            if let js = try? await c.rawGet("/js/base.js"), js.count > 1000 {
                addLog("base.js \(js.count)字节")
                func allVals(_ pattern: String) -> [String] {
                    guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
                    let ns = js as NSString
                    return re.matches(in: js, range: NSRange(location: 0, length: ns.length))
                        .compactMap { m in
                            m.numberOfRanges > 1 &&
                            m.range(at: 1).location != NSNotFound
                                ? ns.substring(with: m.range(at: 1)) : nil
                        }
                }
                writeFiles = Array(Set(allVals("file=([A-Za-z0-9_\\-]+)"))).sorted()
                addLog("base.js全部file值：\(writeFiles.joined(separator: "、"))")
                addLog("base.js全部method值：\(Array(Set(allVals("method=([A-Za-z]+)"))).sorted().joined(separator: "、"))")
                addLog("base.js全部callJSON动作：\(Array(Set(allVals("callJSON\\(\\\"([A-Za-z0-9_]+)\\\""))).sorted().joined(separator: "、"))")
                for kw in ["method=set","\"POST\"","'POST'","$.ajax","xml_action",
                           ".submit","save","apply","setXML","callXML","band_lock",
                           "lock_band","lock_cell","at_cmd","AT*BAND","net_advace",
                           "wan_choose","app_fun","super","init1","Engineering_mode"] {
                    let n = js.components(separatedBy: kw).count - 1
                    addLog("base.js含\(kw)：\(n)处")
                }
                for kw in ["xml_action", "\"POST\""] {
                    var start = js.startIndex; var shown = 0
                    while shown < 10, let r = js.range(of: kw, range: start..<js.endIndex) {
                        let a = js.index(r.lowerBound, offsetBy: -70, limitedBy: js.startIndex) ?? js.startIndex
                        let b = js.index(r.upperBound, offsetBy: 110, limitedBy: js.endIndex) ?? js.endIndex
                        addLog("base.js[\(kw)] …\(js[a..<b].replacingOccurrences(of: "\n", with: " "))…")
                        start = r.upperBound; shown += 1
                    }
                }
            } else { addLog("base.js没读到") }
            // ⑤ 首页表单链接
            addLog("【5/7】首页表单链接扫描…")
            if let home = try? await c.rawGet("/") {
                addLog("首页 \(home.count)字节")
                func vals(_ pattern: String) -> [String] {
                    guard let re = try? NSRegularExpression(
                        pattern: pattern, options: .caseInsensitive) else { return [] }
                    let ns = home as NSString
                    return re.matches(in: home, range: NSRange(location: 0, length: ns.length))
                        .compactMap { m in
                            m.numberOfRanges > 1 &&
                            m.range(at: 1).location != NSNotFound
                                ? ns.substring(with: m.range(at: 1)) : nil
                        }
                }
                addLog("首页action：\(Array(Set(vals("action=[\"']([^\"']+)[\"']"))).sorted().joined(separator: "、"))")
                addLog("首页href：\(Array(Set(vals("href=[\"']([^\"']+)[\"']"))).sorted().prefix(40).joined(separator: "、"))")
                addLog("首页src：\(Array(Set(vals("src=[\"']([^\"']+)[\"']"))).sorted().joined(separator: "、"))")
                for kw in ["band","engineering","factory","debug","super","advanced","hidden"] {
                    addLog("首页含\(kw)：\(home.lowercased().components(separatedBy: kw).count - 1)处")
                }
            }
        } catch {
            addLog("后台部分失败：\(error.localizedDescription)，继续查端口")
        }
        // ⑥ 当前网关全部常用TCP端口，AT端口只读查询
        addLog("【6/7】当前网关\(ip)端口扫描…")
        var openPorts: [Int] = []
        for p in [80,23,2323,53,443,554,161,1900,5555,7547,8000,8080,8090,
                  8888,9000,10000,49152] {
            let s = ATSession()
            do {
                try await s.connect(host: ip, port: UInt16(p), timeout: 1.5)
                openPorts.append(p)
                addLog("端口\(p)：开")
                if [8090,23,2323].contains(p) {
                    if let r = try? await s.send("AT", timeout: 2) {
                        addLog("端口\(p) AT回应：\(r.prefix(200))")
                        if let r2 = try? await s.send("AT*BAND?", timeout: 3) {
                            addLog("端口\(p) AT*BAND?回应：\(r2.prefix(300))")
                            if let params = Self.parseBand(r2) {
                                atFound = "\(ip):\(p)"
                                currentParams = params
                                if originalBand.isEmpty {
                                    originalBand = params.map(String.init)
                                        .joined(separator: ",")
                                }
                                portText = String(p)
                            }
                        }
                    }
                }
            } catch { addLog("端口\(p)：关") }
            s.close()
        }
        addLog("开着的端口：\(openPorts.isEmpty ? "无" : openPorts.map(String.init).joined(separator: "、"))")
        // ⑦ 常见网关AT
        addLog("【7/7】常见网关AT扫描…")
        for g in ["192.168.0.1","192.168.1.1","192.168.8.1","192.168.100.1",
                  "192.168.31.1","10.0.0.1"] where g != ip {
            for p in [8090, 23] {
                let s = ATSession()
                do {
                    try await s.connect(host: g, port: UInt16(p), timeout: 1.2)
                    addLog("网关\(g):\(p)：开")
                    if let r = try? await s.send("AT*BAND?", timeout: 2),
                       let params = Self.parseBand(r) {
                        atFound = "\(g):\(p)"
                        currentParams = params
                        if originalBand.isEmpty {
                            originalBand = params.map(String.init).joined(separator: ",")
                        }
                        addLog("网关\(g):\(p)查到频段参数")
                    }
                } catch { addLog("网关\(g):\(p)：关") }
                s.close()
            }
        }
        // 结论
        addLog("===1.8全路结论===")
        addLog("AT通道：\(atFound.isEmpty ? "无" : atFound)")
        addLog("隐藏file：\(hiddenHit.isEmpty ? "无" : hiddenHit.joined(separator: "、"))")
        addLog("疑似可写频段字段：\(bandWriteHit.isEmpty ? "无" : bandWriteHit.joined(separator: "、"))")
        addLog("AT透传字段：\(atCmdField.map { "\($0.0).\($0.1)" } ?? "无")")
        addLog("base.js file值：\(writeFiles.isEmpty ? "无" : writeFiles.joined(separator: "、"))")
        if !atFound.isEmpty {
            status = "1.8查完：AT通道通了\(atFound)，下面直接锁频"
        } else if !bandWriteHit.isEmpty || atCmdField != nil {
            status = "1.8查完：有疑似入口，日志截图发我定版锁"
        } else {
            status = "1.8全路查完：WiFi侧无锁频入口，日志截图发我。剩下USB锁一次/问卖家super/桥接"
        }
        addLog(status)
    }

    // MARK: 1.9 重试：全站爬设置页JS + backfile只读 + init无害探针 + AT严判
    // 1.8只扫了base.js+首页，设置页自己的JS没扫；常见网关8090/23报"开"是假开
    // (连上但AT无回应)。1.9补：①BFS爬全站页/JS找method=set写入口与锁频关键词
    // ②backfile只读导出解析(不导入)③init1写无害标记回读后自动清空
    // (只证明能存/是否过滤AT字符，不证明会执行，绝不盲写AT*BAND)
    // ④AT严判：回应含*BAND八参数才算通。
    func probeV19() async {
        busy = true; defer { busy = false }
        status = "正在1.9重试探测…"
        addLog("===1.9重试开始：全站爬页/JS、backfile只读、init无害探针、AT严判===")
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        var writeFilesAll = Set<String>()
        var setContexts: [String] = []
        var keywordHits: [String] = []
        var visited: [String] = []
        var backfileHit = ""
        var initResult = "未测"
        var atFound = ""
        func masked(_ k: String, _ v: String) -> String {
            ["imei", "imsi", "iccid", "password", "passwd", "psk", "serial", "mac", "key"]
                .contains { k.lowercased().contains($0) } ? "***" : v
        }
        func vals(_ pattern: String, _ text: String) -> [String] {
            guard let re = try? NSRegularExpression(pattern: pattern,
                                                  options: .caseInsensitive) else { return [] }
            let ns = text as NSString
            return re.matches(in: text, range: NSRange(location: 0, length: ns.length))
                .compactMap { m in
                    m.numberOfRanges > 1 && m.range(at: 1).location != NSNotFound
                        ? ns.substring(with: m.range(at: 1)) : nil
                }
        }
        func normalize(_ raw: String) -> String? {
            var p = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let low0 = p.lowercased()
            if p.isEmpty || p.hasPrefix("#") || low0.hasPrefix("javascript:") ||
               low0.hasPrefix("mailto:") { return nil }
            if let r = p.range(of: "://") {
                let rest = String(p[r.upperBound...])
                guard rest.hasPrefix(ip) else { return nil }
                p = String(rest.dropFirst(ip.count))
                if p.isEmpty { p = "/" }
            }
            if let h = p.firstIndex(of: "#") { p = String(p[..<h]) }
            if !p.hasPrefix("/") { p = "/" + p }
            let low = p.lowercased()
            for bad in ["restart", "restore", "upgrade", "logout", "shutdown",
                        "reboot", "lock_cell_clear", "backfile", "xml_action"]
            where low.contains(bad) { return nil }
            for ext in [".png", ".jpg", ".jpeg", ".gif", ".css", ".ico",
                        ".woff", ".ttf", ".svg"] where low.contains(ext) { return nil }
            return p
        }
        let interest = ["band", "earfcn", "cell", "lock", "init", "network_param",
                        "prefer", "plmn", "cmd", "command", "engineer", "factory",
                        "debug", "telnet", "adb", "super", "manual", "choose",
                        "advance", "atcmd", "at_cmd", "acs", "tr069"]
        do {
            let kind = try await c.login()
            addLog("【1/5】后台登录成功，类型\(kind)，网关\(ip)")
            if let st = try? await c.get("status1") {
                let band = Self.xmlLeaves(st)
                    .first { $0.0.lowercased() == "band" }?.1 ?? "?"
                addLog("当前驻留band=\(band)")
            }
            var baseline: [String: String] = [:]
            var init1Before: String? = nil
            if let wan = try? await c.get("wan") {
                for (t, v) in Self.xmlLeaves(wan) {
                    if baseline[t] == nil { baseline[t] = v }
                    if t.lowercased() == "init1" { init1Before = v }
                    if t.lowercased() == "init2" { addLog("wan.init2=\(v)") }
                }
                addLog("wan字段\(baseline.count)个，init1=\(init1Before ?? "无此字段")")
            }
            // ② BFS爬全站设置页与JS（只读GET）
            addLog("【2/5】全站爬设置页与JS（只读，最多80个）…")
            var queue = ["/", "/js/base.js"]
            var seen = Set<String>()
            let keywords = ["method=set", "band_lock", "lock_band", "lock_cell",
                            "at_cmd", "AT*BAND", "net_advace", "wan_choose",
                            "app_fun", "super", "init1"]
            while !queue.isEmpty && visited.count < 80 {
                let path = queue.removeFirst()
                if seen.contains(path) { continue }
                seen.insert(path)
                guard let (code, body) = try? await c.rawGetStatus(path),
                      code == 200, body.count >= 20 else { continue }
                visited.append(path)
                var found: [String] = []
                found += vals("(?:href|src|action)=[\"']([^\"']+)[\"']", body)
                found += vals("[\"']([A-Za-z0-9_\\-/\\.]+\\.(?:html|htm|js|cgi))[\"']", body)
                for f in found {
                    if let n = normalize(f), !seen.contains(n) { queue.append(n) }
                }
                for v in vals("file=([A-Za-z0-9_\\-]+)", body) {
                    writeFilesAll.insert(v)
                }
                var start = body.startIndex
                while setContexts.count < 30,
                      let r = body.range(of: "method=set", range: start..<body.endIndex) {
                    let a = body.index(r.lowerBound, offsetBy: -80,
                                       limitedBy: body.startIndex) ?? body.startIndex
                    let b = body.index(r.upperBound, offsetBy: 120,
                                       limitedBy: body.endIndex) ?? body.endIndex
                    setContexts.append("\(path)：…\(body[a..<b].replacingOccurrences(of: "\n", with: " "))…")
                    start = r.upperBound
                }
                let lowBody = body.lowercased()
                for kw in keywords where lowBody.contains(kw.lowercased()) {
                    keywordHits.append("\(path)含\(kw)")
                }
            }
            addLog("爬到\(visited.count)个页/JS：\(visited.joined(separator: "、"))")
            addLog("全站file=值：\(writeFilesAll.isEmpty ? "无" : writeFilesAll.sorted().joined(separator: "、"))")
            addLog("全站method=set上下文\(setContexts.count)处")
            for s in setContexts { addLog("  \(s)") }
            addLog("锁频关键词命中：\(keywordHits.isEmpty ? "无" : keywordHits.prefix(40).joined(separator: "；"))")
            // ③ backfile只读导出解析（不导入、不改）
            addLog("【3/5】backfile只读导出解析（不导入不改）…")
            if let (code, body) = try? await c.rawGetStatus(
                "/xml_action.cgi?method=get&module=duster&file=backfile") {
                addLog("backfile：HTTP\(code) \(body.count)字节（内容可能含密码，不记原文）")
                if body.contains("<RGW>") {
                    let leaves = Self.xmlLeaves(body)
                    let show = leaves.filter { leaf in
                        interest.contains { leaf.0.lowercased().contains($0) }
                    }
                    addLog("backfile字段\(leaves.count)个，相关\(show.count)个")
                    for (t, v) in show.prefix(40) {
                        addLog("  backfile.\(t)=\(masked(t, v))")
                    }
                    if !show.isEmpty {
                        backfileHit = show.map { $0.0 }.joined(separator: "、")
                    }
                }
            } else { addLog("backfile请求失败") }
            // ④ init1无害探针：写标记→回读→自动清空复原
            addLog("【4/5】init1无害探针（写标记→回读→自动清空）…")
            let initReferenced = keywordHits.contains { $0.contains("init1") }
            addLog("全站页面/JS引用init1：\(initReferenced ? "有" : "无")")
            if let before = init1Before, before.isEmpty, initReferenced {
                @MainActor func setInit(_ val: String) async -> Bool {
                    let xml = "<RGW><wan><init1>\(val)</init1></wan></RGW>"
                    guard let resp = try? await c.set("wan", xml) else { return false }
                    addLog("init1写「\(val)」回应：\(Self.redact(resp).prefix(200))")
                    return true
                }
                @MainActor func readInit() async -> (String?, [String]) {
                    guard let wan = try? await c.get("wan") else { return (nil, []) }
                    var cur: String? = nil
                    var changed: [String] = []
                    for (t, v) in Self.xmlLeaves(wan) {
                        if t.lowercased() == "init1" { cur = v }
                        else if let base = baseline[t], base != v { changed.append(t) }
                    }
                    return (cur, changed)
                }
                if await setInit("PROBE123") {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    let (v1, ch1) = await readInit()
                    addLog("探针1回读init1=\(v1 ?? "读不到")，其他字段变化：\(ch1.isEmpty ? "无" : ch1.prefix(20).joined(separator: "、"))")
                    if v1 == "PROBE123" {
                        initResult = "标记能原样存（PROBE123）"
                        if await setInit("PROBE*1,2=3") {
                            try? await Task.sleep(nanoseconds: 2_000_000_000)
                            let (v2, _) = await readInit()
                            addLog("探针2回读init1=\(v2 ?? "读不到")")
                            initResult += (v2 == "PROBE*1,2=3"
                                ? "，AT字符*、逗号、=也不过滤"
                                : "，AT字符被改成\(v2 ?? "读不到")")
                        }
                    } else {
                        initResult = "标记没原样存，回读=\(v1 ?? "读不到")"
                    }
                } else { initResult = "写入请求失败" }
                _ = await setInit("")
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                let (vc, _) = await readInit()
                if vc == nil || vc!.isEmpty {
                    addLog("init1已清空复原")
                } else {
                    addLog("init1清空后仍=\(vc!)，再清一次")
                    _ = await setInit("")
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    let (vc2, _) = await readInit()
                    addLog("init1二次清空后=\(vc2 ?? "读不到")")
                    if !(vc2?.isEmpty ?? true) {
                        initResult += "；警告清空未确认，日志截图发我"
                    }
                }
            } else {
                initResult = init1Before == nil ? "init1字段不存在，不动它"
                    : (init1Before!.isEmpty
                        ? "全站无init1引用，像死字段，未写标记"
                        : "init1原本非空，不动它")
                addLog(initResult)
            }
        } catch {
            addLog("后台部分失败：\(error.localizedDescription)，继续查AT")
        }
        // ⑤ AT严判复查
        addLog("【5/5】AT严判复查（回*BAND八参数才算通）…")
        var gateways = [ip]
        for g in ["192.168.0.1", "192.168.1.1", "192.168.8.1"] where g != ip {
            gateways.append(g)
        }
        for g in gateways {
            for p in [8090, 23, 2323] {
                let s = ATSession()
                do {
                    try await s.connect(host: g, port: UInt16(p), timeout: 1.2)
                    if let r = try? await s.send("AT*BAND?", timeout: 2),
                       let params = Self.parseBand(r) {
                        atFound = "\(g):\(p)"
                        currentParams = params
                        if originalBand.isEmpty {
                            originalBand = params.map(String.init)
                                .joined(separator: ",")
                        }
                        addLog("\(g):\(p)真AT通，查到频段\(Self.decode(params).joined(separator: "、"))")
                    } else {
                        addLog("\(g):\(p)连上但AT无有效回应（假开，不算通）")
                    }
                } catch { addLog("\(g):\(p)：关") }
                s.close()
            }
        }
        addLog("===1.9结论===")
        addLog("全站写file：\(writeFilesAll.isEmpty ? "无" : writeFilesAll.sorted().joined(separator: "、"))")
        addLog("method=set：\(setContexts.count)处；关键词命中\(keywordHits.count)处")
        addLog("backfile相关字段：\(backfileHit.isEmpty ? "无" : backfileHit)")
        addLog("init探针：\(initResult)（只证明存/过滤，不证明执行AT）")
        addLog("AT通道：\(atFound.isEmpty ? "无" : atFound)")
        if !atFound.isEmpty {
            status = "1.9查完：AT通了\(atFound)，下面直接锁频"
        } else if !setContexts.isEmpty || !keywordHits.isEmpty || !backfileHit.isEmpty {
            status = "1.9查完：有新线索，日志截图发我定版"
        } else {
            status = "1.9查完仍无WiFi锁频入口，init探针结果看日志，截图发我"
        }
        addLog(status)
    }

    // 只在真找到空命令字段时，透传一条只读AT*BAND?查询
    func atPassthroughQuery() async {
        guard let (file, field) = atCmdField else {
            status = "还没找到AT透传字段，先点工程模式探测"
            return
        }
        busy = true; defer { busy = false }
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        do {
            _ = try await c.login()
            let xml = "<RGW><\(file)><\(field)>AT*BAND?</\(field)></\(file)></RGW>"
            addLog("透传写入 \(xml)")
            let resp = try await c.set(file, xml)
            addLog("透传回应：\(Self.redact(resp).prefix(400))")
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            let back = try await c.get(file)
            addLog("透传后读回：\(Self.redact(back).prefix(600))")
            if let p = Self.parseBand(back) ?? Self.parseBand(resp) {
                currentParams = p
                if originalBand.isEmpty {
                    originalBand = p.map(String.init).joined(separator: ",")
                }
                status = "透传查到频段：\(Self.decode(p).joined(separator: "、"))，可以锁了"
            } else {
                status = "透传已发但没读回频段，日志截图发我"
            }
            addLog(status)
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
    }

    // 只认两种明确格式：逗号频段表(如1,3,8) / 逐频段开关(band1=1)
    func xmlWritableField() -> (String, String)? {
        for (t, v) in xmlBandFields {
            let low = t.lowercased()
            guard low.contains("band") else { continue }
            let parts = v.split(separator: ",").map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            if parts.count >= 2, parts.allSatisfy({ Int($0) != nil }) {
                return (t, v)
            }
        }
        return nil
    }
    func xmlPerBandFields() -> [(String, String)] {
        xmlBandFields.filter { leaf in
            let low = leaf.0.lowercased()
            return low.contains("band") &&
                allBands.contains { low.contains($0.name.lowercased()) } &&
                (leaf.1 == "0" || leaf.1 == "1")
        }
    }

    func xmlApply(selectedBands: Set<String>, label: String) async {
        busy = true; defer { busy = false }
        let c = DusterClient(host: ip, user: adminUser, password: adminPass)
        do {
            _ = try await c.login()
            if let w = xmlWritableField() {
                let nums = selectedBands.map { String($0.dropFirst()) }
                    .sorted { (Int($0) ?? 0) < (Int($1) ?? 0) }
                let xml = "<RGW><wan><\(w.0)>\(nums.joined(separator: ","))</\(w.0)></wan></RGW>"
                addLog("xml写入 \(xml)")
                let resp = try await c.set("wan", xml)
                addLog("xml写入回应：\(Self.redact(resp).prefix(300))")
            } else if !xmlPerBandFields().isEmpty {
                var inner = ""
                for (t, _) in xmlPerBandFields() {
                    let on = allBands.contains {
                        t.lowercased().contains($0.name.lowercased()) &&
                        selectedBands.contains($0.name)
                    }
                    inner += "<\(t)>\(on ? 1 : 0)</\(t)>"
                }
                let xml = "<RGW><wan>\(inner)</wan></RGW>"
                addLog("xml写入 \(xml)")
                let resp = try await c.set("wan", xml)
                addLog("xml写入回应：\(Self.redact(resp).prefix(300))")
            } else {
                status = "没认出可写频段字段，不乱写。先点xml查询，日志截图发我"
                addLog(status); return
            }
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            let st = try await c.get("status1")
            let band = Self.xmlLeaves(st).first { $0.0.lowercased() == "band" }?.1 ?? "?"
            status = "\(label)已写入，复查当前band=\(band)。等1分钟测速，没生效截图日志"
            addLog(status)
        } catch {
            status = error.localizedDescription
            addLog(status)
        }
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
                    Text("版本1.9 构建9 · 连上随身WiFi就能锁，不用电脑")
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


                    GroupBox(label: Text("xml接口锁频（后台）")) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("后台账号")
                                TextField("admin", text: $m.adminUser)
                                    .textFieldStyle(.roundedBorder)
                                    .autocapitalization(.none)
                            }
                            HStack {
                                Text("后台密码")
                                SecureField("后台密码", text: $m.adminPass)
                                    .textFieldStyle(.roundedBorder)
                            }
                            Text("密码是随身WiFi后台登录密码（常在机身贴纸上，改过填改的）。先点xml查询读当前频段和wan字段，认出可写字段才能锁，认不出不乱写。")
                                .font(.caption).foregroundColor(.secondary)
                            HStack {
                                Button("xml查询频段") { Task { await m.xmlQuery() } }
                                    .buttonStyle(.borderedProminent).disabled(m.busy)
                                Button("xml锁自选频段") {
                                    let sel = m.selected
                                    confirm = ("xml锁定 \(sel.sorted().joined(separator: "、"))？", {
                                        Task { await m.xmlApply(selectedBands: sel, label: "xml锁频") }
                                    })
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(m.busy || !m.xmlReady || m.selected.isEmpty)
                            }
                            Button("xml只锁B3") {
                                confirm = ("xml只锁B3？", {
                                    Task { await m.xmlApply(selectedBands: ["B3"], label: "xml只锁B3") }
                                })
                            }
                            .buttonStyle(.bordered)
                            .disabled(m.busy || !m.xmlReady)
                        }
                    }


                    GroupBox(label: Text("工程模式AT透传")) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("你这台工程模式已开。先探测全部后台文件找AT透传字段，只读不改设备。")
                                .font(.caption).foregroundColor(.secondary)
                            Button("工程模式AT透传探测（只读）") {
                                Task { await m.probeEngineering() }
                            }
                            .buttonStyle(.borderedProminent).disabled(m.busy)
                            Button("engineering_info接口探测（只读）") {
                                Task { await m.probeEngineeringInfo() }
                            }
                            .buttonStyle(.borderedProminent).disabled(m.busy)
                            Button("1.7多路只读探测（json_正确地址+写侧）") {
                                Task { await m.probeV17() }
                            }
                            .buttonStyle(.borderedProminent).disabled(m.busy)
                            Button("1.8一键全路探测（一次查完，只读）") {
                                Task { await m.probeV18() }
                            }
                            .buttonStyle(.borderedProminent).disabled(m.busy)
                            Button("1.9重试探测（爬全站+init探针）") {
                                confirm = ("1.9重试？会往init1写无害标记再自动清空", {
                                    Task { await m.probeV19() }
                                })
                            }
                            .buttonStyle(.borderedProminent).disabled(m.busy)
                            Button("透传查询频段 AT*BAND?") {
                                Task { await m.atPassthroughQuery() }
                            }
                            .buttonStyle(.bordered)
                            .disabled(m.busy || m.atCmdField == nil)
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
            Text("操作后可能断网重扫几十秒，属正常。1.9的init探针会自动清空复原。")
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

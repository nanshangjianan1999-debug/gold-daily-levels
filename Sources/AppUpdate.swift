import SwiftUI
import Foundation
import UIKit

// App界面更新入口（照淑楠订单流 AppUpdate 搬入）：打开自动查云端
// 更新清单 gold-levels-update.json（gh-proxy/raw/workers 三地址全查
// 取构建号最大一份，历史版不弹直接跳最新），有新版自动弹提示，点
// 「下载更新」打开清单 ipaUrl 下载覆盖装，设置/历史点位保留。
// 自动查失败/没新版不打扰；点「检查更新」手动查才报结果。
struct GoldLevelsUpdateInfo {
    let build: Int
    let version: String
    let ipaUrl: URL
    let notes: String
}

struct GoldLevelsUpdateError: LocalizedError {
    let reason: String
    var errorDescription: String? { reason }
}

enum GoldLevelsUpdateChecker {
    // 161更新地址顺序：国内镜像gh-proxy第一（已实测返回新鲜清单），
    // 其余raw/workers/Pages/jsDelivr保留；全部地址都查、取最大版，
    // 查到旧清单(<=当前)不停，防某个地址连不上/缓存旧版挡住新版
    // 只查新鲜三地址取最大版，历史版不弹直接跳最新
    static let manifestURLs = [
        "https://gh-proxy.com/https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/gold-levels-update.json",
        "https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/gold-levels-update.json",
        "https://gold-levels.shunan.workers.dev/gold-levels-update.json",
    ]

    // 当前构建号读包内 CFBundleVersion（project.yml CURRENT_PROJECT_VERSION）
    static var currentBuild: Int {
        let raw = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return Int(raw.trimmingCharacters(in: .whitespaces)) ?? 13
    }
    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.12"
    }

    private static func intValue(_ v: Any?) -> Int? {
        if let n = v as? NSNumber { return n.intValue }
        if let s = v as? String {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if let i = Int(t) { return i }
            // "构建154"/"build 154" 这类带字串里抠数字
            let digits = t.filter { $0.isNumber }
            if !digits.isEmpty, t.count - digits.count <= 4 { return Int(digits) }
        }
        return nil
    }
    private static func stringValue(_ dict: [String: Any], _ keys: [String]) -> String {
        for k in keys {
            if let s = dict[k] as? String {
                let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { return t }
            }
            if let n = dict[k] as? NSNumber { return n.stringValue }
        }
        return ""
    }

    // 解析清单并判断是否比当前新；没新版/解析不了返回 nil（不误弹）
    static func parse(_ data: Data) -> GoldLevelsUpdateInfo? {
        guard let obj = try? JSONSerialization.jsonObject(with: data),
              var dict = obj as? [String: Any] else { return nil }
        // 兼容 {"update": {...}} / {"latest": {...}} 嵌套一层
        if dict["ipaUrl"] == nil && dict["ipa_url"] == nil && dict["downloadUrl"] == nil {
            for key in ["update", "latest", "data", "ios"] {
                if let inner = dict[key] as? [String: Any] { dict = inner; break }
            }
        }
        let urlText = stringValue(dict, ["ipaUrl", "ipa_url", "downloadUrl", "download_url", "url"])
        guard let url = URL(string: urlText),
              url.scheme == "https" || url.scheme == "http" else { return nil }
        var build = 0
        for k in ["build", "buildNumber", "latestBuild", "versionCode", "currentProjectVersion"] {
            if let b = intValue(dict[k]), b > 0 { build = b; break }
        }
        let version = stringValue(dict, ["version", "marketingVersion", "latestVersion", "versionName"])
        // 清单只给纯数字 version（如 "154"）时按构建号比
        if build == 0, let v = Int(version), v > 0 { build = v }
        let notes = stringValue(dict, ["notes", "note", "changelog", "message", "description", "title"])
        if build > 0 {
            guard build > currentBuild else { return nil }
        } else if !version.isEmpty {
            // 只给版本号时按点分数字逐段比，大于当前版才算新版
            let remote = version.split(separator: ".").map { Int($0.filter { $0.isNumber }) ?? 0 }
            let local = currentVersion.split(separator: ".").map { Int($0.filter { $0.isNumber }) ?? 0 }
            var newer = false
            for i in 0..<max(remote.count, local.count) {
                let r = i < remote.count ? remote[i] : 0
                let l = i < local.count ? local[i] : 0
                if r != l { newer = r > l; break }
            }
            guard newer else { return nil }
        } else {
            return nil // 没构建号没版本号无法判新旧，不误弹
        }
        return GoldLevelsUpdateInfo(build: build, version: version, ipaUrl: url, notes: notes)
    }

    // 清单是否能成功解析（有下载地址且有构建号/版本号）；没新版也算解析成功，
    // 但旧清单不停，仍查完其余地址取最大版，防旧缓存误报已是最新。
    private static func isValidManifest(_ data: Data) -> Bool {
        guard let obj = try? JSONSerialization.jsonObject(with: data),
              var dict = obj as? [String: Any] else { return false }
        if dict["ipaUrl"] == nil && dict["ipa_url"] == nil && dict["downloadUrl"] == nil {
            for key in ["update", "latest", "data", "ios"] {
                if let inner = dict[key] as? [String: Any] { dict = inner; break }
            }
        }
        let urlText = stringValue(dict, ["ipaUrl", "ipa_url", "downloadUrl", "download_url", "url"])
        guard let url = URL(string: urlText),
              url.scheme == "https" || url.scheme == "http" else { return false }
        for k in ["build", "buildNumber", "latestBuild", "versionCode", "currentProjectVersion"] {
            if let b = intValue(dict[k]), b > 0 { return true }
        }
        return !stringValue(dict, ["version", "marketingVersion", "latestVersion", "versionName"]).isEmpty
    }

    private static func shortReason(_ error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .timedOut: return "超时"
            case .notConnectedToInternet: return "没联网"
            case .cannotFindHost, .dnsLookupFailed: return "域名解析不了"
            case .cannotConnectToHost, .networkConnectionLost: return "连不上"
            case .secureConnectionFailed, .serverCertificateUntrusted: return "安全连接失败"
            default: return "网络错误\(urlError.code.rawValue)"
            }
        }
        return "网络错误"
    }

    private static func hostLabel(_ urlText: String) -> String {
        URL(string: urlText)?.host ?? "更新地址"
    }

    // 全部地址并行查完再定：取构建号最大的一份（同构建号优先靠前地址，
    // 即gh-proxy优先）；旧清单不停、单个地址失败不影响其余地址，
    // 有新版由checkForAppUpdate自动弹出；全部失败才报失败。
    static func fetch(completion: @escaping (Result<GoldLevelsUpdateInfo?, Error>) -> Void) {
        // 状态装盒子里、只在主队列改（每个回调都切回主队列），并行请求不会打架
        final class FetchState {
            var remaining: Int
            var candidates: [(index: Int, info: GoldLevelsUpdateInfo)] = []
            var reasons: [(index: Int, text: String)] = []
            var sawValid = false
            var finished = false
            init(remaining: Int) { self.remaining = remaining }
        }
        let state = FetchState(remaining: manifestURLs.count)
        func finishOne() {
            state.remaining -= 1
            guard state.remaining == 0, !state.finished else { return }
            state.finished = true
            if let best = state.candidates.max(by: { a, b in
                if a.info.build != b.info.build { return a.info.build < b.info.build }
                let av = a.info.version.split(separator: ".").map { Int($0.filter { $0.isNumber }) ?? 0 }
                let bv = b.info.version.split(separator: ".").map { Int($0.filter { $0.isNumber }) ?? 0 }
                for i in 0..<max(av.count, bv.count) {
                    let x = i < av.count ? av[i] : 0
                    let y = i < bv.count ? bv[i] : 0
                    if x != y { return x < y }
                }
                return a.index > b.index
            }) {
                completion(.success(best.info))
            } else if state.sawValid {
                completion(.success(nil))
            } else {
                let detail = state.reasons.isEmpty
                    ? "所有更新地址都连不上"
                    : state.reasons.sorted { $0.index < $1.index }.map { $0.text }.joined(separator: "；")
                completion(.failure(GoldLevelsUpdateError(reason: detail)))
            }
        }
        let stamp = Int(Date().timeIntervalSince1970)
        for (index, base) in manifestURLs.enumerated() {
            // gh-proxy用实测原址不加查询串；其余地址加时间戳防缓存旧清单
            let urlText = "\(base)?t=\(stamp)" //164全部加时间戳防旧清单
            guard let url = URL(string: urlText) else {
                state.reasons.append((index, "\(hostLabel(base))地址不对"))
                finishOne()
                continue
            }
            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 5)
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("ShunanGoldLevels/\(currentVersion) (iOS)", forHTTPHeaderField: "User-Agent")
            req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            URLSession.shared.dataTask(with: req) { data, response, error in
                DispatchQueue.main.async {
                    defer { finishOne() }
                    if let error {
                        state.reasons.append((index, "\(hostLabel(base))\(shortReason(error))"))
                        return
                    }
                    if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                        state.reasons.append((index, "\(hostLabel(base))返回\(http.statusCode)"))
                        return
                    }
                    guard let data, isValidManifest(data) else {
                        state.reasons.append((index, "\(hostLabel(base))清单解析不了"))
                        return
                    }
                    state.sawValid = true
                    // parse只认比当前新的；旧清单不入候选、也不停，继续等其余地址
                    if let info = parse(data) { state.candidates.append((index, info)) }
                }
            }.resume()
        }
    }
}

extension ContentView {
    // 打开自动查（静默）/点「检查更新」手动查（报结果）
    func checkForAppUpdate(manual: Bool) {
        if updateChecking { return }
        // 已查到新版时再点入口直接再弹提示，不重复请求
        if manual, updateInfo != nil { showUpdateAlert = true; return }
        updateChecking = true
        GoldLevelsUpdateChecker.fetch { result in
            updateChecking = false
            switch result {
            case .success(let info):
                if let info {
                    updateInfo = info
                    showUpdateAlert = true
                } else if manual {
                    updateMessage = "已是最新版（构建\(GoldLevelsUpdateChecker.currentBuild)），不用更新。"
                    showUpdateMessage = true
                }
            case .failure(let error):
                if manual {
                    updateMessage = "检查更新失败（\(error.localizedDescription)），网络恢复后再点「检查更新」试一次。"
                    showUpdateMessage = true
                }
                // 自动查失败不弹窗打扰看盘，下次打开再查
            }
        }
    }

    var updateAlertMessage: String {
        guard let info = updateInfo else { return "" }
        var lines: [String] = []
        var head = "新版"
        if !info.version.isEmpty { head += " \(info.version)" }
        if info.build > 0 { head += "（构建\(info.build)）" }
        head += "已发布，当前构建\(GoldLevelsUpdateChecker.currentBuild)。"
        lines.append(head)
        if !info.notes.isEmpty { lines.append(info.notes) }
        lines.append("点「下载更新」打开下载地址，下载后覆盖安装，设置和收纳都保留。")
        return lines.joined(separator: "\n")
    }
}

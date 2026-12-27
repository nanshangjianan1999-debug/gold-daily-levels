
import SwiftUI
import UIKit

// 真图资源：已生成写实图压缩嵌入包内 Resources/art，神像法器首页不再简笔画
private var realArtCache: [String: UIImage] = [:]
func realArtImage(_ name: String) -> UIImage? {
    if let img = realArtCache[name] { return img }
    var path = Bundle.main.path(forResource: name, ofType: "b64", inDirectory: "art")
    if path == nil { path = Bundle.main.path(forResource: name, ofType: "b64") }
    if path == nil, let res = Bundle.main.resourcePath {
        let direct = res + "/art/" + name + ".b64"
        if FileManager.default.fileExists(atPath: direct) { path = direct }
    }
    if path == nil, let res = Bundle.main.resourcePath,
       let en = FileManager.default.enumerator(atPath: res) {
        for case let f as String in en where f.hasSuffix("/" + name + ".b64") || f == name + ".b64" {
            path = res + "/" + f
            break
        }
    }
    guard let p = path, let text = try? String(contentsOfFile: p, encoding: .utf8),
          let data = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)),
          let img = UIImage(data: data) else { return nil }
    realArtCache[name] = img
    return img
}

struct RealArt: View {
    var name: String
    var label: String = ""
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                Color(red: 0.13, green: 0.07, blue: 0.03)
                if let img = realArtImage(name) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height).clipped()
                }
                if !label.isEmpty {
                    Text(label).font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.black.opacity(0.55)).cornerRadius(6).padding(.bottom, 6)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(red: 0.92, green: 0.68, blue: 0.24), lineWidth: 1.4))
        }
    }
}

func realHash(_ s: String) -> Int {
    var h = 5381
    for u in s.unicodeScalars { h = ((h << 5) &+ h) &+ Int(u.value) }
    return abs(h)
}

func godArtName(_ name: String, _ duty: String, _ category: String, _ seed: Int) -> String {
    let s = name + duty + category
    if s.contains("财") || s.contains("范蠡") { return "caishen" }
    if s.contains("关") || s.contains("岳飞") || s.contains("天王") { return "guandi" }
    if s.contains("观音") || s.contains("菩萨") || s.contains("妈祖") || s.contains("陈靖姑") { return "guanyin" }
    if s.contains("月老") || s.contains("姻缘") || s.contains("桃花") || s.contains("和合") { return "yuelao" }
    if s.contains("文昌") || s.contains("魁星") || s.contains("孔子") || s.contains("学") { return "wenchang" }
    if s.contains("钟馗") || s.contains("驱邪") || s.contains("护法") || s.contains("雷") || s.contains("地府") { return "zhongkui" }
    let all = ["caishen", "guandi", "guanyin", "yuelao", "wenchang", "zhongkui"]
    return all[(realHash(name) + abs(seed)) % all.count]
}

func faqiArtName(_ name: String, _ category: String, _ seed: Int) -> String {
    let s = name + category
    if s.contains("剑") || s.contains("斧") || s.contains("刀") { return "taomujian" }
    if s.contains("镜") || s.contains("八卦") || s.contains("罗盘") || s.contains("太极") { return "baguajing" }
    if s.contains("貔貅") || s.contains("麒麟") || s.contains("龙龟") || s.contains("狮") || s.contains("虎") || s.contains("兽") || s.contains("石敢当") || s.contains("泰山") { return "pixiu" }
    if s.contains("文昌") || s.contains("塔") || s.contains("笔") { return "wenchangta" }
    if s.contains("财") || s.contains("元宝") || s.contains("聚宝") || s.contains("摇钱") { return "zhaocai" }
    if s.contains("符") || s.contains("牌") || s.contains("令") || s.contains("印") { return "fu" + String((realHash(name) + abs(seed)) % 9 + 1) }
    let all = ["taomujian", "baguajing", "pixiu", "wenchangta", "zhaocai", "jinguang"]
    return all[(realHash(name) + abs(seed)) % all.count]
}

func moduleArtName(_ key: String) -> String {
    switch key {
    case "bazi": return "wenchang"
    case "daily": return "jinguang"
    case "huangli": return "fu2"
    case "sign": return "fu7"
    case "tarot": return "jingxin"
    case "astro": return "wulei"
    case "name": return "wenchangta"
    case "match": return "yuelao"
    case "fulu": return "fu1"
    case "faqi": return "taomujian"
    case "shushu": return "baguajing"
    case "feixing": return "baguajing"
    case "gods": return "caishen"
    case "offering": return "guandi"
    case "qingshen": return "zhongkui"
    case "dailyfu": return "fu4"
    case "muyu": return "guanyin"
    case "wish": return "yuelao"
    case "fashu": return "fashu"
    case "wulei": return "wulei"
    case "jinguang": return "jinguang"
    case "zhaocai": return "zhaocai"
    case "jingxin": return "jingxin"
    default: return "caishen"
    }
}

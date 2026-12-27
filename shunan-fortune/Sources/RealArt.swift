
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

// MARK: - 逐位独图：每位神、每种法器、每种法术按名字对号生成独一无二整页图，不共用
// 神像按神职长相冠式持物对号（元始天尊白须玉如意、汉钟离露肚芭蕉扇、关圣红脸长髯青龙刀、观音白衣净瓶），
// 香烟随机飘、红烛火苗摇曳、光圈缓转，全部动画；法器按器形独图；法术按类独图独动画。

struct ArtRng {
    var s: UInt64
    init(_ seed: String) { s = UInt64(realHash(seed)) &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> CGFloat {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((s >> 33) % 10000) / 10000
    }
    mutating func pick(_ n: Int) -> Int { Int(next() * CGFloat(n)) % n }
}

func artColor(_ h: CGFloat, _ s: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> Color {
    Color(hue: Double(h.truncatingRemainder(dividingBy: 1)), saturation: Double(s), brightness: Double(b), opacity: Double(a))
}

struct GodTraits {
    var female = false
    var face = Color(red: 0.96, green: 0.80, blue: 0.64)
    var beard = 0          // 0无 1白长须 2黑长髯 3虬髯 4白短须
    var crown = 0          // 0道髻 1官帽 2冕旒 3凤冠 4盔甲 5佛髻 6星冠 7巾帽
    var robeHue: CGFloat = 0.08
    var robeSat: CGFloat = 0.75
    var held = "如意"
    var belly = false
    var armor = false
    var haloHue: CGFloat = 0.12
}

func godTraits(_ name: String, _ duty: String, _ category: String, _ seed: Int) -> GodTraits {
    var t = GodTraits()
    var rng = ArtRng(name + category)
    t.robeHue = [0.02, 0.08, 0.13, 0.33, 0.55, 0.72, 0.83, 0.95][rng.pick(8)]
    t.haloHue = [0.10, 0.13, 0.55, 0.75][rng.pick(4)]
    let s = name + duty + category
    let females = ["观音","妈祖","王母","玄女","碧霞","斗姆","何仙姑","娘娘","陈靖姑","嫘祖","紫姑","孟婆","后土","女土","虚日","危月","室火","壁水","柳土","星日","张月","翼火","轸水","太阴"]
    for f in females where name.contains(f) { t.female = true }
    if category == "佛菩萨" || category == "罗汉" { t.crown = 5; t.robeHue = 0.10 }
    if category == "四大天王" || category == "护法神将" || category == "六十甲子太岁" { t.crown = 4; t.armor = true }
    if category == "星宿" { t.crown = 6; t.robeHue = 0.62 }
    if category == "地府神明" { t.crown = 1; t.robeHue = 0.72; t.face = Color(red: 0.82, green: 0.78, blue: 0.74) }
    if category == "财神" { t.crown = 1; t.robeHue = 0.02; t.held = "元宝" }
    if category == "八仙" { t.crown = 7 }
    // 逐位对号
    if name.contains("元始天尊") { t.beard = 1; t.robeHue = 0.13; t.robeSat = 0.35; t.held = "玉如意"; t.crown = 0 }
    else if name.contains("灵宝天尊") { t.beard = 1; t.robeHue = 0.55; t.held = "宝珠" }
    else if name.contains("道德天尊") || name.contains("太上老君") { t.beard = 1; t.robeHue = 0.08; t.robeSat = 0.4; t.held = "芭蕉扇" }
    else if name.contains("玉皇") { t.beard = 2; t.crown = 2; t.robeHue = 0.13; t.held = "玉圭" }
    else if name.contains("王母") { t.crown = 3; t.robeHue = 0.83; t.held = "蟠桃" }
    else if name.contains("玄女") { t.crown = 3; t.robeHue = 0.72; t.held = "宝剑" }
    else if name.contains("真武") { t.beard = 2; t.armor = true; t.crown = 7; t.robeHue = 0.60; t.held = "宝剑" }
    else if name.contains("雷祖") || name.contains("雷声") { t.beard = 3; t.face = Color(red: 0.45, green: 0.62, blue: 0.78); t.held = "雷锤"; t.robeHue = 0.58 }
    else if name.contains("文昌") || name.contains("文曲") { t.beard = 4; t.crown = 1; t.robeHue = 0.33; t.held = "毛笔" }
    else if name.contains("关圣") || name.contains("关羽") || name.contains("关元帅") || name.contains("伽蓝") {
        t.face = Color(red: 0.78, green: 0.28, blue: 0.16); t.beard = 2; t.robeHue = 0.35; t.armor = true; t.crown = 7; t.held = "青龙刀"
    }
    else if name.contains("赵公明") || name.contains("玄坛") { t.face = Color(red: 0.30, green: 0.22, blue: 0.18); t.beard = 3; t.held = "钢鞭"; t.robeHue = 0.02 }
    else if name.contains("比干") { t.beard = 4; t.crown = 1; t.held = "如意" }
    else if name.contains("范蠡") { t.beard = 4; t.held = "算盘" }
    else if name.contains("刘海") { t.held = "金蟾"; t.robeHue = 0.13 }
    else if name.contains("铁拐李") { t.beard = 3; t.held = "拐杖葫芦"; t.robeHue = 0.08; t.robeSat = 0.4 }
    else if name.contains("汉钟离") { t.beard = 3; t.belly = true; t.held = "芭蕉扇"; t.robeHue = 0.02; t.crown = 7 }
    else if name.contains("张果老") { t.beard = 1; t.held = "鱼鼓"; t.robeHue = 0.55 }
    else if name.contains("吕洞宾") || name.contains("吕祖") { t.beard = 4; t.held = "宝剑"; t.robeHue = 0.58 }
    else if name.contains("何仙姑") { t.female = true; t.crown = 3; t.held = "莲花"; t.robeHue = 0.92 }
    else if name.contains("蓝采和") { t.held = "花篮"; t.robeHue = 0.55 }
    else if name.contains("韩湘子") { t.held = "玉箫"; t.robeHue = 0.35 }
    else if name.contains("曹国舅") { t.crown = 1; t.held = "玉板"; t.robeHue = 0.02 }
    else if name.contains("土地公") { t.beard = 1; t.crown = 7; t.held = "拐杖"; t.robeHue = 0.08 }
    else if name.contains("土地婆") { t.female = true; t.beard = 0; t.crown = 7; t.held = "拐杖" }
    else if name.contains("城隍") { t.beard = 4; t.crown = 1; t.robeHue = 0.72; t.held = "玉圭" }
    else if name.contains("灶君") { t.beard = 4; t.crown = 7; t.held = "奏折" }
    else if name.contains("门神") { t.beard = 3; t.armor = true; t.crown = 4; t.held = "宝剑" }
    else if name.contains("钟馗") { t.face = Color(red: 0.55, green: 0.30, blue: 0.20); t.beard = 3; t.crown = 7; t.robeHue = 0.02; t.held = "宝剑" }
    else if name.contains("月老") { t.beard = 1; t.robeHue = 0.95; t.held = "红线" }
    else if name.contains("魁星") { t.face = Color(red: 0.40, green: 0.55, blue: 0.70); t.held = "毛笔" }
    else if name.contains("妈祖") || name.contains("天后") { t.female = true; t.crown = 2; t.robeHue = 0.02; t.held = "玉圭" }
    else if name.contains("陈靖姑") || name.contains("临水") { t.female = true; t.crown = 3; t.held = "宝剑"; t.robeHue = 0.35 }
    else if name.contains("龙王") || name.contains("河伯") { t.beard = 2; t.crown = 4; t.robeHue = 0.55; t.held = "宝珠" }
    else if name.contains("观音") { t.female = true; t.crown = 3; t.robeHue = 0.13; t.robeSat = 0.25; t.held = "净瓶" }
    else if name.contains("地藏") { t.crown = 5; t.held = "锡杖"; t.robeHue = 0.02 }
    else if name.contains("文殊") { t.crown = 5; t.held = "宝剑"; t.robeHue = 0.08 }
    else if name.contains("普贤") { t.crown = 5; t.held = "莲花" }
    else if name.contains("弥勒") { t.crown = 5; t.belly = true; t.held = "布袋"; t.robeHue = 0.10 }
    else if name.contains("韦陀") { t.armor = true; t.crown = 4; t.held = "金刚杵" }
    else if name.contains("不动明王") { t.face = Color(red: 0.45, green: 0.55, blue: 0.85); t.beard = 3; t.held = "宝剑" }
    else if name.contains("药王") || name.contains("孙思邈") { t.beard = 1; t.held = "药葫芦" }
    else if name.contains("华佗") || name.contains("保生") || name.contains("吴夲") { t.beard = 4; t.held = "药葫芦" }
    else if name.contains("鲁班") { t.beard = 4; t.held = "墨斗" }
    else if name.contains("孔子") || name.contains("孟子") || name.contains("朱熹") { t.beard = 1; t.crown = 7; t.robeHue = 0.08; t.robeSat = 0.35; t.held = "书卷" }
    else if name.contains("岳飞") { t.armor = true; t.crown = 4; t.held = "长枪"; t.robeHue = 0.02 }
    else if name.contains("包公") || name.contains("包拯") { t.face = Color(red: 0.25, green: 0.20, blue: 0.18); t.beard = 2; t.crown = 1; t.robeHue = 0.72 }
    else if name.contains("张道陵") || name.contains("天师") { t.beard = 2; t.held = "法印" }
    else if name.contains("王灵官") { t.face = Color(red: 0.78, green: 0.30, blue: 0.18); t.beard = 3; t.armor = true; t.held = "钢鞭" }
    else if name.contains("阎罗") || name.contains("秦广") || name.contains("楚江") || name.contains("宋帝") || name.contains("五官王") || name.contains("卞城") || name.contains("泰山王") || name.contains("都市王") || name.contains("平等王") || name.contains("转轮") {
        t.beard = 2; t.crown = 1; t.robeHue = 0.72; t.held = "生死簿"
    }
    else if name.contains("黑无常") { t.face = Color(red: 0.20, green: 0.18, blue: 0.20); t.crown = 7; t.held = "锁链" }
    else if name.contains("白无常") { t.face = Color(red: 0.97, green: 0.95, blue: 0.90); t.crown = 7; t.robeHue = 0.13; t.robeSat = 0.2; t.held = "哭丧棒" }
    else if name.contains("孟婆") { t.female = true; t.crown = 7; t.held = "汤碗" }
    else if s.contains("财") { t.held = "元宝" }
    else if s.contains("文") || s.contains("学") { t.held = "书卷" }
    else if s.contains("星") { t.held = "星斗牌" }
    if t.female { t.beard = 0; if t.crown == 0 { t.crown = 3 } }
    if seed != 0 { t.robeHue = (t.robeHue + CGFloat(seed % 5) * 0.04).truncatingRemainder(dividingBy: 1) }
    return t
}

func drawIncenseAndCandles(_ ctx: GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ t: Double, _ seedText: String) {
    let cx = w / 2
    let tableY = h * 0.80
    // 供桌
    ctx.fill(Path(CGRect(x: w * 0.06, y: tableY, width: w * 0.88, height: h * 0.035)),
             with: .linearGradient(Gradient(colors: [Color(red: 0.55, green: 0.16, blue: 0.08), Color(red: 0.35, green: 0.08, blue: 0.04)]),
                                   startPoint: CGPoint(x: 0, y: tableY), endPoint: CGPoint(x: 0, y: tableY + h * 0.035)))
    ctx.fill(Path(CGRect(x: w * 0.10, y: tableY + h * 0.035, width: w * 0.80, height: h * 0.13)),
             with: .color(Color(red: 0.30, green: 0.10, blue: 0.05)))
    for i in 0..<7 {
        let x = w * (0.16 + 0.11 * CGFloat(i))
        ctx.stroke(Path(ellipseIn: CGRect(x: x, y: tableY + h * 0.07, width: w * 0.07, height: h * 0.035)),
                   with: .color(Color(red: 0.92, green: 0.68, blue: 0.24).opacity(0.7)), lineWidth: 1.4)
    }
    // 香炉
    let burnerY = tableY - h * 0.045
    ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.13, y: burnerY, width: w * 0.26, height: h * 0.055)),
             with: .linearGradient(Gradient(colors: [Color(red: 0.85, green: 0.62, blue: 0.28), Color(red: 0.45, green: 0.30, blue: 0.12)]),
                                   startPoint: CGPoint(x: cx - w * 0.13, y: burnerY), endPoint: CGPoint(x: cx + w * 0.13, y: burnerY + h * 0.055)))
    ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.10, y: burnerY - h * 0.012, width: w * 0.20, height: h * 0.022)),
             with: .color(Color(red: 0.25, green: 0.16, blue: 0.08)))
    // 三炷香加青烟动画（随机飘）
    var rng = ArtRng(seedText + "香")
    for k in 0..<3 {
        let bx = cx + CGFloat(k - 1) * w * 0.045
        let topY = burnerY - h * (0.10 + 0.02 * rng.next())
        var stick = Path(); stick.move(to: CGPoint(x: bx, y: burnerY)); stick.addLine(to: CGPoint(x: bx, y: topY))
        ctx.stroke(stick, with: .color(Color(red: 0.72, green: 0.22, blue: 0.10)), lineWidth: 3)
        let flick = 0.75 + 0.25 * sin(t * 9 + Double(k) * 2.1)
        ctx.fill(Path(ellipseIn: CGRect(x: bx - 3, y: topY - 5, width: 6, height: 8)),
                 with: .color(Color(red: 1, green: 0.55, blue: 0.15).opacity(flick)))
        // 青烟袅袅：多段曲线随时间摆动
        for layer in 0..<3 {
            var smoke = Path(); smoke.move(to: CGPoint(x: bx, y: topY - 4))
            let phase = t * (0.9 + 0.25 * Double(layer)) + Double(k) * 2.4 + Double(layer)
            for stepI in 1...8 {
                let p = CGFloat(stepI) / 8
                let sway = CGFloat(sin(phase + Double(p) * 5.2)) * w * 0.05 * p
                smoke.addLine(to: CGPoint(x: bx + sway + CGFloat(layer - 1) * 3, y: topY - 4 - h * 0.30 * p))
            }
            ctx.stroke(smoke, with: .color(Color.white.opacity(0.34 - 0.08 * Double(layer))),
                       style: StrokeStyle(lineWidth: 5 - CGFloat(layer), lineCap: .round))
        }
    }
    // 红烛火苗摇曳
    for side in [-1.0, 1.0] {
        let x = cx + CGFloat(side) * w * 0.34
        ctx.fill(Path(CGRect(x: x - w * 0.028, y: tableY - h * 0.13, width: w * 0.056, height: h * 0.13)),
                 with: .linearGradient(Gradient(colors: [Color(red: 0.92, green: 0.18, blue: 0.10), Color(red: 0.62, green: 0.06, blue: 0.04)]),
                                       startPoint: CGPoint(x: x, y: tableY - h * 0.13), endPoint: CGPoint(x: x, y: tableY)))
        ctx.draw(Text("福").font(.system(size: w * 0.035, weight: .bold)).foregroundColor(Color(red: 1, green: 0.85, blue: 0.35)),
                 at: CGPoint(x: x, y: tableY - h * 0.065))
        let sway = CGFloat(sin(t * 7 + side * 3)) * 4
        let fh = h * 0.045 * CGFloat(1 + 0.18 * sin(t * 11 + side))
        var flame = Path()
        flame.move(to: CGPoint(x: x, y: tableY - h * 0.13 - fh))
        flame.addCurve(to: CGPoint(x: x - 7, y: tableY - h * 0.13),
                       control1: CGPoint(x: x + sway, y: tableY - h * 0.13 - fh * 0.6),
                       control2: CGPoint(x: x - 8, y: tableY - h * 0.13 - fh * 0.3))
        flame.addCurve(to: CGPoint(x: x, y: tableY - h * 0.13 - fh),
                       control1: CGPoint(x: x + 8, y: tableY - h * 0.13 - fh * 0.3),
                       control2: CGPoint(x: x + sway, y: tableY - h * 0.13 - fh * 0.6))
        ctx.fill(flame, with: .color(Color(red: 1, green: 0.72, blue: 0.20).opacity(0.95)))
        ctx.fill(Path(ellipseIn: CGRect(x: x - 16, y: tableY - h * 0.13 - fh - 8, width: 32, height: 32)),
                 with: .color(Color(red: 1, green: 0.80, blue: 0.35).opacity(0.18 + 0.06 * sin(t * 8))))
    }
    // 供果元宝
    var frng = ArtRng(seedText + "果")
    let fruitCols = [Color.red, Color.orange, Color(red: 0.95, green: 0.75, blue: 0.25), Color(red: 0.65, green: 0.15, blue: 0.45)]
    for side in [-1.0, 1.0] {
        let px = cx + CGFloat(side) * w * 0.20
        ctx.fill(Path(ellipseIn: CGRect(x: px - w * 0.075, y: tableY - h * 0.018, width: w * 0.15, height: h * 0.022)),
                 with: .color(Color(red: 0.85, green: 0.68, blue: 0.30)))
        for i in 0..<5 {
            let fx = px + (frng.next() - 0.5) * w * 0.09
            let fy = tableY - h * 0.045 - frng.next() * h * 0.02
            ctx.fill(Path(ellipseIn: CGRect(x: fx - 11, y: fy - 11, width: 22, height: 22)),
                     with: .color(fruitCols[(i + (side > 0 ? 1 : 0)) % fruitCols.count]))
        }
    }
}

func drawHeldItem(_ ctx: GraphicsContext, _ held: String, _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ t: Double) {
    let gold = Color(red: 0.95, green: 0.75, blue: 0.28)
    func line(_ a: CGPoint, _ b: CGPoint, _ c: Color, _ lw: CGFloat) {
        var p = Path(); p.move(to: a); p.addLine(to: b)
        ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: lw, lineCap: .round))
    }
    switch held {
    case "宝剑", "青龙刀", "长枪":
        line(CGPoint(x: x, y: y), CGPoint(x: x + u * 0.9, y: y - u * 1.5), Color(red: 0.85, green: 0.90, blue: 0.95), u * 0.14)
        line(CGPoint(x: x - u * 0.18, y: y + u * 0.1), CGPoint(x: x + u * 0.18, y: y - u * 0.1), gold, u * 0.12)
        ctx.fill(Path(ellipseIn: CGRect(x: x + u * 0.82, y: y - u * 1.62, width: u * 0.22, height: u * 0.22)), with: .color(.red))
    case "芭蕉扇":
        var fan = Path(); fan.move(to: CGPoint(x: x, y: y))
        fan.addCurve(to: CGPoint(x: x + u * 0.2, y: y - u * 1.5), control1: CGPoint(x: x - u * 0.8, y: y - u * 0.7), control2: CGPoint(x: x - u * 0.5, y: y - u * 1.4))
        fan.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: x + u * 0.8, y: y - u * 1.2), control2: CGPoint(x: x + u * 0.5, y: y - u * 0.5))
        ctx.fill(fan, with: .color(Color(red: 0.35, green: 0.72, blue: 0.35)))
        line(CGPoint(x: x, y: y), CGPoint(x: x + u * 0.1, y: y - u * 1.35), Color(red: 0.16, green: 0.45, blue: 0.16), 2.5)
    case "元宝", "蟠桃", "宝珠":
        ctx.fill(Path(ellipseIn: CGRect(x: x - u * 0.45, y: y - u * 0.55, width: u * 0.9, height: u * 0.62)),
                 with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.88, blue: 0.40), gold]),
                                       startPoint: CGPoint(x: x, y: y - u * 0.55), endPoint: CGPoint(x: x, y: y)))
        ctx.fill(Path(ellipseIn: CGRect(x: x - u * 0.2, y: y - u * 0.78, width: u * 0.4, height: u * 0.34)), with: .color(Color(red: 1, green: 0.92, blue: 0.55)))
    case "净瓶", "药葫芦", "拐杖葫芦":
        ctx.fill(Path(ellipseIn: CGRect(x: x - u * 0.34, y: y - u * 0.62, width: u * 0.68, height: u * 0.72)), with: .color(Color(red: 0.92, green: 0.95, blue: 0.97)))
        ctx.fill(Path(CGRect(x: x - u * 0.13, y: y - u * 1.0, width: u * 0.26, height: u * 0.42)), with: .color(Color(red: 0.82, green: 0.88, blue: 0.92)))
        line(CGPoint(x: x, y: y - u * 1.0), CGPoint(x: x + u * 0.35, y: y - u * 1.55), Color(red: 0.30, green: 0.65, blue: 0.30), 3)
        ctx.fill(Path(ellipseIn: CGRect(x: x + u * 0.22, y: y - u * 1.72, width: u * 0.34, height: u * 0.24)), with: .color(Color(red: 0.45, green: 0.80, blue: 0.40)))
        if held == "拐杖葫芦" { line(CGPoint(x: x - u * 0.7, y: y + u * 1.2), CGPoint(x: x - u * 0.55, y: y - u * 1.3), Color(red: 0.45, green: 0.28, blue: 0.12), u * 0.13) }
    case "莲花":
        for i in -2...2 {
            var petal = Path(); petal.move(to: CGPoint(x: x, y: y))
            petal.addCurve(to: CGPoint(x: x + CGFloat(i) * u * 0.34, y: y - u * 0.95),
                           control1: CGPoint(x: x + CGFloat(i) * u * 0.42 - u * 0.2, y: y - u * 0.45),
                           control2: CGPoint(x: x + CGFloat(i) * u * 0.34, y: y - u * 0.8))
            petal.addCurve(to: CGPoint(x: x, y: y),
                           control1: CGPoint(x: x + CGFloat(i) * u * 0.34 + u * 0.18, y: y - u * 0.55),
                           control2: CGPoint(x: x + u * 0.12, y: y - u * 0.3))
            ctx.fill(petal, with: .color(Color(red: 0.98, green: 0.62, blue: 0.78).opacity(0.92)))
        }
    case "红线":
        var p = Path(); p.move(to: CGPoint(x: x - u * 0.8, y: y - u * 0.6))
        p.addCurve(to: CGPoint(x: x + u * 0.85, y: y - u * 0.9),
                   control1: CGPoint(x: x - u * 0.2, y: y + u * 0.5), control2: CGPoint(x: x + u * 0.3, y: y - u * 1.7))
        ctx.stroke(p, with: .color(.red), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        ctx.fill(Path(ellipseIn: CGRect(x: x + u * 0.72, y: y - u * 1.05, width: u * 0.3, height: u * 0.3)), with: .color(.red))
    case "毛笔":
        line(CGPoint(x: x, y: y), CGPoint(x: x + u * 0.55, y: y - u * 1.35), Color(red: 0.45, green: 0.25, blue: 0.10), u * 0.15)
        var tip = Path(); tip.move(to: CGPoint(x: x + u * 0.55, y: y - u * 1.35))
        tip.addLine(to: CGPoint(x: x + u * 0.42, y: y - u * 1.75)); tip.addLine(to: CGPoint(x: x + u * 0.72, y: y - u * 1.62)); tip.closeSubpath()
        ctx.fill(tip, with: .color(Color(red: 0.12, green: 0.10, blue: 0.10)))
    case "书卷", "奏折", "生死簿":
        ctx.fill(Path(CGRect(x: x - u * 0.42, y: y - u * 1.05, width: u * 0.84, height: u * 1.05)),
                 with: .color(Color(red: 0.97, green: 0.92, blue: 0.78)))
        ctx.stroke(Path(CGRect(x: x - u * 0.42, y: y - u * 1.05, width: u * 0.84, height: u * 1.05)), with: .color(gold), lineWidth: 2.5)
        for i in 0..<4 {
            line(CGPoint(x: x - u * 0.28, y: y - u * (0.85 - 0.2 * CGFloat(i))),
                 CGPoint(x: x + u * 0.28, y: y - u * (0.85 - 0.2 * CGFloat(i))), Color(red: 0.35, green: 0.25, blue: 0.15), 2)
        }
    case "玉箫":
        line(CGPoint(x: x - u * 0.5, y: y - u * 0.5), CGPoint(x: x + u * 0.7, y: y - u * 1.1), Color(red: 0.80, green: 0.88, blue: 0.78), u * 0.16)
    case "花篮":
        ctx.fill(Path(CGRect(x: x - u * 0.45, y: y - u * 0.55, width: u * 0.9, height: u * 0.62)), with: .color(Color(red: 0.72, green: 0.50, blue: 0.24)))
        for i in 0..<6 {
            let fx = x + CGFloat(i % 3 - 1) * u * 0.32
            let fy = y - u * (0.72 + 0.22 * CGFloat(i / 3))
            ctx.fill(Path(ellipseIn: CGRect(x: fx - u * 0.16, y: fy - u * 0.16, width: u * 0.32, height: u * 0.32)),
                     with: .color([Color.red, Color.pink, Color.orange][i % 3]))
        }
    case "鱼鼓":
        ctx.fill(Path(CGRect(x: x - u * 0.3, y: y - u * 1.25, width: u * 0.6, height: u * 1.25)), with: .color(Color(red: 0.85, green: 0.72, blue: 0.45)))
        line(CGPoint(x: x + u * 0.45, y: y - u * 0.2), CGPoint(x: x + u * 0.75, y: y - u * 1.1), Color(red: 0.45, green: 0.28, blue: 0.12), 3)
    case "钢鞭", "金刚杵", "锡杖", "哭丧棒", "锁链":
        line(CGPoint(x: x, y: y + u * 0.7), CGPoint(x: x + u * 0.25, y: y - u * 1.45), gold, u * 0.16)
        ctx.fill(Path(ellipseIn: CGRect(x: x + u * 0.08, y: y - u * 1.72, width: u * 0.36, height: u * 0.36)), with: .color(gold))
    case "雷锤":
        line(CGPoint(x: x, y: y), CGPoint(x: x + u * 0.6, y: y - u * 1.1), Color(red: 0.45, green: 0.28, blue: 0.12), u * 0.14)
        ctx.fill(Path(CGRect(x: x + u * 0.3, y: y - u * 1.55, width: u * 0.75, height: u * 0.45)), with: .color(Color(red: 0.55, green: 0.60, blue: 0.68)))
        var bolt = Path(); bolt.move(to: CGPoint(x: x + u * 0.65, y: y - u * 1.55))
        bolt.addLine(to: CGPoint(x: x + u * 0.45, y: y - u * 2.0)); bolt.addLine(to: CGPoint(x: x + u * 0.75, y: y - u * 2.02))
        bolt.addLine(to: CGPoint(x: x + u * 0.55, y: y - u * 2.45))
        ctx.stroke(bolt, with: .color(Color(red: 0.75, green: 0.88, blue: 1).opacity(0.85 + 0.15 * sin(t * 13))), lineWidth: 3.5)
    case "拐杖":
        line(CGPoint(x: x, y: y + u * 1.25), CGPoint(x: x, y: y - u * 1.25), Color(red: 0.45, green: 0.28, blue: 0.12), u * 0.14)
        ctx.stroke(Path { p in p.addArc(center: CGPoint(x: x + u * 0.2, y: y - u * 1.25), radius: u * 0.2, startAngle: Angle(degrees: 180.0), endAngle: Angle(degrees: -60.0), clockwise: false) },
                   with: .color(Color(red: 0.45, green: 0.28, blue: 0.12)), lineWidth: u * 0.13)
    default: // 玉如意/如意/玉圭/法印/墨斗/算盘/金蟾/布袋/汤碗/玉板/星斗牌
        var p = Path(); p.move(to: CGPoint(x: x, y: y + u * 0.55))
        p.addCurve(to: CGPoint(x: x + u * 0.15, y: y - u * 0.75),
                   control1: CGPoint(x: x - u * 0.25, y: y - u * 0.1), control2: CGPoint(x: x - u * 0.1, y: y - u * 0.55))
        ctx.stroke(p, with: .color(Color(red: 0.75, green: 0.90, blue: 0.78)), style: StrokeStyle(lineWidth: u * 0.17, lineCap: .round))
        ctx.fill(Path(ellipseIn: CGRect(x: x - u * 0.18, y: y - u * 1.28, width: u * 0.66, height: u * 0.58)),
                 with: .color(Color(red: 0.82, green: 0.95, blue: 0.85)))
        ctx.stroke(Path(ellipseIn: CGRect(x: x - u * 0.18, y: y - u * 1.28, width: u * 0.66, height: u * 0.58)), with: .color(gold), lineWidth: 2.5)
    }
}

struct UniqueGodArt: View {
    var name: String
    var duty: String
    var category: String
    var seed: Int = 0
    var animated: Bool = true
    var body: some View {
        if animated {
            TimelineView(.animation) { tl in
                Canvas { ctx, size in drawGod(ctx, size, tl.date.timeIntervalSinceReferenceDate) }
            }
        } else {
            Canvas { ctx, size in drawGod(ctx, size, 0) }
        }
    }
    func drawGod(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
        let w = size.width, h = size.height, cx = w / 2
        let tr = godTraits(name, duty, category, seed)
        var rng = ArtRng(name + category + String(seed))
        // 庙宇背景：每位色调不同
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .linearGradient(Gradient(colors: [artColor(tr.robeHue, 0.55, 0.22), Color(red: 0.16, green: 0.07, blue: 0.03), Color(red: 0.08, green: 0.04, blue: 0.02)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // 柱子灯笼
        for side in [-1.0, 1.0] {
            let px = cx + CGFloat(side) * w * 0.44
            ctx.fill(Path(CGRect(x: px - w * 0.035, y: 0, width: w * 0.07, height: h)),
                     with: .color(Color(red: 0.45, green: 0.10, blue: 0.06)))
            let sway = CGFloat(sin(t * 1.4 + side * 2)) * 5
            let lx = px + sway, ly = h * 0.13
            var rope = Path(); rope.move(to: CGPoint(x: px, y: 0)); rope.addLine(to: CGPoint(x: lx, y: ly - h * 0.045))
            ctx.stroke(rope, with: .color(Color(red: 0.92, green: 0.68, blue: 0.24)), lineWidth: 2)
            ctx.fill(Path(ellipseIn: CGRect(x: lx - w * 0.055, y: ly - h * 0.045, width: w * 0.11, height: h * 0.09)),
                     with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.55, blue: 0.25), Color(red: 0.80, green: 0.12, blue: 0.06)]),
                                           center: CGPoint(x: lx, y: ly), startRadius: 2, endRadius: w * 0.07))
            ctx.draw(Text("福").font(.system(size: w * 0.04, weight: .bold)).foregroundColor(Color(red: 1, green: 0.88, blue: 0.45)),
                     at: CGPoint(x: lx, y: ly))
        }
        // 对联：神名竖排
        let chars = Array(name)
        for side in [-1.0, 1.0] {
            let px = cx + CGFloat(side) * w * 0.365
            ctx.fill(Path(CGRect(x: px - w * 0.032, y: h * 0.24, width: w * 0.064, height: h * 0.42)),
                     with: .color(Color(red: 0.62, green: 0.08, blue: 0.05)))
            ctx.stroke(Path(CGRect(x: px - w * 0.032, y: h * 0.24, width: w * 0.064, height: h * 0.42)),
                       with: .color(Color(red: 0.92, green: 0.68, blue: 0.24)), lineWidth: 1.5)
            let show = Array(chars.prefix(6))
            for (i, ch) in show.enumerated() {
                ctx.draw(Text(String(ch)).font(.system(size: w * 0.038, weight: .bold)).foregroundColor(Color(red: 1, green: 0.88, blue: 0.45)),
                         at: CGPoint(x: px, y: h * 0.285 + CGFloat(i) * h * 0.062))
            }
        }
        // 光圈缓转
        let haloC = CGPoint(x: cx, y: h * 0.34)
        let haloR = min(w, h) * 0.30
        ctx.fill(Path(ellipseIn: CGRect(x: haloC.x - haloR, y: haloC.y - haloR, width: haloR * 2, height: haloR * 2)),
                 with: .radialGradient(Gradient(colors: [artColor(tr.haloHue, 0.75, 0.95, 0.85), artColor(tr.haloHue, 0.85, 0.55, 0.25), .clear]),
                                       center: haloC, startRadius: 4, endRadius: haloR))
        for i in 0..<36 {
            let a = Double(i) / 36 * 2 * Double.pi + t * 0.12
            let r1 = haloR * 0.86, r2 = haloR * (i % 3 == 0 ? 1.04 : 0.96)
            var p = Path()
            p.move(to: CGPoint(x: haloC.x + CGFloat(cos(a)) * r1, y: haloC.y + CGFloat(sin(a)) * r1))
            p.addLine(to: CGPoint(x: haloC.x + CGFloat(cos(a)) * r2, y: haloC.y + CGFloat(sin(a)) * r2))
            ctx.stroke(p, with: .color(artColor(tr.haloHue, 0.8, 0.95, 0.75)), lineWidth: i % 3 == 0 ? 3 : 1.6)
        }
        ctx.stroke(Path(ellipseIn: CGRect(x: haloC.x - haloR * 0.84, y: haloC.y - haloR * 0.84, width: haloR * 1.68, height: haloR * 1.68)),
                   with: .color(Color(red: 0.95, green: 0.75, blue: 0.28).opacity(0.9)), lineWidth: 3)
        // 祥云
        for i in 0..<6 {
            let cloudX = w * (0.14 + 0.72 * rng.next()) + CGFloat(sin(t * 0.5 + Double(i))) * 6
            let cloudY = h * (0.10 + 0.55 * rng.next())
            for k in 0..<3 {
                ctx.fill(Path(ellipseIn: CGRect(x: cloudX + CGFloat(k) * w * 0.045 - w * 0.05, y: cloudY - CGFloat(k % 2) * 6,
                                                width: w * 0.11, height: h * 0.028)),
                         with: .color(Color.white.opacity(0.10)))
            }
        }
        // 神像身形
        let headR = min(w, h) * 0.105
        let headC = CGPoint(x: cx, y: h * 0.30)
        let robe = artColor(tr.robeHue, tr.robeSat, 0.72)
        let robeDark = artColor(tr.robeHue, min(1, tr.robeSat + 0.1), 0.42)
        let gold = Color(red: 0.95, green: 0.75, blue: 0.28)
        // 莲座/宝座
        ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.30, y: h * 0.68, width: w * 0.60, height: h * 0.10)),
                 with: .linearGradient(Gradient(colors: [gold, Color(red: 0.55, green: 0.36, blue: 0.10)]),
                                       startPoint: CGPoint(x: cx, y: h * 0.68), endPoint: CGPoint(x: cx, y: h * 0.78)))
        for i in 0..<9 {
            let px = cx - w * 0.26 + CGFloat(i) * w * 0.065
            var petal = Path(); petal.move(to: CGPoint(x: px, y: h * 0.76))
            petal.addCurve(to: CGPoint(x: px + w * 0.032, y: h * 0.685),
                           control1: CGPoint(x: px - w * 0.01, y: h * 0.72), control2: CGPoint(x: px + w * 0.01, y: h * 0.70))
            petal.addCurve(to: CGPoint(x: px + w * 0.064, y: h * 0.76),
                           control1: CGPoint(x: px + w * 0.05, y: h * 0.70), control2: CGPoint(x: px + w * 0.07, y: h * 0.72))
            ctx.fill(petal, with: .color(i % 2 == 0 ? Color(red: 0.98, green: 0.62, blue: 0.72) : Color(red: 0.95, green: 0.75, blue: 0.28)))
        }
        // 袍身（盘坐）
        var body = Path()
        body.move(to: CGPoint(x: cx - headR * 0.55, y: headC.y + headR * 0.75))
        body.addCurve(to: CGPoint(x: cx - w * 0.27, y: h * 0.71),
                      control1: CGPoint(x: cx - w * 0.20, y: h * 0.46), control2: CGPoint(x: cx - w * 0.28, y: h * 0.60))
        body.addLine(to: CGPoint(x: cx + w * 0.27, y: h * 0.71))
        body.addCurve(to: CGPoint(x: cx + headR * 0.55, y: headC.y + headR * 0.75),
                      control1: CGPoint(x: cx + w * 0.28, y: h * 0.60), control2: CGPoint(x: cx + w * 0.20, y: h * 0.46))
        body.closeSubpath()
        ctx.fill(body, with: .linearGradient(Gradient(colors: [robe, robeDark]),
                                             startPoint: CGPoint(x: cx, y: headC.y), endPoint: CGPoint(x: cx, y: h * 0.71)))
        // 袍纹：每位种子不同云纹圆纹
        var prng = ArtRng(name + "纹")
        for _ in 0..<26 {
            let px = cx + (prng.next() - 0.5) * w * 0.42
            let py = h * (0.44 + 0.24 * prng.next())
            let rr = 5 + prng.next() * 10
            ctx.stroke(Path(ellipseIn: CGRect(x: px - rr, y: py - rr * 0.6, width: rr * 2, height: rr * 1.2)),
                       with: .color(gold.opacity(0.55)), lineWidth: 1.6)
        }
        // 衣领袖口金边
        var collar = Path()
        collar.move(to: CGPoint(x: cx - headR * 0.62, y: headC.y + headR * 0.72))
        collar.addLine(to: CGPoint(x: cx, y: h * 0.52))
        collar.addLine(to: CGPoint(x: cx + headR * 0.62, y: headC.y + headR * 0.72))
        ctx.stroke(collar, with: .color(gold), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
        if tr.armor {
            for row in 0..<4 {
                for col in 0..<6 {
                    let px = cx - w * 0.15 + CGFloat(col) * w * 0.06
                    let py = h * (0.47 + 0.05 * CGFloat(row))
                    ctx.stroke(Path(ellipseIn: CGRect(x: px, y: py, width: w * 0.055, height: h * 0.04)),
                               with: .color(gold.opacity(0.8)), lineWidth: 1.8)
                }
            }
            ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.07, y: h * 0.50, width: w * 0.14, height: h * 0.09)),
                     with: .color(gold))
            ctx.draw(Text(String(name.prefix(1))).font(.system(size: w * 0.05, weight: .bold)).foregroundColor(Color(red: 0.55, green: 0.10, blue: 0.05)),
                     at: CGPoint(x: cx, y: h * 0.545))
        }
        if tr.belly {
            ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.11, y: h * 0.50, width: w * 0.22, height: h * 0.16)),
                     with: .color(tr.face))
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - w * 0.11, y: h * 0.50, width: w * 0.22, height: h * 0.16)),
                       with: .color(robeDark), lineWidth: 3)
        }
        // 双臂持物
        let handY = h * 0.56
        for side in [-1.0, 1.0] {
            var arm = Path()
            arm.move(to: CGPoint(x: cx + CGFloat(side) * w * 0.17, y: h * 0.45))
            arm.addCurve(to: CGPoint(x: cx + CGFloat(side) * w * 0.13, y: handY),
                         control1: CGPoint(x: cx + CGFloat(side) * w * 0.24, y: h * 0.52),
                         control2: CGPoint(x: cx + CGFloat(side) * w * 0.20, y: handY))
            ctx.stroke(arm, with: .color(robeDark), style: StrokeStyle(lineWidth: w * 0.075, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: cx + CGFloat(side) * w * 0.13 - 11, y: handY - 11, width: 22, height: 22)),
                     with: .color(tr.face))
        }
        drawHeldItem(ctx, tr.held, cx + w * 0.13, handY, min(w, h) * 0.085, t)
        // 头面
        ctx.fill(Path(ellipseIn: CGRect(x: headC.x - headR * 0.82, y: headC.y - headR, width: headR * 1.64, height: headR * 2.05)),
                 with: .radialGradient(Gradient(colors: [tr.face, artColor(0.07, 0.45, 0.62)]),
                                       center: CGPoint(x: headC.x - headR * 0.3, y: headC.y - headR * 0.4), startRadius: 2, endRadius: headR * 1.6))
        // 耳朵
        for side in [-1.0, 1.0] {
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x + CGFloat(side) * headR * 0.80 - 7, y: headC.y - 4, width: 14, height: headR * 0.62)),
                     with: .color(tr.face))
        }
        // 眉眼鼻口
        let eyeY = headC.y - headR * 0.08
        for side in [-1.0, 1.0] {
            var brow = Path()
            brow.move(to: CGPoint(x: headC.x + CGFloat(side) * headR * 0.52, y: eyeY - headR * 0.30))
            brow.addCurve(to: CGPoint(x: headC.x + CGFloat(side) * headR * 0.14, y: eyeY - headR * 0.24),
                          control1: CGPoint(x: headC.x + CGFloat(side) * headR * 0.38, y: eyeY - headR * 0.42),
                          control2: CGPoint(x: headC.x + CGFloat(side) * headR * 0.24, y: eyeY - headR * 0.36))
            ctx.stroke(brow, with: .color(tr.beard == 1 ? Color.white : Color(red: 0.16, green: 0.10, blue: 0.06)),
                       style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x + CGFloat(side) * headR * 0.33 - headR * 0.17, y: eyeY - headR * 0.09,
                                            width: headR * 0.34, height: headR * 0.18)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x + CGFloat(side) * headR * 0.33 - headR * 0.07, y: eyeY - headR * 0.08,
                                            width: headR * 0.14, height: headR * 0.16)), with: .color(Color(red: 0.10, green: 0.06, blue: 0.04)))
        }
        var nose = Path(); nose.move(to: CGPoint(x: headC.x, y: eyeY + headR * 0.10))
        nose.addLine(to: CGPoint(x: headC.x - headR * 0.09, y: eyeY + headR * 0.38))
        nose.addLine(to: CGPoint(x: headC.x + headR * 0.10, y: eyeY + headR * 0.40))
        ctx.stroke(nose, with: .color(Color(red: 0.62, green: 0.38, blue: 0.24)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
        if tr.beard == 0 {
            var mouth = Path()
            mouth.move(to: CGPoint(x: headC.x - headR * 0.22, y: headC.y + headR * 0.58))
            mouth.addCurve(to: CGPoint(x: headC.x + headR * 0.22, y: headC.y + headR * 0.58),
                           control1: CGPoint(x: headC.x - headR * 0.08, y: headC.y + headR * 0.70),
                           control2: CGPoint(x: headC.x + headR * 0.08, y: headC.y + headR * 0.70))
            ctx.stroke(mouth, with: .color(Color(red: 0.78, green: 0.22, blue: 0.18)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            if tr.female {
                for side in [-1.0, 1.0] {
                    ctx.fill(Path(ellipseIn: CGRect(x: headC.x + CGFloat(side) * headR * 0.48 - 10, y: headC.y + headR * 0.34, width: 20, height: 12)),
                             with: .color(Color(red: 0.98, green: 0.55, blue: 0.55).opacity(0.55)))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: headC.x - 4, y: headC.y - headR * 0.52, width: 8, height: 8)), with: .color(.red))
            }
        }
        // 须髯
        if tr.beard != 0 {
            let beardCol = tr.beard == 1 || tr.beard == 4 ? Color.white : Color(red: 0.14, green: 0.10, blue: 0.08)
            let len: CGFloat = tr.beard == 4 ? headR * 0.85 : headR * 1.85
            var brng = ArtRng(name + "须")
            for i in 0..<30 {
                let fx = (CGFloat(i) / 29 - 0.5) * headR * 1.05
                let sway = CGFloat(sin(t * 1.2 + Double(i))) * 2
                var strand = Path()
                strand.move(to: CGPoint(x: headC.x + fx, y: headC.y + headR * 0.48))
                strand.addCurve(to: CGPoint(x: headC.x + fx * 0.45 + sway, y: headC.y + headR * 0.48 + len * (0.82 + 0.3 * brng.next())),
                                control1: CGPoint(x: headC.x + fx * 1.05, y: headC.y + headR * 0.95),
                                control2: CGPoint(x: headC.x + fx * 0.7, y: headC.y + headR * 0.48 + len * 0.6))
                ctx.stroke(strand, with: .color(beardCol.opacity(tr.beard == 3 ? 0.95 : 0.88)),
                           style: StrokeStyle(lineWidth: tr.beard == 3 ? 4.2 : 3.2, lineCap: .round))
            }
        }
        // 冠式
        switch tr.crown {
        case 2: // 冕旒
            ctx.fill(Path(CGRect(x: headC.x - headR * 0.95, y: headC.y - headR * 1.32, width: headR * 1.9, height: headR * 0.34)), with: .color(Color(red: 0.16, green: 0.12, blue: 0.10)))
            ctx.stroke(Path(CGRect(x: headC.x - headR * 0.95, y: headC.y - headR * 1.32, width: headR * 1.9, height: headR * 0.34)), with: .color(gold), lineWidth: 2.5)
            for i in 0..<9 {
                let bx = headC.x - headR * 0.8 + CGFloat(i) * headR * 0.2
                var strand = Path(); strand.move(to: CGPoint(x: bx, y: headC.y - headR * 0.98))
                strand.addLine(to: CGPoint(x: bx, y: headC.y - headR * 0.35))
                ctx.stroke(strand, with: .color(gold.opacity(0.8)), lineWidth: 1.4)
                for k in 0..<4 {
                    ctx.fill(Path(ellipseIn: CGRect(x: bx - 3, y: headC.y - headR * (0.92 - 0.16 * CGFloat(k)), width: 6, height: 6)),
                             with: .color(i % 2 == 0 ? Color.red : Color(red: 0.95, green: 0.90, blue: 0.75)))
                }
            }
        case 1: // 官帽
            ctx.fill(Path(CGRect(x: headC.x - headR * 0.72, y: headC.y - headR * 1.38, width: headR * 1.44, height: headR * 0.62)),
                     with: .color(Color(red: 0.14, green: 0.10, blue: 0.10)))
            for side in [-1.0, 1.0] {
                ctx.fill(Path(ellipseIn: CGRect(x: headC.x + CGFloat(side) * headR * 1.15 - headR * 0.42, y: headC.y - headR * 1.22,
                                                width: headR * 0.84, height: headR * 0.30)), with: .color(Color(red: 0.14, green: 0.10, blue: 0.10)))
                ctx.stroke(Path(ellipseIn: CGRect(x: headC.x + CGFloat(side) * headR * 1.15 - headR * 0.42, y: headC.y - headR * 1.22,
                                                  width: headR * 0.84, height: headR * 0.30)), with: .color(gold), lineWidth: 2)
            }
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - 8, y: headC.y - headR * 1.30, width: 16, height: 16)), with: .color(.red))
        case 3: // 凤冠/女冠
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - headR * 0.88, y: headC.y - headR * 1.30, width: headR * 1.76, height: headR * 0.72)),
                     with: .color(Color(red: 0.14, green: 0.10, blue: 0.12)))
            for i in 0..<7 {
                let a = Double.pi * (0.12 + 0.76 * Double(i) / 6)
                let px = headC.x + CGFloat(cos(a)) * headR * 0.95
                let py = headC.y - headR * 0.92 - CGFloat(sin(a)) * headR * 0.55
                ctx.fill(Path(ellipseIn: CGRect(x: px - 8, y: py - 8, width: 16, height: 16)), with: .color(gold))
                ctx.fill(Path(ellipseIn: CGRect(x: px - 4, y: py - 4, width: 8, height: 8)), with: .color(Color.red))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - 11, y: headC.y - headR * 1.62, width: 22, height: 22)), with: .color(gold))
        case 4: // 盔甲
            var helm = Path()
            helm.move(to: CGPoint(x: headC.x - headR * 0.92, y: headC.y - headR * 0.55))
            helm.addCurve(to: CGPoint(x: headC.x + headR * 0.92, y: headC.y - headR * 0.55),
                          control1: CGPoint(x: headC.x - headR * 0.85, y: headC.y - headR * 1.55),
                          control2: CGPoint(x: headC.x + headR * 0.85, y: headC.y - headR * 1.55))
            helm.closeSubpath()
            ctx.fill(helm, with: .linearGradient(Gradient(colors: [gold, Color(red: 0.55, green: 0.36, blue: 0.10)]),
                                                 startPoint: CGPoint(x: headC.x, y: headC.y - headR * 1.5), endPoint: CGPoint(x: headC.x, y: headC.y)))
            var plume = Path(); plume.move(to: CGPoint(x: headC.x, y: headC.y - headR * 1.48))
            plume.addCurve(to: CGPoint(x: headC.x + headR * 0.55 + CGFloat(sin(t * 3)) * 4, y: headC.y - headR * 1.95),
                           control1: CGPoint(x: headC.x + headR * 0.1, y: headC.y - headR * 1.85),
                           control2: CGPoint(x: headC.x + headR * 0.4, y: headC.y - headR * 1.9))
            ctx.stroke(plume, with: .color(.red), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - 9, y: headC.y - headR * 1.18, width: 18, height: 18)), with: .color(.red))
        case 5: // 佛髻
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - headR * 0.84, y: headC.y - headR * 1.18, width: headR * 1.68, height: headR * 0.62)),
                     with: .color(Color(red: 0.16, green: 0.22, blue: 0.42)))
            for i in 0..<12 {
                let px = headC.x - headR * 0.66 + CGFloat(i % 6) * headR * 0.27
                let py = headC.y - headR * (1.02 - 0.24 * CGFloat(i / 6))
                ctx.fill(Path(ellipseIn: CGRect(x: px - 6, y: py - 6, width: 12, height: 12)), with: .color(Color(red: 0.22, green: 0.30, blue: 0.55)))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - headR * 0.24, y: headC.y - headR * 1.52, width: headR * 0.48, height: headR * 0.44)),
                     with: .color(Color(red: 0.16, green: 0.22, blue: 0.42)))
        case 6: // 星冠
            ctx.fill(Path(CGRect(x: headC.x - headR * 0.78, y: headC.y - headR * 1.30, width: headR * 1.56, height: headR * 0.55)),
                     with: .color(artColor(0.62, 0.75, 0.35)))
            for i in 0..<7 {
                let px = headC.x - headR * 0.62 + CGFloat(i) * headR * 0.21
                ctx.draw(Text("★").font(.system(size: headR * 0.30)).foregroundColor(Color(red: 1, green: 0.90, blue: 0.45)),
                         at: CGPoint(x: px, y: headC.y - headR * 1.02))
            }
        case 7: // 巾帽
            var cap = Path()
            cap.move(to: CGPoint(x: headC.x - headR * 0.88, y: headC.y - headR * 0.62))
            cap.addCurve(to: CGPoint(x: headC.x + headR * 0.88, y: headC.y - headR * 0.62),
                         control1: CGPoint(x: headC.x - headR * 0.7, y: headC.y - headR * 1.45),
                         control2: CGPoint(x: headC.x + headR * 0.7, y: headC.y - headR * 1.45))
            cap.closeSubpath()
            ctx.fill(cap, with: .color(artColor(tr.robeHue, 0.6, 0.38)))
            ctx.stroke(cap, with: .color(gold), lineWidth: 2.5)
        default: // 道髻
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - headR * 0.86, y: headC.y - headR * 1.12, width: headR * 1.72, height: headR * 0.58)),
                     with: .color(Color(red: 0.16, green: 0.12, blue: 0.10)))
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - headR * 0.28, y: headC.y - headR * 1.52, width: headR * 0.56, height: headR * 0.50)),
                     with: .color(Color(red: 0.16, green: 0.12, blue: 0.10)))
            var pin = Path(); pin.move(to: CGPoint(x: headC.x - headR * 0.55, y: headC.y - headR * 1.28))
            pin.addLine(to: CGPoint(x: headC.x + headR * 0.62, y: headC.y - headR * 1.36))
            ctx.stroke(pin, with: .color(gold), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: headC.x - 8, y: headC.y - headR * 1.62, width: 16, height: 16)), with: .color(gold))
        }
        drawIncenseAndCandles(ctx, w, h, t, name)
        // 神名牌
        let plaqueW = min(w * 0.62, CGFloat(name.count) * w * 0.075 + 36)
        ctx.fill(Path(roundedRect: CGRect(x: cx - plaqueW / 2, y: h * 0.955 - 17, width: plaqueW, height: 34), cornerRadius: 8),
                 with: .color(Color.black.opacity(0.62)))
        ctx.stroke(Path(roundedRect: CGRect(x: cx - plaqueW / 2, y: h * 0.955 - 17, width: plaqueW, height: 34), cornerRadius: 8),
                   with: .color(gold), lineWidth: 1.6)
        ctx.draw(Text(name).font(.system(size: min(19, w * 0.052), weight: .bold)).foregroundColor(Color(red: 1, green: 0.90, blue: 0.55)),
                 at: CGPoint(x: cx, y: h * 0.955))
    }
}

// 法器独图：按器形绘制，每种颜色纹样名字刻字都不同
struct UniqueFaQiArt: View {
    var name: String
    var category: String
    var seed: Int = 0
    var animated: Bool = false
    var body: some View {
        if animated {
            TimelineView(.animation) { tl in Canvas { ctx, size in drawFaQi(ctx, size, tl.date.timeIntervalSinceReferenceDate) } }
        } else {
            Canvas { ctx, size in drawFaQi(ctx, size, 0) }
        }
    }
    func drawFaQi(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
        let w = size.width, h = size.height, cx = w / 2, cy = h * 0.46
        var rng = ArtRng(name + category + String(seed))
        let hue = [0.02, 0.08, 0.13, 0.33, 0.55, 0.72, 0.83][rng.pick(7)]
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .linearGradient(Gradient(colors: [artColor(hue, 0.55, 0.26), Color(red: 0.14, green: 0.07, blue: 0.03)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // 光圈
        let glowR = min(w, h) * 0.42
        ctx.fill(Path(ellipseIn: CGRect(x: cx - glowR, y: cy - glowR, width: glowR * 2, height: glowR * 2)),
                 with: .radialGradient(Gradient(colors: [artColor(0.12, 0.8, 0.95, 0.55), .clear]),
                                       center: CGPoint(x: cx, y: cy), startRadius: 4, endRadius: glowR))
        // 星光粒子
        for i in 0..<18 {
            let px = w * rng.next(), py = h * rng.next()
            let tw = 0.35 + 0.4 * abs(sin(t * 2 + Double(i)))
            ctx.fill(Path(ellipseIn: CGRect(x: px - 2, y: py - 2, width: 4, height: 4)),
                     with: .color(Color(red: 1, green: 0.88, blue: 0.45).opacity(tw)))
        }
        // 木架底座
        ctx.fill(Path(CGRect(x: w * 0.16, y: h * 0.80, width: w * 0.68, height: h * 0.045)),
                 with: .color(Color(red: 0.42, green: 0.20, blue: 0.08)))
        ctx.fill(Path(CGRect(x: w * 0.22, y: h * 0.845, width: w * 0.56, height: h * 0.035)),
                 with: .color(Color(red: 0.30, green: 0.14, blue: 0.05)))
        let u = min(w, h)
        let main = artColor(hue, 0.72, 0.78)
        let dark = artColor(hue, 0.8, 0.42)
        let gold = Color(red: 0.95, green: 0.75, blue: 0.28)
        func line(_ a: CGPoint, _ b: CGPoint, _ c: Color, _ lw: CGFloat) {
            var p = Path(); p.move(to: a); p.addLine(to: b)
            ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: lw, lineCap: .round))
        }
        let shape = faQiShape(name)
        switch shape {
        case 0: // 剑斧
            var blade = Path(); blade.move(to: CGPoint(x: cx, y: h * 0.08))
            blade.addLine(to: CGPoint(x: cx + u * 0.07, y: h * 0.52)); blade.addLine(to: CGPoint(x: cx - u * 0.07, y: h * 0.52)); blade.closeSubpath()
            ctx.fill(blade, with: .linearGradient(Gradient(colors: [Color(red: 0.92, green: 0.95, blue: 0.98), Color(red: 0.62, green: 0.68, blue: 0.78)]),
                                                  startPoint: CGPoint(x: cx - u * 0.07, y: cy), endPoint: CGPoint(x: cx + u * 0.07, y: cy)))
            line(CGPoint(x: cx, y: h * 0.12), CGPoint(x: cx, y: h * 0.50), dark, 2.5)
            ctx.fill(Path(CGRect(x: cx - u * 0.20, y: h * 0.52, width: u * 0.40, height: h * 0.035)), with: .color(gold))
            ctx.fill(Path(CGRect(x: cx - u * 0.045, y: h * 0.555, width: u * 0.09, height: h * 0.17)), with: .color(Color(red: 0.50, green: 0.28, blue: 0.12)))
            for i in 0..<5 { line(CGPoint(x: cx - u * 0.045, y: h * (0.575 + 0.03 * CGFloat(i))), CGPoint(x: cx + u * 0.045, y: h * (0.59 + 0.03 * CGFloat(i))), .red, 2.5) }
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.06, y: h * 0.725, width: u * 0.12, height: u * 0.12)), with: .color(gold))
            var tassel = Path(); tassel.move(to: CGPoint(x: cx, y: h * 0.79))
            tassel.addCurve(to: CGPoint(x: cx + CGFloat(sin(t * 2.5)) * 8, y: h * 0.88),
                            control1: CGPoint(x: cx - 8, y: h * 0.84), control2: CGPoint(x: cx + 8, y: h * 0.85))
            ctx.stroke(tassel, with: .color(.red), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        case 1: // 镜/石敢当
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.34, y: cy - u * 0.34, width: u * 0.68, height: u * 0.68)),
                     with: .radialGradient(Gradient(colors: [Color(red: 0.95, green: 0.97, blue: 1), Color(red: 0.62, green: 0.72, blue: 0.88)]),
                                           center: CGPoint(x: cx - u * 0.1, y: cy - u * 0.12), startRadius: 4, endRadius: u * 0.36))
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - u * 0.34, y: cy - u * 0.34, width: u * 0.68, height: u * 0.68)), with: .color(gold), lineWidth: u * 0.035)
            for i in 0..<8 {
                let a = Double(i) / 8 * 2 * Double.pi
                let px = cx + CGFloat(cos(a)) * u * 0.27, py = cy + CGFloat(sin(a)) * u * 0.27
                ctx.draw(Text(["乾","兑","离","震","巽","坎","艮","坤"][i]).font(.system(size: u * 0.075, weight: .bold)).foregroundColor(dark),
                         at: CGPoint(x: px, y: py))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.10, y: cy - u * 0.10, width: u * 0.20, height: u * 0.20)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.10, y: cy - u * 0.10, width: u * 0.20, height: u * 0.10)), with: .color(Color(red: 0.14, green: 0.12, blue: 0.12)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.035, y: cy - u * 0.085, width: u * 0.07, height: u * 0.07)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.035, y: cy + u * 0.015, width: u * 0.07, height: u * 0.07)), with: .color(Color(red: 0.14, green: 0.12, blue: 0.12)))
        case 2: // 葫芦
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.20, y: h * 0.16, width: u * 0.40, height: u * 0.40)),
                     with: .linearGradient(Gradient(colors: [artColor(0.10, 0.8, 0.85), artColor(0.07, 0.85, 0.5)]),
                                           startPoint: CGPoint(x: cx - u * 0.2, y: cy), endPoint: CGPoint(x: cx + u * 0.2, y: cy)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.30, y: h * 0.42, width: u * 0.60, height: u * 0.60)),
                     with: .linearGradient(Gradient(colors: [artColor(0.10, 0.8, 0.82), artColor(0.07, 0.85, 0.45)]),
                                           startPoint: CGPoint(x: cx - u * 0.3, y: cy), endPoint: CGPoint(x: cx + u * 0.3, y: cy)))
            ctx.fill(Path(CGRect(x: cx - u * 0.16, y: h * 0.40, width: u * 0.32, height: h * 0.045)), with: .color(.red))
            ctx.draw(Text("福").font(.system(size: u * 0.20, weight: .bold)).foregroundColor(Color(red: 0.72, green: 0.10, blue: 0.05)),
                     at: CGPoint(x: cx, y: h * 0.60))
            line(CGPoint(x: cx, y: h * 0.16), CGPoint(x: cx + u * 0.10, y: h * 0.08), Color(red: 0.45, green: 0.28, blue: 0.12), 5)
        case 3: // 铜钱
            for i in 0..<5 {
                let px = cx + CGFloat(i - 2) * u * 0.20
                let py = cy + CGFloat(abs(i - 2)) * u * 0.10
                ctx.fill(Path(ellipseIn: CGRect(x: px - u * 0.17, y: py - u * 0.17, width: u * 0.34, height: u * 0.34)),
                         with: .radialGradient(Gradient(colors: [Color(red: 0.98, green: 0.82, blue: 0.38), Color(red: 0.72, green: 0.50, blue: 0.16)]),
                                               center: CGPoint(x: px - 6, y: py - 6), startRadius: 3, endRadius: u * 0.18))
                ctx.stroke(Path(ellipseIn: CGRect(x: px - u * 0.17, y: py - u * 0.17, width: u * 0.34, height: u * 0.34)), with: .color(dark), lineWidth: 2.5)
                ctx.fill(Path(CGRect(x: px - u * 0.055, y: py - u * 0.055, width: u * 0.11, height: u * 0.11)), with: .color(Color(red: 0.20, green: 0.12, blue: 0.05)))
                ctx.draw(Text("通宝").font(.system(size: u * 0.055, weight: .bold)).foregroundColor(Color(red: 0.45, green: 0.28, blue: 0.08)),
                         at: CGPoint(x: px, y: py - u * 0.115))
            }
            var rope = Path(); rope.move(to: CGPoint(x: cx - u * 0.42, y: cy + u * 0.18))
            rope.addCurve(to: CGPoint(x: cx + u * 0.42, y: cy + u * 0.18),
                          control1: CGPoint(x: cx - u * 0.15, y: cy - u * 0.05), control2: CGPoint(x: cx + u * 0.15, y: cy - u * 0.05))
            ctx.stroke(rope, with: .color(.red), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case 4: // 塔
            for layer in 0..<7 {
                let lw = u * (0.62 - 0.065 * CGFloat(layer))
                let ly = h * 0.78 - CGFloat(layer) * h * 0.088
                ctx.fill(Path(CGRect(x: cx - lw / 2, y: ly - h * 0.062, width: lw, height: h * 0.062)),
                         with: .linearGradient(Gradient(colors: [main, dark]), startPoint: CGPoint(x: cx - lw / 2, y: ly), endPoint: CGPoint(x: cx + lw / 2, y: ly)))
                var roof = Path(); roof.move(to: CGPoint(x: cx - lw * 0.62, y: ly - h * 0.062))
                roof.addLine(to: CGPoint(x: cx, y: ly - h * 0.105)); roof.addLine(to: CGPoint(x: cx + lw * 0.62, y: ly - h * 0.062)); roof.closeSubpath()
                ctx.fill(roof, with: .color(Color(red: 0.55, green: 0.14, blue: 0.08)))
                ctx.fill(Path(CGRect(x: cx - u * 0.045, y: ly - h * 0.048, width: u * 0.09, height: h * 0.04)),
                         with: .color(Color(red: 1, green: 0.85, blue: 0.40).opacity(0.75 + 0.25 * sin(t * 3 + Double(layer)))))
            }
            line(CGPoint(x: cx, y: h * 0.10), CGPoint(x: cx, y: h * 0.17), gold, 4)
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 8, y: h * 0.065, width: 16, height: 16)), with: .color(gold))
        case 5: // 神像类法器：小神像独图
            let mini = UniqueGodArt(name: name, duty: category, category: category, seed: seed, animated: false)
            _ = mini
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.16, y: h * 0.14, width: u * 0.32, height: u * 0.36)), with: .color(Color(red: 0.96, green: 0.80, blue: 0.64)))
            var robeP = Path(); robeP.move(to: CGPoint(x: cx - u * 0.14, y: h * 0.42))
            robeP.addLine(to: CGPoint(x: cx - u * 0.34, y: h * 0.78)); robeP.addLine(to: CGPoint(x: cx + u * 0.34, y: h * 0.78))
            robeP.addLine(to: CGPoint(x: cx + u * 0.14, y: h * 0.42)); robeP.closeSubpath()
            ctx.fill(robeP, with: .linearGradient(Gradient(colors: [main, dark]), startPoint: CGPoint(x: cx, y: h * 0.42), endPoint: CGPoint(x: cx, y: h * 0.78)))
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - u * 0.30, y: h * 0.08, width: u * 0.60, height: u * 0.60)), with: .color(gold.opacity(0.9)), lineWidth: 4)
            ctx.draw(Text(String(name.prefix(2))).font(.system(size: u * 0.13, weight: .bold)).foregroundColor(gold), at: CGPoint(x: cx, y: h * 0.62))
            drawHeldItem(ctx, "玉如意", cx + u * 0.20, h * 0.58, u * 0.09, t)
        case 6: // 手串佛珠
            let n = 18
            for i in 0..<n {
                let a = Double(i) / Double(n) * 2 * Double.pi
                let px = cx + CGFloat(cos(a)) * u * 0.32, py = cy + CGFloat(sin(a)) * u * 0.32
                ctx.fill(Path(ellipseIn: CGRect(x: px - u * 0.055, y: py - u * 0.055, width: u * 0.11, height: u * 0.11)),
                         with: .radialGradient(Gradient(colors: [artColor(hue, 0.65, 0.85), dark]),
                                               center: CGPoint(x: px - 4, y: py - 4), startRadius: 2, endRadius: u * 0.06))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.075, y: cy + u * 0.30, width: u * 0.15, height: u * 0.15)), with: .color(.red))
            var tassel = Path(); tassel.move(to: CGPoint(x: cx, y: cy + u * 0.45))
            tassel.addLine(to: CGPoint(x: cx + CGFloat(sin(t * 2.5)) * 8, y: h * 0.88))
            ctx.stroke(tassel, with: .color(.red), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        case 7: // 水晶玉石
            for i in 0..<5 {
                let bx = cx + CGFloat(i - 2) * u * 0.16
                let bh = u * (0.42 + 0.16 * rng.next())
                var crystal = Path(); crystal.move(to: CGPoint(x: bx - u * 0.075, y: h * 0.78))
                crystal.addLine(to: CGPoint(x: bx, y: h * 0.78 - bh)); crystal.addLine(to: CGPoint(x: bx + u * 0.075, y: h * 0.78)); crystal.closeSubpath()
                ctx.fill(crystal, with: .linearGradient(Gradient(colors: [artColor(hue, 0.55, 0.95, 0.92), artColor(hue, 0.8, 0.55, 0.92)]),
                                                        startPoint: CGPoint(x: bx - u * 0.075, y: cy), endPoint: CGPoint(x: bx + u * 0.075, y: cy)))
                ctx.stroke(crystal, with: .color(.white.opacity(0.7)), lineWidth: 1.6)
                line(CGPoint(x: bx, y: h * 0.78 - bh + 8), CGPoint(x: bx, y: h * 0.76), .white.opacity(0.65), 2)
            }
        case 8: // 铃磬钵木鱼
            var bell = Path(); bell.move(to: CGPoint(x: cx - u * 0.30, y: h * 0.68))
            bell.addCurve(to: CGPoint(x: cx + u * 0.30, y: h * 0.68),
                          control1: CGPoint(x: cx - u * 0.30, y: h * 0.28), control2: CGPoint(x: cx + u * 0.30, y: h * 0.28))
            bell.closeSubpath()
            ctx.fill(bell, with: .linearGradient(Gradient(colors: [Color(red: 0.98, green: 0.82, blue: 0.38), Color(red: 0.62, green: 0.42, blue: 0.14)]),
                                                 startPoint: CGPoint(x: cx - u * 0.3, y: cy), endPoint: CGPoint(x: cx + u * 0.3, y: cy)))
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - u * 0.30, y: h * 0.645, width: u * 0.60, height: h * 0.07)), with: .color(dark), lineWidth: 3)
            ctx.draw(Text(String(name.prefix(1))).font(.system(size: u * 0.17, weight: .bold)).foregroundColor(Color(red: 0.45, green: 0.28, blue: 0.08)),
                     at: CGPoint(x: cx, y: h * 0.50))
            line(CGPoint(x: cx, y: h * 0.30), CGPoint(x: cx, y: h * 0.16), gold, 5)
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 9, y: h * 0.115, width: 18, height: 18)), with: .color(gold))
            for k in 0..<3 {
                let prog = (t * 0.6 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - u * 0.42 * CGFloat(prog) - u * 0.18, y: cy - u * 0.42 * CGFloat(prog) - u * 0.18,
                                                   width: (u * 0.42 * CGFloat(prog) + u * 0.18) * 2, height: (u * 0.42 * CGFloat(prog) + u * 0.18) * 2)),
                           with: .color(gold.opacity(0.35 * (1 - prog))), lineWidth: 2.5)
            }
        case 9: // 印牌令
            ctx.fill(Path(roundedRect: CGRect(x: cx - u * 0.24, y: h * 0.16, width: u * 0.48, height: h * 0.58), cornerRadius: u * 0.06),
                     with: .linearGradient(Gradient(colors: [artColor(0.08, 0.75, 0.72), artColor(0.06, 0.85, 0.42)]),
                                           startPoint: CGPoint(x: cx - u * 0.24, y: cy), endPoint: CGPoint(x: cx + u * 0.24, y: cy)))
            ctx.stroke(Path(roundedRect: CGRect(x: cx - u * 0.24, y: h * 0.16, width: u * 0.48, height: h * 0.58), cornerRadius: u * 0.06),
                       with: .color(gold), lineWidth: 3.5)
            let chars = Array(name.prefix(4))
            for (i, ch) in chars.enumerated() {
                ctx.draw(Text(String(ch)).font(.system(size: u * 0.16, weight: .bold)).foregroundColor(Color(red: 0.72, green: 0.10, blue: 0.05)),
                         at: CGPoint(x: cx, y: h * (0.28 + 0.13 * CGFloat(i))))
            }
            var rope = Path(); rope.move(to: CGPoint(x: cx, y: h * 0.16))
            rope.addCurve(to: CGPoint(x: cx, y: h * 0.05), control1: CGPoint(x: cx - u * 0.14, y: h * 0.10), control2: CGPoint(x: cx + u * 0.14, y: h * 0.10))
            ctx.stroke(rope, with: .color(.red), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        case 10: // 树盆元宝
            ctx.fill(Path(CGRect(x: cx - u * 0.30, y: h * 0.66, width: u * 0.60, height: h * 0.12)), with: .color(Color(red: 0.62, green: 0.14, blue: 0.08)))
            ctx.stroke(Path(CGRect(x: cx - u * 0.30, y: h * 0.66, width: u * 0.60, height: h * 0.12)), with: .color(gold), lineWidth: 2.5)
            var trunk = Path(); trunk.move(to: CGPoint(x: cx, y: h * 0.66))
            trunk.addCurve(to: CGPoint(x: cx + u * 0.05, y: h * 0.34), control1: CGPoint(x: cx - u * 0.10, y: h * 0.52), control2: CGPoint(x: cx + u * 0.12, y: h * 0.44))
            ctx.stroke(trunk, with: .color(Color(red: 0.42, green: 0.24, blue: 0.10)), style: StrokeStyle(lineWidth: u * 0.07, lineCap: .round))
            for i in 0..<22 {
                let px = cx + (rng.next() - 0.5) * u * 0.72
                let py = h * (0.16 + 0.30 * rng.next())
                ctx.fill(Path(ellipseIn: CGRect(x: px - u * 0.055, y: py - u * 0.04, width: u * 0.11, height: u * 0.08)),
                         with: .color(i % 3 == 0 ? gold : Color(red: 0.35, green: 0.72, blue: 0.35)))
            }
            for i in 0..<7 {
                let px = cx + (rng.next() - 0.5) * u * 0.62
                let py = h * (0.20 + 0.26 * rng.next())
                ctx.fill(Path(ellipseIn: CGRect(x: px - u * 0.045, y: py - u * 0.03, width: u * 0.09, height: u * 0.06)), with: .color(gold))
            }
        case 11: // 瑞兽
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.34, y: h * 0.44, width: u * 0.62, height: u * 0.40)),
                     with: .linearGradient(Gradient(colors: [main, dark]), startPoint: CGPoint(x: cx, y: h * 0.44), endPoint: CGPoint(x: cx, y: h * 0.78)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx + u * 0.16, y: h * 0.26, width: u * 0.34, height: u * 0.34)), with: .color(main))
            var horn = Path(); horn.move(to: CGPoint(x: cx + u * 0.30, y: h * 0.28))
            horn.addCurve(to: CGPoint(x: cx + u * 0.52, y: h * 0.12), control1: CGPoint(x: cx + u * 0.38, y: h * 0.18), control2: CGPoint(x: cx + u * 0.46, y: h * 0.16))
            ctx.stroke(horn, with: .color(gold), style: StrokeStyle(lineWidth: u * 0.045, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: cx + u * 0.36, y: h * 0.38, width: u * 0.07, height: u * 0.07)), with: .color(Color(red: 0.12, green: 0.08, blue: 0.05)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx + u * 0.44, y: h * 0.48, width: u * 0.10, height: u * 0.07)), with: .color(dark))
            for i in 0..<4 {
                let lx = cx - u * 0.26 + CGFloat(i) * u * 0.17
                ctx.fill(Path(CGRect(x: lx, y: h * 0.68, width: u * 0.09, height: h * 0.12)), with: .color(dark))
            }
            var tail = Path(); tail.move(to: CGPoint(x: cx - u * 0.32, y: h * 0.50))
            tail.addCurve(to: CGPoint(x: cx - u * 0.48, y: h * 0.30 + CGFloat(sin(t * 3)) * 6),
                          control1: CGPoint(x: cx - u * 0.48, y: h * 0.46), control2: CGPoint(x: cx - u * 0.44, y: h * 0.36))
            ctx.stroke(tail, with: .color(dark), style: StrokeStyle(lineWidth: u * 0.05, lineCap: .round))
            for i in 0..<12 {
                let px = cx - u * 0.28 + rng.next() * u * 0.52
                let py = h * (0.48 + 0.22 * rng.next())
                ctx.stroke(Path(ellipseIn: CGRect(x: px - 9, y: py - 6, width: 18, height: 12)), with: .color(gold.opacity(0.75)), lineWidth: 2)
            }
            ctx.fill(Path(ellipseIn: CGRect(x: cx + u * 0.28, y: h * 0.70, width: u * 0.20, height: u * 0.13)), with: .color(gold))
        case 12: // 画卷
            ctx.fill(Path(CGRect(x: cx - u * 0.30, y: h * 0.14, width: u * 0.60, height: h * 0.62)),
                     with: .color(Color(red: 0.97, green: 0.92, blue: 0.78)))
            ctx.stroke(Path(CGRect(x: cx - u * 0.30, y: h * 0.14, width: u * 0.60, height: h * 0.62)), with: .color(gold), lineWidth: 3)
            ctx.fill(Path(CGRect(x: cx - u * 0.36, y: h * 0.11, width: u * 0.72, height: h * 0.035)), with: .color(Color(red: 0.50, green: 0.28, blue: 0.12)))
            ctx.fill(Path(CGRect(x: cx - u * 0.36, y: h * 0.76, width: u * 0.72, height: h * 0.035)), with: .color(Color(red: 0.50, green: 0.28, blue: 0.12)))
            let chars = Array(name.prefix(5))
            for (i, ch) in chars.enumerated() {
                ctx.draw(Text(String(ch)).font(.system(size: u * 0.15, weight: .bold)).foregroundColor(Color(red: 0.20, green: 0.14, blue: 0.08)),
                         at: CGPoint(x: cx, y: h * (0.26 + 0.11 * CGFloat(i))))
            }
            ctx.fill(Path(CGRect(x: cx + u * 0.14, y: h * 0.66, width: u * 0.11, height: u * 0.11)), with: .color(.red))
        case 13: // 炉灯
            drawIncenseAndCandles(ctx, w, h * 1.15, t, name)
            ctx.draw(Text(String(name.prefix(2))).font(.system(size: u * 0.12, weight: .bold)).foregroundColor(gold), at: CGPoint(x: cx, y: h * 0.30))
        case 14: // 罗盘尺
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.36, y: cy - u * 0.36, width: u * 0.72, height: u * 0.72)),
                     with: .color(Color(red: 0.72, green: 0.50, blue: 0.24)))
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - u * 0.36, y: cy - u * 0.36, width: u * 0.72, height: u * 0.72)), with: .color(gold), lineWidth: 4)
            for ring in 0..<3 {
                let rr = u * (0.30 - 0.08 * CGFloat(ring))
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - rr, y: cy - rr, width: rr * 2, height: rr * 2)),
                           with: .color(Color(red: 0.35, green: 0.20, blue: 0.08)), lineWidth: 2)
            }
            for i in 0..<24 {
                let a = Double(i) / 24 * 2 * Double.pi
                let px = cx + CGFloat(cos(a)) * u * 0.315, py = cy + CGFloat(sin(a)) * u * 0.315
                ctx.draw(Text(["子","癸","丑","艮","寅","甲","卯","乙","辰","巽","巳","丙","午","丁","未","坤","申","庚","酉","辛","戌","乾","亥","壬"][i])
                    .font(.system(size: u * 0.045, weight: .bold)).foregroundColor(Color(red: 0.30, green: 0.16, blue: 0.06)),
                         at: CGPoint(x: px, y: py))
            }
            let na = t * 0.6 + Double(rng.next()) * 6
            line(CGPoint(x: cx, y: cy), CGPoint(x: cx + CGFloat(cos(na)) * u * 0.20, y: cy + CGFloat(sin(na)) * u * 0.20), .red, 4)
            line(CGPoint(x: cx, y: cy), CGPoint(x: cx - CGFloat(cos(na)) * u * 0.20, y: cy - CGFloat(sin(na)) * u * 0.20), Color(red: 0.16, green: 0.14, blue: 0.14), 4)
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 8, y: cy - 8, width: 16, height: 16)), with: .color(gold))
        case 15: // 结绳挂件
            var knot = Path()
            for i in 0..<5 {
                let yy = h * (0.20 + 0.09 * CGFloat(i))
                knot.move(to: CGPoint(x: cx - u * 0.18, y: yy))
                knot.addCurve(to: CGPoint(x: cx + u * 0.18, y: yy + h * 0.045),
                              control1: CGPoint(x: cx - u * 0.05, y: yy + h * 0.07), control2: CGPoint(x: cx + u * 0.05, y: yy - h * 0.02))
                knot.move(to: CGPoint(x: cx + u * 0.18, y: yy))
                knot.addCurve(to: CGPoint(x: cx - u * 0.18, y: yy + h * 0.045),
                              control1: CGPoint(x: cx + u * 0.05, y: yy + h * 0.07), control2: CGPoint(x: cx - u * 0.05, y: yy - h * 0.02))
            }
            ctx.stroke(knot, with: .color(.red), style: StrokeStyle(lineWidth: u * 0.035, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - u * 0.09, y: h * 0.62, width: u * 0.18, height: u * 0.18)), with: .color(gold))
            ctx.draw(Text("福").font(.system(size: u * 0.10, weight: .bold)).foregroundColor(Color(red: 0.72, green: 0.10, blue: 0.05)), at: CGPoint(x: cx, y: h * 0.71))
            for i in -2...2 {
                var strand = Path(); strand.move(to: CGPoint(x: cx + CGFloat(i) * 7, y: h * 0.74))
                strand.addLine(to: CGPoint(x: cx + CGFloat(i) * 11 + CGFloat(sin(t * 2.5 + Double(i))) * 5, y: h * 0.90))
                ctx.stroke(strand, with: .color(.red), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        case 17: // 风水轮鱼缸
            ctx.fill(Path(roundedRect: CGRect(x: cx - u * 0.36, y: h * 0.30, width: u * 0.72, height: h * 0.46), cornerRadius: u * 0.08),
                     with: .color(Color(red: 0.55, green: 0.82, blue: 0.95).opacity(0.55)))
            ctx.stroke(Path(roundedRect: CGRect(x: cx - u * 0.36, y: h * 0.30, width: u * 0.72, height: h * 0.46), cornerRadius: u * 0.08),
                       with: .color(gold), lineWidth: 3.5)
            for i in 0..<5 {
                let fx = cx + CGFloat(sin(t * 0.9 + Double(i) * 1.7)) * u * 0.22
                let fy = h * (0.42 + 0.07 * CGFloat(i))
                ctx.fill(Path(ellipseIn: CGRect(x: fx - u * 0.09, y: fy - u * 0.045, width: u * 0.18, height: u * 0.09)),
                         with: .color([Color.orange, Color.red, gold][i % 3]))
                var tailF = Path(); tailF.move(to: CGPoint(x: fx - u * 0.09, y: fy))
                tailF.addLine(to: CGPoint(x: fx - u * 0.16, y: fy - u * 0.06)); tailF.addLine(to: CGPoint(x: fx - u * 0.16, y: fy + u * 0.06)); tailF.closeSubpath()
                ctx.fill(tailF, with: .color([Color.orange, Color.red, gold][i % 3].opacity(0.85)))
            }
            for i in 0..<14 {
                let bx = cx + (rng.next() - 0.5) * u * 0.6
                let prog = (t * 0.25 + Double(rng.next())).truncatingRemainder(dividingBy: 1)
                let by = h * 0.74 - CGFloat(prog) * h * 0.40
                ctx.stroke(Path(ellipseIn: CGRect(x: bx - 4, y: by - 4, width: 8, height: 8)), with: .color(.white.opacity(0.7)), lineWidth: 1.5)
            }
        default: // 如意拂尘笔
            drawHeldItem(ctx, "玉如意", cx - u * 0.05, h * 0.62, u * 0.20, t)
            for i in 0..<16 {
                let px = cx + (rng.next() - 0.5) * u * 0.6
                let py = h * (0.18 + 0.5 * rng.next())
                ctx.stroke(Path(ellipseIn: CGRect(x: px - 10, y: py - 6, width: 20, height: 12)), with: .color(gold.opacity(0.6)), lineWidth: 2)
            }
        }
        // 法器名牌
        let plaqueW = min(w * 0.86, CGFloat(name.count) * w * 0.085 + 30)
        ctx.fill(Path(roundedRect: CGRect(x: cx - plaqueW / 2, y: h * 0.935 - 15, width: plaqueW, height: 30), cornerRadius: 7),
                 with: .color(Color.black.opacity(0.62)))
        ctx.stroke(Path(roundedRect: CGRect(x: cx - plaqueW / 2, y: h * 0.935 - 15, width: plaqueW, height: 30), cornerRadius: 7),
                   with: .color(gold), lineWidth: 1.5)
        ctx.draw(Text(name).font(.system(size: min(17, w * 0.075), weight: .bold)).foregroundColor(Color(red: 1, green: 0.90, blue: 0.55)),
                 at: CGPoint(x: cx, y: h * 0.935))
    }
}

// 法术独图独动画：每种法术特效不同
struct UniqueSpellArt: View {
    var name: String
    var category: String
    var casting: Bool = true
    var animated: Bool = true
    var body: some View {
        if animated {
            TimelineView(.animation) { tl in Canvas { ctx, size in drawSpell(ctx, size, tl.date.timeIntervalSinceReferenceDate) } }
        } else {
            Canvas { ctx, size in drawSpell(ctx, size, 1.2) }
        }
    }
    func drawSpell(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
        let w = size.width, h = size.height, cx = w / 2, cy = h * 0.46
        var rng = ArtRng(name + category)
        let hue: CGFloat
        if name.contains("雷") { hue = 0.62 }
        else if name.contains("金光") { hue = 0.12 }
        else if name.contains("净") { hue = 0.52 }
        else if name.contains("招财") || name.contains("财神") { hue = 0.10 }
        else if name.contains("和合") { hue = 0.95 }
        else if name.contains("文昌") { hue = 0.33 }
        else if name.contains("镇宅") || name.contains("土地") { hue = 0.08 }
        else if name.contains("驱邪") || name.contains("关帝") { hue = 0.02 }
        else if name.contains("安神") { hue = 0.72 }
        else { hue = [0.02, 0.12, 0.35, 0.55, 0.75][rng.pick(5)] }
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                 with: .linearGradient(Gradient(colors: [artColor(hue, 0.65, 0.30), Color(red: 0.10, green: 0.05, blue: 0.08)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        let gold = Color(red: 1, green: 0.84, blue: 0.32)
        let intensity: CGFloat = casting ? 1 : 0.45
        // 阵盘双圈反向转
        for ring in 0..<2 {
            let r = min(w, h) * (ring == 0 ? 0.44 : 0.34)
            let dir: Double = ring == 0 ? 1 : -1
            let speed = casting ? 0.9 : 0.25
            for i in 0..<24 {
                let a = Double(i) / 24 * 2 * Double.pi + t * speed * dir
                var p = Path()
                p.move(to: CGPoint(x: cx + CGFloat(cos(a)) * r, y: cy + CGFloat(sin(a)) * r))
                p.addLine(to: CGPoint(x: cx + CGFloat(cos(a)) * (r - 13), y: cy + CGFloat(sin(a)) * (r - 13)))
                ctx.stroke(p, with: .color(gold.opacity(0.85 * Double(intensity))), lineWidth: 2.6)
            }
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                       with: .color(gold.opacity(0.55 * Double(intensity))), lineWidth: 1.8)
            for i in 0..<8 {
                let a = Double(i) / 8 * 2 * Double.pi - t * speed * 0.7 * dir
                let px = cx + CGFloat(cos(a)) * r * 0.88, py = cy + CGFloat(sin(a)) * r * 0.88
                ctx.draw(Text(["乾","兑","离","震","巽","坎","艮","坤"][i]).font(.system(size: min(w, h) * 0.055, weight: .bold))
                    .foregroundColor(gold.opacity(0.9 * Double(intensity))), at: CGPoint(x: px, y: py))
            }
        }
        // 中心大字
        let bigChar = String(name.prefix(1))
        ctx.draw(Text(bigChar).font(.system(size: min(w, h) * 0.30, weight: .bold))
            .foregroundColor(artColor(hue, 0.45, 0.98, 0.95)),
                 at: CGPoint(x: cx, y: cy))
        ctx.draw(Text(bigChar).font(.system(size: min(w, h) * 0.30, weight: .bold))
            .foregroundColor(gold.opacity(0.35 * Double(intensity))),
                 at: CGPoint(x: cx + 3, y: cy + 3))
        func line(_ a: CGPoint, _ b: CGPoint, _ c: Color, _ lw: CGFloat) {
            var p = Path(); p.move(to: a); p.addLine(to: b)
            ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: lw, lineCap: .round))
        }
        // 分类独动画
        if name.contains("雷") || category == "雷法" || category == "驱邪" {
            for k in 0..<5 {
                let x0 = w * (0.16 + 0.17 * CGFloat(k)) + CGFloat(sin(t * 13 + Double(k) * 7)) * 9
                var bolt = Path(); bolt.move(to: CGPoint(x: x0, y: 0))
                bolt.addLine(to: CGPoint(x: x0 - 18, y: h * 0.34)); bolt.addLine(to: CGPoint(x: x0 + 10, y: h * 0.40))
                bolt.addLine(to: CGPoint(x: x0 - 10, y: h * 0.78))
                ctx.stroke(bolt, with: .color(Color(red: 0.78, green: 0.90, blue: 1).opacity((casting ? 0.95 : 0.45) * (0.7 + 0.3 * sin(t * 17 + Double(k))))),
                           style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
            }
        } else if name.contains("招财") || name.contains("财神") {
            for i in 0..<26 {
                let seed = rng.next()
                let prog = (t * (casting ? 0.35 : 0.12) + Double(seed)).truncatingRemainder(dividingBy: 1)
                let px = w * rng.next() + CGFloat(sin(t * 2 + Double(i))) * 8
                let py = CGFloat(prog) * h * 0.92
                ctx.fill(Path(ellipseIn: CGRect(x: px - 11, y: py - 8, width: 22, height: 16)), with: .color(gold.opacity(0.95 * Double(intensity))))
                ctx.fill(Path(ellipseIn: CGRect(x: px - 5, y: py - 13, width: 10, height: 8)), with: .color(Color(red: 1, green: 0.92, blue: 0.55)))
            }
        } else if name.contains("和合") {
            var thread = Path(); thread.move(to: CGPoint(x: w * 0.14, y: h * 0.70))
            thread.addCurve(to: CGPoint(x: w * 0.86, y: h * 0.70),
                            control1: CGPoint(x: w * 0.35, y: h * (0.30 + 0.05 * CGFloat(sin(t * 2)))),
                            control2: CGPoint(x: w * 0.65, y: h * (0.95 - 0.05 * CGFloat(sin(t * 2)))))
            ctx.stroke(thread, with: .color(.red), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            for i in 0..<10 {
                let px = w * rng.next(), py = h * (0.15 + 0.6 * rng.next()) + CGFloat(sin(t * 2.4 + Double(i) * 2)) * 9
                ctx.draw(Text("♥").font(.system(size: 20 + rng.next() * 16)).foregroundColor(Color(red: 0.98, green: 0.35, blue: 0.50).opacity(0.9 * Double(intensity))),
                         at: CGPoint(x: px, y: py))
            }
        } else if name.contains("净") {
            for i in 0..<30 {
                let seed = rng.next()
                let prog = (t * (casting ? 0.22 : 0.08) + Double(seed)).truncatingRemainder(dividingBy: 1)
                let px = w * rng.next() + CGFloat(sin(t * 1.8 + Double(i) * 3)) * 12
                let py = h * CGFloat(1 - prog)
                ctx.stroke(Path(ellipseIn: CGRect(x: px - 6, y: py - 6, width: 12, height: 12)),
                           with: .color(Color(red: 0.70, green: 0.92, blue: 1).opacity(0.8 * (1 - prog) * Double(intensity))), lineWidth: 2)
            }
            for i in -2...2 {
                var petal = Path(); petal.move(to: CGPoint(x: cx, y: h * 0.82))
                petal.addCurve(to: CGPoint(x: cx + CGFloat(i) * w * 0.11, y: h * 0.64),
                               control1: CGPoint(x: cx + CGFloat(i) * w * 0.12 - 14, y: h * 0.74),
                               control2: CGPoint(x: cx + CGFloat(i) * w * 0.11, y: h * 0.68))
                petal.addCurve(to: CGPoint(x: cx, y: h * 0.82),
                               control1: CGPoint(x: cx + CGFloat(i) * w * 0.11 + 14, y: h * 0.72),
                               control2: CGPoint(x: cx + 10, y: h * 0.78))
                ctx.fill(petal, with: .color(Color(red: 0.98, green: 0.62, blue: 0.78).opacity(0.9)))
            }
        } else if name.contains("文昌") {
            for layer in 0..<5 {
                let lw = min(w, h) * (0.52 - 0.07 * CGFloat(layer))
                let ly = h * 0.86 - CGFloat(layer) * h * 0.085
                ctx.fill(Path(CGRect(x: cx - lw / 2, y: ly - h * 0.055, width: lw, height: h * 0.055)),
                         with: .color(artColor(0.33, 0.65, 0.55).opacity(0.9)))
                var roof = Path(); roof.move(to: CGPoint(x: cx - lw * 0.62, y: ly - h * 0.055))
                roof.addLine(to: CGPoint(x: cx, y: ly - h * 0.095)); roof.addLine(to: CGPoint(x: cx + lw * 0.62, y: ly - h * 0.055)); roof.closeSubpath()
                ctx.fill(roof, with: .color(Color(red: 0.55, green: 0.14, blue: 0.08)))
            }
            for i in 0..<16 {
                let px = w * rng.next(), py = h * rng.next()
                ctx.draw(Text(["文","昌","智","慧","功","名"][i % 6]).font(.system(size: 17, weight: .bold))
                    .foregroundColor(gold.opacity((0.35 + 0.4 * abs(sin(t * 2 + Double(i)))) * Double(intensity))), at: CGPoint(x: px, y: py))
            }
        } else if name.contains("八卦") || name.contains("镇") {
            let r = min(w, h) * 0.26
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.92)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r)), with: .color(Color(red: 0.14, green: 0.12, blue: 0.12)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 0.5, y: cy - r * 0.5, width: r, height: r)), with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 0.5, y: cy - r * 0.5, width: r, height: r)), with: .color(.white.opacity(0)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 0.16, y: cy - r * 0.66, width: r * 0.32, height: r * 0.32)), with: .color(Color(red: 0.14, green: 0.12, blue: 0.12)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 0.16, y: cy + r * 0.34, width: r * 0.32, height: r * 0.32)), with: .color(.white))
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(gold), lineWidth: 4)
        } else if name.contains("祝香") || name.contains("土地") {
            drawIncenseAndCandles(ctx, w, h * 1.12, t, name)
        } else if name.contains("桃木剑") || name.contains("关帝") {
            let ang = CGFloat(sin(t * (casting ? 3.2 : 1.2))) * 0.35
            let tip = CGPoint(x: cx + sin(ang) * h * 0.42, y: cy - cos(ang) * h * 0.42)
            line(CGPoint(x: cx, y: h * 0.82), tip, Color(red: 0.92, green: 0.95, blue: 0.98), 7)
            line(CGPoint(x: cx - 34, y: h * 0.74), CGPoint(x: cx + 34, y: h * 0.74), gold, 6)
            for k in 0..<3 {
                ctx.stroke(Path { p in p.addArc(center: CGPoint(x: cx, y: h * 0.82), radius: h * (0.30 + 0.09 * CGFloat(k)), startAngle: Angle(degrees: -125.0), endAngle: Angle(degrees: -55.0), clockwise: false) },
                           with: .color(gold.opacity(0.5 * Double(intensity))), lineWidth: 3)
            }
        } else if name.contains("安神") {
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.68, y: h * 0.10, width: min(w, h) * 0.20, height: min(w, h) * 0.20)),
                     with: .color(Color(red: 0.98, green: 0.94, blue: 0.78)))
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.73, y: h * 0.08, width: min(w, h) * 0.18, height: min(w, h) * 0.18)),
                     with: .color(artColor(hue, 0.65, 0.30)))
            for i in 0..<24 {
                let px = w * rng.next(), py = h * rng.next()
                ctx.draw(Text("★").font(.system(size: 13 + rng.next() * 12))
                    .foregroundColor(gold.opacity((0.3 + 0.6 * abs(sin(t * 2.6 + Double(i) * 2))) * Double(intensity))), at: CGPoint(x: px, y: py))
            }
        } else {
            // 金光/平安/太岁/出行：金光粒子升腾加扩散圈
            for i in 0..<44 {
                let seed = rng.next()
                let prog = (t * (casting ? 0.16 : 0.06) + Double(seed)).truncatingRemainder(dividingBy: 1)
                let px = w * rng.next() + CGFloat(sin(t * 1.9 + Double(i) * 2.7)) * 15
                let py = h * CGFloat(1 - prog)
                let rr: CGFloat = casting ? 3.6 : 2.2
                ctx.fill(Path(ellipseIn: CGRect(x: px - rr, y: py - rr, width: rr * 2, height: rr * 2)),
                         with: .color(gold.opacity(0.92 * (1 - prog) * Double(intensity))))
            }
            for k in 0..<3 {
                let prog = (t * (casting ? 0.65 : 0.25) + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                let r = min(w, h) * 0.48 * CGFloat(prog)
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                           with: .color(gold.opacity(0.8 * (1 - prog) * Double(intensity))), lineWidth: 3)
            }
        }
        // 法术名牌
        let plaqueW = min(w * 0.86, CGFloat(name.count) * w * 0.085 + 30)
        ctx.fill(Path(roundedRect: CGRect(x: cx - plaqueW / 2, y: h * 0.945 - 15, width: plaqueW, height: 30), cornerRadius: 7),
                 with: .color(Color.black.opacity(0.62)))
        ctx.stroke(Path(roundedRect: CGRect(x: cx - plaqueW / 2, y: h * 0.945 - 15, width: plaqueW, height: 30), cornerRadius: 7),
                   with: .color(gold), lineWidth: 1.5)
        ctx.draw(Text(name).font(.system(size: min(17, w * 0.075), weight: .bold)).foregroundColor(Color(red: 1, green: 0.90, blue: 0.55)),
                 at: CGPoint(x: cx, y: h * 0.945))
    }
}

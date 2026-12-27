import SwiftUI
import Foundation
import UIKit

// 淑楠法术 1.0 / 构建1：五雷、金光、招财、净心等法术特效动画，阵盘转动金光粒子，做法解析重点十二段。
// 只写祈福镇宅防护解法，整人害人做法咒语不写。

struct SpellItem: Identifiable {
    var name: String
    var category: String
    var art: String
    var mantra: String
    var use: String
    var id: String { category + "|" + name }
}

let spellItems: [SpellItem] = [
    SpellItem(name: "五雷护身法", category: "雷法", art: "wulei", mantra: "五雷猛将，火电威光，护我身形，急急如律令", use: "夜行、犯煞、身弱时护身镇煞"),
    SpellItem(name: "金光护体咒", category: "护身", art: "jinguang", mantra: "天地玄宗，万炁本根，金光速现，覆护真人", use: "出门护身、净身护体、安神定心"),
    SpellItem(name: "净心神咒", category: "净心", art: "jingxin", mantra: "太上台星，应变无停，净心净口，急急如律令", use: "心烦意乱、画符念咒前净心"),
    SpellItem(name: "净口神咒", category: "净心", art: "jingxin", mantra: "丹朱口神，吐秽除氛，净口净舌，急急如律令", use: "念咒做法前净口"),
    SpellItem(name: "净身神咒", category: "净心", art: "jingxin", mantra: "灵宝天尊，安慰身形，净身净体，急急如律令", use: "沐浴后、做法前净身"),
    SpellItem(name: "招财进宝法", category: "招财", art: "zhaocai", mantra: "五路财神，招财进宝，财源广进，急急如律令", use: "开店开业、守财聚财、财位催旺"),
    SpellItem(name: "五路财神法", category: "招财", art: "caishen", mantra: "东路招宝，南路纳珍，西路招财，北路利市，中路玄坛", use: "生意求财、五方来财"),
    SpellItem(name: "平安护身法", category: "平安", art: "fu1", mantra: "平安护身，百邪不侵，出入平安，急急如律令", use: "出行随身、家人平安"),
    SpellItem(name: "镇宅安宅法", category: "镇宅", art: "pixiu", mantra: "镇宅安宅，家宅安宁，门神护宅，急急如律令", use: "新房入住、家宅不安、门对煞气"),
    SpellItem(name: "文昌启智法", category: "文昌", art: "wenchang", mantra: "文昌帝君，启智开慧，文思泉涌，急急如律令", use: "考试学业、写作考证"),
    SpellItem(name: "和合姻缘法", category: "姻缘", art: "yuelao", mantra: "月老红线，和合姻缘，夫妻和睦，急急如律令", use: "夫妻和睦、求姻缘增人缘"),
    SpellItem(name: "驱邪破煞法", category: "驱邪", art: "zhongkui", mantra: "钟馗天师，驱邪破煞，百邪退散，急急如律令", use: "犯煞、防小人、夜行不安"),
    SpellItem(name: "安神定魄法", category: "安神", art: "guanyin", mantra: "观音菩萨，安神定魄，心安神宁，急急如律令", use: "睡眠不安、心神不宁"),
    SpellItem(name: "太岁化解法", category: "太岁", art: "fu7", mantra: "值年太岁，化解冲刑，平安顺遂，急急如律令", use: "犯太岁年份化解"),
    SpellItem(name: "关帝护法法", category: "护法", art: "guandi", mantra: "关圣帝君，忠义护法，斩妖除魔，急急如律令", use: "护宅护店、防小人化官非"),
    SpellItem(name: "八卦镇煞法", category: "镇煞", art: "baguajing", mantra: "八卦镇煞，乾坤定位，煞气退散，急急如律令", use: "路冲、尖角煞、反弓煞对面"),
    SpellItem(name: "桃木剑护身法", category: "护身", art: "taomujian", mantra: "桃木为剑，斩邪护身，百鬼不侵，急急如律令", use: "随身护身、挂门后镇宅"),
    SpellItem(name: "文昌塔催旺法", category: "文昌", art: "wenchangta", mantra: "文昌塔镇，文运昌隆，步步高升，急急如律令", use: "书桌文昌位催旺学业事业"),
    SpellItem(name: "雷祖召雷法", category: "雷法", art: "wulei", mantra: "九天应元雷声普化天尊，五雷号令，急急如律令", use: "雷法科仪、镇煞驱邪"),
    SpellItem(name: "金光净坛法", category: "净坛", art: "jinguang", mantra: "金光净坛，秽气消散，坛场清净，急急如律令", use: "设坛做法前净坛"),
    SpellItem(name: "净天地神咒", category: "净坛", art: "jingxin", mantra: "天地自然，秽炁分散，净天地净，急急如律令", use: "净宅净坛、搬家入住"),
    SpellItem(name: "祝香神咒", category: "科仪", art: "caishen", mantra: "道由心学，心假香传，香焚玉炉，心存帝前", use: "上香祝祷、请神科仪"),
    SpellItem(name: "土地安宅法", category: "镇宅", art: "fu8", mantra: "土地公公，安宅护家，家宅平安，急急如律令", use: "安宅、动土、乔迁"),
    SpellItem(name: "出行平安法", category: "平安", art: "fu6", mantra: "出行平安，路神护佑，一路顺风，急急如律令", use: "长途出行、车行水路")
]

let spellCategories: [String] = {
    var out: [String] = []
    for s in spellItems where !out.contains(s.category) { out.append(s.category) }
    return out
}()

// 法术特效：真图底加阵盘转动、金光粒子升腾、雷光闪烁、光圈扩散，点施展触发一轮
struct SpellEffectView: View {
    var spell: SpellItem
    var casting: Bool
    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                RealArt(name: spell.art, label: spell.name)
                Canvas { ctx, size in
                    let w = size.width, h = size.height, cx = w / 2, cy = h / 2
                    let gold = Color(red: 1.0, green: 0.82, blue: 0.30)
                    // 阵盘双圈转动刻度
                    for ring in 0..<2 {
                        let r = min(w, h) * (ring == 0 ? 0.42 : 0.33)
                        let dir: Double = ring == 0 ? 1 : -1
                        for i in 0..<24 {
                            let a = Double(i) / 24 * 2 * Double.pi + t * 0.5 * dir
                            let p1 = CGPoint(x: cx + CGFloat(cos(a)) * r, y: cy + CGFloat(sin(a)) * r)
                            let p2 = CGPoint(x: cx + CGFloat(cos(a)) * (r - 12), y: cy + CGFloat(sin(a)) * (r - 12))
                            var p = Path(); p.move(to: p1); p.addLine(to: p2)
                            ctx.stroke(p, with: .color(gold.opacity(casting ? 0.95 : 0.45)), lineWidth: 2.4)
                        }
                        ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                                   with: .color(gold.opacity(casting ? 0.8 : 0.35)), lineWidth: 1.6)
                    }
                    // 金光粒子升腾，随机飘不固定
                    for i in 0..<42 {
                        let seed = Double((i * 37) % 100) / 100
                        let speed = 0.05 + seed * 0.08
                        let prog = (t * speed + seed).truncatingRemainder(dividingBy: 1)
                        let x = w * CGFloat(seed) + CGFloat(sin(t * 1.7 + seed * 20)) * 14
                        let y = h * CGFloat(1 - prog)
                        let rr: CGFloat = casting ? 3.4 : 2.0
                        ctx.fill(Path(ellipseIn: CGRect(x: x - rr, y: y - rr, width: rr * 2, height: rr * 2)),
                                 with: .color(gold.opacity((casting ? 0.95 : 0.5) * (1 - prog))))
                    }
                    // 施展时雷光金光扩散圈
                    if casting {
                        for k in 0..<3 {
                            let prog = (t * 0.7 + Double(k) / 3).truncatingRemainder(dividingBy: 1)
                            let r = min(w, h) * 0.48 * CGFloat(prog)
                            ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)),
                                       with: .color(gold.opacity(0.85 * (1 - prog))), lineWidth: 3)
                        }
                        if spell.category == "雷法" || spell.category == "驱邪" {
                            for k in 0..<3 {
                                let x0 = cx + CGFloat(k - 1) * w * 0.22 + CGFloat(sin(t * 13 + Double(k) * 7)) * 8
                                var p = Path(); p.move(to: CGPoint(x: x0, y: 0))
                                p.addLine(to: CGPoint(x: x0 - 16, y: h * 0.38))
                                p.addLine(to: CGPoint(x: x0 + 10, y: h * 0.42))
                                p.addLine(to: CGPoint(x: x0 - 8, y: h * 0.78))
                                ctx.stroke(p, with: .color(Color(red: 0.75, green: 0.88, blue: 1.0).opacity(0.9)), lineWidth: 3)
                            }
                        }
                    }
                }
            }
        }
    }
}

struct SpellDetailView: View {
    var spell: SpellItem
    @State private var casting = false
    @State private var count = 0
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SpellEffectView(spell: spell, casting: casting).frame(height: 420)
                Text(spell.name).font(.title2.bold()).foregroundColor(.yellow)
                Text("\(spell.category) · \(spell.use)").font(.subheadline).foregroundColor(.gray)
                BigYellowButton(title: casting ? "施展中，金光阵盘转动" : "施展法术") {
                    casting = true
                    count += 1
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4) { casting = false }
                }
                if count > 0 { Text("已施展 \(count) 次，自己记数").font(.footnote).foregroundColor(.gray) }
                spellSections
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle(spell.name)
        .navigationBarTitleDisplayMode(.inline)
    }
    var spellSections: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("重点解析").font(.title3.bold()).foregroundColor(.yellow)
            row("一、含义", "「\(spell.name)」属\(spell.category)类，核心所求：\(spell.use)。先认分类对号，再看咒句对应用途。")
            row("二、起源", "法术源于道教科仪与民间法脉，雷法、金光、净心净口净身八大神咒、正一灵宝科仪成套流传，名目咒句做法禁忌保留完整。")
            row("三、流派", "正一雷法重讳字敕令，灵宝重云篆科仪，上清重存思星斗，民间闾山梅山辰州重敕令律令。本法按\(spell.category)类规矩走。")
            row("四、结构", "净坛净心在前，请神敕令居中，咒句核心，罡步手诀配合，急急如律令收尾，送神谢神结尾。")
            row("五、咒语", "本法咒句：「\(spell.mantra)」。净手净口默念所求，咒句与用途对应，不串用别类咒。")
            row("六、做法", "备香烛净水，净手净口净心，面朝清净方位。先净心净口净身三咒，再念本法咒句三遍或七遍，观想金光阵盘护身，最后急急如律令收尾。")
            row("七、用法", spell.use + "。施展时点施展法术看特效动画，配合默念咒句，心诚专注。")
            row("八、禁忌", "忌酒后怒时、不洁、污秽场所施展；忌拿法术整人害人敛财；治病安胎类不替代看病产检，忌停药。")
            row("九、人群", "适合心有所求、求平安顺遂的人，按分类对号入座：招财对生意，文昌对学业，镇宅对家宅。")
            row("十、副作用", "香烛注意防火通风；心理依赖、破财买贵法器、耽误看病是真风险，现实问题先处理现实。")
            row("十一、注意事项", "咒句念清不念错，次数三遍七遍为常；施展后心态放平，该做的事照做，不坐等天上掉馅饼。")
            row("十二、总结", "「\(spell.name)」重点三句：分类对号、咒句对应用途、做法禁忌照做。")
        }
    }
    func row(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline).foregroundColor(.yellow)
            Text(text).font(.subheadline)
        }
    }
}

struct FashuView: View {
    @State private var query = ""
    @State private var category = "全部"
    var filtered: [SpellItem] {
        spellItems.filter { s in
            (category == "全部" || s.category == category) &&
            (query.isEmpty || s.name.contains(query) || s.category.contains(query) || s.use.contains(query) || s.mantra.contains(query))
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                TextField("搜法术、分类、用途、咒句", text: $query)
                    .textFieldStyle(.roundedBorder)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["全部"] + spellCategories, id: \.self) { c in
                            Button(c) { category = c }
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(category == c ? Color(red: 0.85, green: 0.58, blue: 0.14) : Color.white.opacity(0.12))
                                .foregroundColor(category == c ? .black : .white).cornerRadius(16)
                        }
                    }
                }
                Text("法术基础 \(spellItems.count) 种，点法术进单独窗口施展看特效").font(.footnote).foregroundColor(.gray)
                ForEach(filtered) { s in
                    NavigationLink(destination: SpellDetailView(spell: s)) {
                        Card {
                            HStack(spacing: 12) {
                                RealArt(name: s.art).frame(width: 84, height: 84)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(s.name).font(.headline).foregroundColor(.yellow)
                                    Text("\(s.category) · \(s.use)").font(.subheadline).foregroundColor(.gray)
                                    Text(s.mantra).font(.footnote).foregroundColor(.gray).lineLimit(1)
                                }
                                Spacer()
                                Text("施展").foregroundColor(Color(red: 0.92, green: 0.68, blue: 0.24))
                            }
                        }
                    }.buttonStyle(.plain)
                }
                if filtered.isEmpty { Text("没搜到，换个词试试").foregroundColor(.gray) }
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("淑楠法术")
        .navigationBarTitleDisplayMode(.inline)
    }
}

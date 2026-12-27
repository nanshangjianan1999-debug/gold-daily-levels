import SwiftUI
import Foundation
import UIKit
import Photos
import AudioToolbox

// 淑楠供奉 1.0 / 构建1：神明大全、供奉上香、请神科仪、每日一符、念咒木鱼、许愿还愿。
// 神明基础名目逐位收录，组合供奉按神明乘供品乘时辰乘心愿乘坛式乘香型无限组合自动起名，基础与组合分开计数。
// 供奉计数只记自己上香次数，免费无价格。整人害人做法不写，只写祈福镇宅防护解法。

struct GodItem: Identifiable {
    var name: String
    var category: String
    var duty: String
    var id: String { category + "|" + name }
}

// 神明基础名目：高真、财神、八仙、星宿、太岁、民间、祖师、佛菩萨、罗汉、地府、山川
let godBaseData: [(String, [String], String)] = [
    ("道教高真", ["元始天尊","灵宝天尊","道德天尊","玉皇大帝","紫微大帝","勾陈大帝","后土皇地祇","东极青华大帝","南极长生大帝","真武大帝","东岳大帝","酆都大帝","雷祖九天应元雷声普化天尊","斗姆元君","王母娘娘","九天玄女","碧霞元君","文昌帝君","关圣帝君","吕祖纯阳帝君","三官大帝天官","三官大帝地官","三官大帝水官","青灵始老君","丹灵真老君","皓灵皇老君","玄灵黄老君","五灵玄老君"], "统御诸天、赐福赦罪、解厄消灾"),
    ("财神", ["赵公明玄坛真君","东路招宝天尊萧升","南路纳珍天尊曹宝","西路招财使者陈九公","北路利市仙官姚少司","中路武财神关羽","文财神比干","文财神范蠡","财神刘海蟾","财神端木赐","财神李诡祖","增福财神韩毒龙","五路财神","福禄寿三星福星","福禄寿三星禄星","福禄寿三星寿星"], "招财进宝、守财聚财、生意兴隆"),
    ("八仙", ["铁拐李","汉钟离","张果老","吕洞宾","何仙姑","蓝采和","韩湘子","曹国舅"], "八仙过海、各显神通、福寿康宁"),
    ("星宿", ["北斗贪狼星君","北斗巨门星君","北斗禄存星君","北斗文曲星君","北斗廉贞星君","北斗武曲星君","北斗破军星君","南斗司命星君","南斗司禄星君","南斗延寿星君","南斗益算星君","南斗度厄星君","南斗上生星君","角木蛟星君","亢金龙星君","氐土貉星君","房日兔星君","心月狐星君","尾火虎星君","箕水豹星君","斗木獬星君","牛金牛星君","女土蝠星君","虚日鼠星君","危月燕星君","室火猪星君","壁水貐星君","奎木狼星君","娄金狗星君","胃土雉星君","昴日鸡星君","毕月乌星君","觜火猴星君","参水猿星君","井木犴星君","鬼金羊星君","柳土獐星君","星日马星君","张月鹿星君","翼火蛇星君","轸水蚓星君","太阳星君","太阴星君","金德星君","木德星君","水德星君","火德星君","土德星君"], "星斗定位、消灾解厄、延寿增福"),
    ("民间神明", ["土地公","土地婆","城隍爷","灶君","门神神荼","门神郁垒","门神秦琼","门神尉迟恭","钟馗天师","月老","魁星","泰山石敢当","天后妈祖","临水夫人陈靖姑","保生大帝吴夲","广泽尊王","清水祖师","三山国王","开漳圣王陈元光","黄大仙","送子娘娘","注生娘娘","眼光娘娘","痘神","花神","蚕神嫘祖","茶神陆羽","酒神杜康","床神床母","厕神紫姑","井神","山神","河伯","龙王爷","东海龙王敖广","南海龙王敖钦","西海龙王敖闰","北海龙王敖顺","东岳泰山神","南岳衡山神","中岳嵩山神","西岳华山神","北岳恒山神"], "护宅安民、保境安民、风调雨顺"),
    ("祖师先贤", ["张道陵天师","葛洪仙翁","陶弘景真人","王重阳祖师","丘处机真人","张三丰祖师","许逊真君","萨守坚真人","王灵官","马元帅","赵元帅","温元帅","关元帅","药王孙思邈","神医华佗","鲁班祖师","孔子先师","孟子亚圣","朱熹文公","岳飞武穆王","包公包拯","海瑞海青天"], "祖师护佑、技艺传承、文运昌隆"),
    ("佛菩萨", ["释迦牟尼佛","阿弥陀佛","药师佛","大日如来","弥勒佛","观音菩萨","千手观音","地藏王菩萨","普贤菩萨","文殊菩萨","大势至菩萨","虚空藏菩萨","准提菩萨","韦陀菩萨","伽蓝菩萨","不动明王"], "慈悲度众、消灾延寿、智慧增长"),
    ("罗汉", ["降龙罗汉","伏虎罗汉","长眉罗汉","布袋罗汉","芭蕉罗汉","过江罗汉","骑象罗汉","坐鹿罗汉","举钵罗汉","托塔罗汉","静坐罗汉","挖耳罗汉","看门罗汉","探手罗汉","开心罗汉","笑狮罗汉","沉思罗汉","欢喜罗汉"], "护法安僧、降妖伏虎、福田广种"),
    ("四大天王", ["东方持国天王","南方增长天王","西方广目天王","北方多闻天王"], "风调雨顺、护国安民"),
    ("护法神将", ["六甲神王文卿","六甲神展子江","六甲神扈文长","六甲神卫玉卿","六甲神孟非卿","六甲神明文章","六丁神司马卿","六丁神崔石卿","六丁神石叔通","六丁神臧文公","六丁神张文通","六丁神赵子玉","值年功曹李丙","值月功曹黄承乙","值日功曹周登","值时功曹刘洪","金头揭谛","银头揭谛","波罗揭谛","波罗僧揭谛","摩诃揭谛","北斗左辅星君","北斗右弼星君"], "护法护身、趋吉避凶、科仪召请"),
    ("地府神明", ["秦广王","楚江王","宋帝王","五官王","阎罗王","卞城王","泰山王","都市王","平等王","转轮王","黑无常","白无常","牛头","马面","孟婆","判官崔珏","日游神","夜游神"], "赏善罚恶、超度亡魂、因果分明")
]

let godTaiSui: [GodItem] = {
    var out: [GodItem] = []
    for i in 0..<60 {
        let gz = stems[i % 10] + branches[i % 12]
        out.append(GodItem(name: gz + "太岁神君", category: "六十甲子太岁", duty: "值年太岁、化太岁、保平安"))
    }
    return out
}()

let allGods: [GodItem] = {
    var out: [GodItem] = []
    var seen = Set<String>()
    for (cat, names, duty) in godBaseData {
        for n in names where !seen.contains(n) {
            seen.insert(n)
            out.append(GodItem(name: n, category: cat, duty: duty))
        }
    }
    for g in godTaiSui where !seen.contains(g.name) { out.append(g) }
    return out
}()

let godCategories: [String] = {
    var out: [String] = []
    for g in allGods where !out.contains(g.category) { out.append(g.category) }
    return out
}()

// 历史人物生平：出生地、岁数、历程写实；神话人物写信仰发源，不编出生地
struct GodBio { var origin: String; var birth: String; var age: String; var story: String; var cause: String; var become: String }
let godBios: [String: GodBio] = [
    "关圣帝君": GodBio(origin: "山西运城解州关帝庙为祖庙，信仰遍及全国", birth: "山西运城解州，关羽", age: "公元160年至219年，享年59岁", story: "关羽字云长，桃园结义、温酒斩华雄、过五关斩六将、单刀赴会，忠义贯日月。", cause: "忠义仁勇，护主护民，百姓感念其义。", become: "历代封号累进，清代封关圣大帝，武财神、伽蓝菩萨同尊。"),
    "天后妈祖": GodBio(origin: "福建莆田湄洲岛妈祖祖庙，信仰随海商传遍沿海", birth: "福建莆田湄洲，姓林名默", age: "公元960年至987年，享年28岁", story: "林默自幼聪慧，通晓医术，常救海难渔民，羽化后屡显灵护航。", cause: "救人于海上风浪，渔民海商感恩立庙。", become: "宋封夫人、妃，清封天后，称天上圣母。"),
    "药王孙思邈": GodBio(origin: "陕西铜川药王山", birth: "陕西铜川耀州", age: "公元541年至682年，传说享年141岁", story: "著《千金要方》，倡大医精诚，行医乡里、救人无数。", cause: "医术高明、医德高尚，百姓尊为药王。", become: "后世立庙供奉，称药王真人。"),
    "神医华佗": GodBio(origin: "安徽亳州华祖庵", birth: "安徽亳州", age: "约公元145年至208年", story: "创麻沸散、五禽戏，外科圣手，刮骨疗毒传为佳话。", cause: "医术通神、救死扶伤。", become: "后世尊为外科鼻祖，立庙供奉。"),
    "鲁班祖师": GodBio(origin: "山东滕州鲁班故里，木工行业祖师", birth: "山东滕州，公输班", age: "公元前507年至前444年", story: "发明锯、刨、墨斗、云梯，营造技艺开宗立派。", cause: "巧夺天工，惠及百工。", become: "木工、建筑行业奉为祖师，营造安宅供奉。"),
    "孔子先师": GodBio(origin: "山东曲阜孔庙", birth: "山东曲阜", age: "公元前551年至前479年，享年72岁", story: "创儒家学说，有教无类，周游列国，删述六经。", cause: "万世师表，文运所系。", become: "历代封至圣先师，文庙供奉，学子拜谒。"),
    "岳飞武穆王": GodBio(origin: "河南汤阴岳飞庙、杭州岳王庙", birth: "河南汤阴", age: "公元1103年至1142年，享年39岁", story: "精忠报国，郾城大捷，岳家军冻死不拆屋、饿死不掳掠。", cause: "忠勇报国，百姓感念。", become: "追封武穆王，民间尊为护国神明。"),
    "包公包拯": GodBio(origin: "安徽合肥包公祠", birth: "安徽合肥", age: "公元999年至1062年，享年63岁", story: "铁面无私，断案如神，铡美案传为佳话。", cause: "清廉公正，为民伸冤。", become: "民间尊为包青天，城隍、阎罗信仰中常现其名。"),
    "张道陵天师": GodBio(origin: "江西龙虎山天师府，四川青城山", birth: "江苏丰县", age: "公元34年至156年，传说享年122岁", story: "创正一盟威之道，作道书二十四篇，龙虎山炼丹。", cause: "开道教正一派，符箓科仪传世。", become: "尊为张天师，子孙世袭天师府。"),
    "吕洞宾": GodBio(origin: "山西芮城永乐宫，吕祖信仰遍及全国", birth: "山西芮城，吕岩字洞宾", age: "公元796年生，羽化年代传说不一", story: "黄粱一梦悟道，剑术通神，扶危济困，八仙之首。", cause: "度人济世，剑斩蛟龙。", become: "全真五祖之一，尊吕祖纯阳帝君。"),
    "吕祖纯阳帝君": GodBio(origin: "山西芮城永乐宫", birth: "山西芮城，吕岩字洞宾", age: "公元796年生，羽化年代传说不一", story: "黄粱一梦悟道，扶危济困，八仙之首。", cause: "度人济世。", become: "全真五祖之一，尊纯阳帝君。"),
    "文昌帝君": GodBio(origin: "四川梓潼七曲山文昌宫", birth: "传说张亚子，四川梓潼", age: "神话人物，信仰始于晋代", story: "张亚子战死护民，显灵佑文运，科举学子必拜。", cause: "护民佑文，学子感念。", become: "元封文昌帝君，主天下文运功名。"),
    "钟馗天师": GodBio(origin: "陕西终南山，钟馗故里", birth: "传说陕西终南山，唐代举子", age: "唐代传说人物", story: "唐玄宗梦钟馗捉鬼，吴道子绘像镇宅，驱邪第一。", cause: "捉鬼驱邪，护宅安民。", become: "尊为驱魔真君、天师钟馗，端午悬像。"),
    "赵公明玄坛真君": GodBio(origin: "陕西周至赵公明故里，四川青城山", birth: "传说陕西周至", age: "神话人物，商周传说", story: "封神演义中为截教仙人，封金龙如意正一龙虎玄坛真君，统领招宝纳珍招财利市四神。", cause: "掌管天下财源，公平交易。", become: "五路财神之首，武财神。"),
    "临水夫人陈靖姑": GodBio(origin: "福建福州下渡临水宫", birth: "福建福州，姓陈名靖姑", age: "公元767年至791年，传说享年24岁", story: "学法闾山，斩蛇救产妇，护佑妇女儿童。", cause: "救产护婴，妇女感恩。", become: "封临水夫人、顺天圣母，闾山派祖师。"),
    "保生大帝吴夲": GodBio(origin: "福建漳州白礁慈济宫", birth: "福建漳州，吴夲字华基", age: "公元979年至1036年，享年57岁", story: "行医济世，点龙眼医虎喉，医术通神。", cause: "救人无数，百姓立庙。", become: "封保生大帝，闽台信仰盛行。"),
    "开漳圣王陈元光": GodBio(origin: "福建漳州威惠庙", birth: "河南固始", age: "公元657年至711年，享年54岁", story: "开漳建州，安抚百姓，漳州开基祖。", cause: "开疆安民，百姓感念。", become: "封开漳圣王，漳州及海外漳籍人供奉。"),
    "丘处机真人": GodBio(origin: "山东栖霞，北京白云观", birth: "山东栖霞", age: "公元1148年至1227年，享年79岁", story: "全真七子之首，万里西行谒成吉思汗，一言止杀。", cause: "劝止杀戮，救民无数。", become: "全真龙门派祖师，长春真人。"),
    "张三丰祖师": GodBio(origin: "湖北武当山", birth: "传说辽东或福建邵武，年代不一", age: "元明传说人物，享年传说逾百岁", story: "创太极拳，武当内家拳开山，修道养生。", cause: "武道双修，惠及后世。", become: "武当派祖师，尊通微显化真人。"),
    "范蠡": GodBio(origin: "河南南阳，江苏无锡蠡湖", birth: "河南南阳", age: "公元前536年至前448年", story: "助越灭吴，功成身退，经商致富三散家财，陶朱公。", cause: "经商有道，富而好施。", become: "文财神，商人供奉。"),
    "茶神陆羽": GodBio(origin: "湖北天门陆羽故里", birth: "湖北天门", age: "公元733年至804年，享年71岁", story: "著《茶经》，茶道开山。", cause: "茶学开宗，惠及茶人。", become: "尊为茶圣、茶神，茶行供奉。")
]

func godBio(_ g: GodItem) -> GodBio {
    if let b = godBios[g.name] { return b }
    let origin: String
    switch g.category {
    case "道教高真": origin = "道教神仙谱系，宫观供奉遍及全国"
    case "财神": origin = "民间财神信仰，商铺家中供奉"
    case "八仙": origin = "唐宋八仙传说，蓬莱八仙过海"
    case "星宿": origin = "古代星宿崇拜，道教星斗科仪"
    case "六十甲子太岁": origin = "干支纪年太岁信仰，道观太岁殿"
    case "民间神明": origin = "民间信仰，村庙家宅供奉"
    case "祖师先贤": origin = "行业祖师与先贤崇拜"
    case "佛菩萨": origin = "佛教信仰，寺院供奉"
    case "罗汉": origin = "佛教十八罗汉信仰，寺院罗汉堂"
    case "四大天王": origin = "佛教护法，寺院天王殿"
    case "地府神明": origin = "民间地府信仰，城隍庙东岳庙"
    default: origin = "传统神明信仰"
    }
    return GodBio(origin: origin,
                  birth: "神话人物，信仰发源见发源地",
                  age: "神话年代，信仰传承至今",
                  story: "「\(g.name)」在\(g.category)中主\(g.duty)。民间传说与科仪经典中屡有记载，宫观庙宇立像供奉，香火不断。",
                  cause: "护佑一方、赐福消灾，百姓感念立庙供奉。",
                  become: "历代封号累进，入神仙谱系，享人间香火。")
}

func godMantra(_ g: GodItem) -> String {
    let s = g.name + g.category + g.duty
    if s.contains("财") { return "天官赐福，财源广进，五路财神，招宝纳珍，急急如律令。" }
    if s.contains("文昌") || s.contains("文曲") || s.contains("魁星") || s.contains("孔子") { return "文昌帝君，开启智慧，功名成就，笔下生花，急急如律令。" }
    if s.contains("月老") || s.contains("和合") { return "月老牵线，姻缘和合，夫妻恩爱，百年好合，急急如律令。" }
    if s.contains("妈祖") || s.contains("龙王") || s.contains("河伯") { return "天后圣母，护佑航行，风平浪静，平安归来，急急如律令。" }
    if s.contains("观音") || s.contains("菩萨") || s.contains("佛") { return "南无大慈大悲观世音菩萨，救苦救难，消灾延寿。" }
    if s.contains("钟馗") || s.contains("门神") || s.contains("天王") { return "钟馗天师，驱邪镇煞，妖魔退散，家宅平安，急急如律令。" }
    if s.contains("太岁") { return "值年太岁，化煞保平安，趋吉避凶，急急如律令。" }
    if s.contains("土地") || s.contains("城隍") || s.contains("灶") { return "土地公公，保境安民，五谷丰登，家宅平安，急急如律令。" }
    if s.contains("雷") { return "九天应元雷声普化天尊，五雷正法，驱邪镇煞，急急如律令。" }
    if s.contains("药") || s.contains("华佗") || s.contains("保生") { return "药王真人，祛病延年，身体康健，急急如律令。" }
    return "奉请\(g.name)，赐福消灾，平安顺遂，急急如律令。"
}

let offeringKinds = ["上香三炷","供灯一对","供果五样","供花一束","供清水一杯","供茶三杯","供酒三杯","烧金纸一叠","供糕点一盘","供元宝一对","供红绳一条","供平安符一道"]
let offeringHours = ["子时","丑时","寅时","卯时","辰时","巳时","午时","未时","申时","酉时","戌时","亥时"]
let offeringWishes = ["平安","招财","文昌","和合","健康","延寿","出行平安","事业顺遂","求子添丁","镇宅安宅"]
let altarStyles = ["红木神龛","铜制神龛","石雕神龛","金漆神龛","壁挂神龛","案台供奉","庙宇正殿","家中神台"]
let incenseKinds = ["檀香","沉香","柏香","艾草香","线香","盘香","塔香","竹签香"]

// 神像场景图：神龛、光圈、神像、供桌、香炉青烟、红烛，按神明类别变袍色冠式持物
struct GodArt: View {
    var god: GodItem
    var seed: Int = 0
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, cx = w / 2
            let gold = Color(red: 0.96, green: 0.76, blue: 0.30)
            let red = Color(red: 0.82, green: 0.14, blue: 0.07)
            let cream = Color(red: 0.98, green: 0.90, blue: 0.68)
            let robeColors: [Color] = [Color(red: 0.72, green: 0.16, blue: 0.08), Color(red: 0.16, green: 0.30, blue: 0.62),
                                       Color(red: 0.18, green: 0.48, blue: 0.30), Color(red: 0.52, green: 0.20, blue: 0.58),
                                       Color(red: 0.85, green: 0.58, blue: 0.14), Color(red: 0.92, green: 0.88, blue: 0.80)]
            let robe = robeColors[Int(seedHash(god.name + String(seed)) % UInt64(robeColors.count))]
            func line(_ pts: [CGPoint], _ c: Color, _ lw: CGFloat) {
                var p = Path(); p.move(to: pts[0])
                for q in pts.dropFirst() { p.addLine(to: q) }
                ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            }
            func circ(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: Color, fill: Bool = true) {
                let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                if fill { ctx.fill(Path(ellipseIn: rect), with: .color(c)) }
                else { ctx.stroke(Path(ellipseIn: rect), with: .color(c), lineWidth: 2.4) }
            }
            // 背景庙宇深色加光圈
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                     with: .linearGradient(Gradient(colors: [Color(red: 0.20, green: 0.11, blue: 0.05), Color(red: 0.08, green: 0.04, blue: 0.02)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            circ(cx, h * 0.34, w * 0.30, gold.opacity(0.28))
            circ(cx, h * 0.34, w * 0.30, gold, fill: false)
            circ(cx, h * 0.34, w * 0.24, gold.opacity(0.6), fill: false)
            // 神龛柱楣
            ctx.fill(Path(CGRect(x: w * 0.08, y: h * 0.06, width: w * 0.84, height: h * 0.05)), with: .color(red))
            ctx.fill(Path(CGRect(x: w * 0.08, y: h * 0.06, width: w * 0.05, height: h * 0.72)), with: .color(red))
            ctx.fill(Path(CGRect(x: w * 0.87, y: h * 0.06, width: w * 0.05, height: h * 0.72)), with: .color(red))
            // 神像：冠、头、袍、座
            let headY = h * 0.30
            ctx.fill(Path(CGRect(x: cx - w * 0.09, y: headY - h * 0.13, width: w * 0.18, height: h * 0.06)), with: .color(gold))
            line([CGPoint(x: cx - w * 0.16, y: headY - h * 0.10), CGPoint(x: cx + w * 0.16, y: headY - h * 0.10)], gold, 4)
            circ(cx, headY, w * 0.085, Color(red: 0.96, green: 0.80, blue: 0.62))
            circ(cx - w * 0.03, headY - h * 0.01, 2.2, Color(red: 0.15, green: 0.08, blue: 0.04))
            circ(cx + w * 0.03, headY - h * 0.01, 2.2, Color(red: 0.15, green: 0.08, blue: 0.04))
            var robePath = Path()
            robePath.move(to: CGPoint(x: cx - w * 0.10, y: headY + h * 0.07))
            robePath.addLine(to: CGPoint(x: cx + w * 0.10, y: headY + h * 0.07))
            robePath.addLine(to: CGPoint(x: cx + w * 0.24, y: h * 0.68))
            robePath.addLine(to: CGPoint(x: cx - w * 0.24, y: h * 0.68))
            robePath.closeSubpath()
            ctx.fill(robePath, with: .color(robe))
            line([CGPoint(x: cx - w * 0.10, y: headY + h * 0.07), CGPoint(x: cx, y: h * 0.50), CGPoint(x: cx + w * 0.10, y: headY + h * 0.07)], gold, 3)
            circ(cx, h * 0.52, w * 0.055, gold)
            // 持物按神职
            let s = god.name + god.duty
            if s.contains("财") {
                ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.07, y: h * 0.56, width: w * 0.14, height: h * 0.06)), with: .color(gold))
            } else if s.contains("剑") || s.contains("钟馗") || s.contains("关") || s.contains("天王") {
                line([CGPoint(x: cx + w * 0.20, y: h * 0.62), CGPoint(x: cx + w * 0.30, y: h * 0.30)], cream, 5)
            } else if s.contains("观音") || s.contains("菩萨") {
                circ(cx, h * 0.58, w * 0.05, Color(red: 0.95, green: 0.55, blue: 0.65))
                circ(cx - w * 0.06, h * 0.60, w * 0.035, Color(red: 0.95, green: 0.55, blue: 0.65))
                circ(cx + w * 0.06, h * 0.60, w * 0.035, Color(red: 0.95, green: 0.55, blue: 0.65))
            } else {
                ctx.fill(Path(CGRect(x: cx - w * 0.06, y: h * 0.55, width: w * 0.12, height: h * 0.09)), with: .color(cream))
                line([CGPoint(x: cx, y: h * 0.55), CGPoint(x: cx, y: h * 0.64)], red, 2)
            }
            // 莲座供桌
            ctx.fill(Path(CGRect(x: cx - w * 0.28, y: h * 0.68, width: w * 0.56, height: h * 0.05)), with: .color(gold))
            ctx.fill(Path(CGRect(x: w * 0.14, y: h * 0.78, width: w * 0.72, height: h * 0.05)), with: .color(Color(red: 0.42, green: 0.22, blue: 0.08)))
            line([CGPoint(x: w * 0.18, y: h * 0.83), CGPoint(x: w * 0.18, y: h * 0.95)], Color(red: 0.42, green: 0.22, blue: 0.08), 6)
            line([CGPoint(x: w * 0.82, y: h * 0.83), CGPoint(x: w * 0.82, y: h * 0.95)], Color(red: 0.42, green: 0.22, blue: 0.08), 6)
            // 香炉三炷香青烟
            ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.11, y: h * 0.72, width: w * 0.22, height: h * 0.07)), with: .color(Color(red: 0.62, green: 0.42, blue: 0.16)))
            for dx in [-0.05, 0.0, 0.05] {
                line([CGPoint(x: cx + w * CGFloat(dx), y: h * 0.73), CGPoint(x: cx + w * CGFloat(dx), y: h * 0.62)], red, 3)
                circ(cx + w * CGFloat(dx), h * 0.615, 3, Color(red: 1.0, green: 0.55, blue: 0.15))
                var smoke = Path()
                smoke.move(to: CGPoint(x: cx + w * CGFloat(dx), y: h * 0.60))
                smoke.addCurve(to: CGPoint(x: cx + w * CGFloat(dx) + 8, y: h * 0.46),
                               control1: CGPoint(x: cx + w * CGFloat(dx) - 10, y: h * 0.55),
                               control2: CGPoint(x: cx + w * CGFloat(dx) + 12, y: h * 0.50))
                ctx.stroke(smoke, with: .color(cream.opacity(0.55)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            }
            // 红烛供果
            for sx in [0.24, 0.76] {
                ctx.fill(Path(CGRect(x: w * CGFloat(sx) - 5, y: h * 0.68, width: 10, height: h * 0.10)), with: .color(red))
                circ(w * CGFloat(sx), h * 0.655, 5, Color(red: 1.0, green: 0.72, blue: 0.20))
            }
            for dx in [-0.20, 0.20] {
                circ(cx + w * CGFloat(dx), h * 0.75, w * 0.045, Color(red: 0.95, green: 0.55, blue: 0.12))
                circ(cx + w * CGFloat(dx) - 8, h * 0.76, w * 0.035, Color(red: 0.80, green: 0.16, blue: 0.10))
            }
        }
    }
}

struct GodDetailView: View {
    var god: GodItem
    @Environment(\.dismiss) var dismiss
    @State var seed = 0
    @State var shareItems: [Any]? = nil
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    GodArt(god: god, seed: seed).frame(height: 380)
                        .cornerRadius(14)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.92, green: 0.68, blue: 0.24), lineWidth: 2))
                    Text(god.name).font(.title2.bold()).foregroundColor(.yellow)
                    Text("\(god.category) · \(god.duty)").font(.subheadline).foregroundColor(.gray)
                    HStack(spacing: 10) {
                        BigYellowButton(title: "换一种神像") { seed += 1 }
                        BigYellowButton(title: "分享神像") {
                            let renderer = ImageRenderer(content: GodArt(god: god, seed: seed).frame(width: 720, height: 900))
                            if let img = renderer.uiImage { shareItems = [img] }
                        }
                    }
                    godSections
                    Text(disclaimerText).font(.footnote).foregroundColor(.gray)
                }.padding(16)
            }
            .background(WoodBackground().ignoresSafeArea())
            .navigationTitle(god.name)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } } }
            .sheet(isPresented: Binding(get: { shareItems != nil }, set: { if !$0 { shareItems = nil } })) {
                if let items = shareItems { ShareSheet(items: items) }
            }
        }
    }
    var godSections: some View {
        let b = godBio(god)
        let rows: [(String, String)] = [
            ("一、神职含义", "「\(god.name)」属\(god.category)，主\(god.duty)。供奉先认神职对号：求财拜财神、求文运拜文昌、求平安拜\(god.name)按其神职来。"),
            ("二、发源地", b.origin + "。"),
            ("三、出生地", b.birth + "。"),
            ("四、岁数年代", b.age + "。"),
            ("五、人物历程", b.story),
            ("六、因果", b.cause),
            ("七、怎么成神", b.become),
            ("八、供奉供品", "上香三炷、供灯一对、供果五样、清水一杯为常例；\(god.category)供奉讲究洁净新鲜，供品不上桌过夜变质。"),
            ("九、咒语", godMantra(god) + " 念时净手净口，心里默念所求，念三遍或七遍。"),
            ("十、做法用法", "净手净口，点香三炷举至眉心，报姓名住址所求，插香入炉，行礼三拜。神像朝向大门或吉方，高度过人头，不对厕所厨房。"),
            ("十一、禁忌人群", "忌手指神像、忌污秽场所供奉、忌供品变质、忌许愿不还愿。适合求\(god.duty)的人，孕妇儿童老人上香注意防火通风。"),
            ("十二、总结", "「\(god.name)」重点三句：神职对号、供品洁净、心诚行善。许愿记下、还愿勾销，功德自己记。")
        ]
        return VStack(alignment: .leading, spacing: 10) {
            Text("重点解析").font(.title3.bold()).foregroundColor(.yellow)
            ForEach(rows, id: \.0) { r in
                VStack(alignment: .leading, spacing: 3) {
                    Text(r.0).font(.headline).foregroundColor(.yellow)
                    Text(r.1).font(.subheadline)
                }
            }
        }
    }
}

struct GodsView: View {
    @State var search = ""
    @State var category = "全部"
    @State var selected: GodItem? = nil
    var filtered: [GodItem] {
        allGods.filter { g in
            (category == "全部" || g.category == category) &&
            (search.isEmpty || g.name.contains(search) || g.category.contains(search) || g.duty.contains(search))
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("神明大全").font(.title2.bold()).foregroundColor(.yellow)
                Text("神明基础\(allGods.count)位，组合供奉无限种自动起名，基础与组合分开计数。点神明进单独窗口看神像与重点解析。")
                    .font(.subheadline).foregroundColor(.gray)
                TextField("搜索神明、分类、神职", text: $search)
                    .textFieldStyle(.roundedBorder)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["全部"] + godCategories, id: \.self) { c in
                            Button(c) { category = c }
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(category == c ? Color(red: 0.82, green: 0.58, blue: 0.16) : Color.white.opacity(0.12))
                                .foregroundColor(category == c ? .black : .white)
                                .cornerRadius(16)
                        }
                    }
                }
                Text("共\(filtered.count)位").font(.footnote).foregroundColor(.gray)
                LazyVStack(spacing: 10) {
                    ForEach(filtered.prefix(240)) { g in
                        Button { selected = g } label: {
                            Card {
                                HStack(spacing: 12) {
                                    GodArt(god: g).frame(width: 72, height: 88).cornerRadius(8)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(g.name).font(.headline).foregroundColor(.white)
                                        Text("\(g.category) · \(g.duty)").font(.subheadline).foregroundColor(.gray)
                                    }
                                    Spacer()
                                    Text("›").font(.title2.bold()).foregroundColor(Color(red: 0.92, green: 0.68, blue: 0.24))
                                }
                            }
                        }.buttonStyle(.plain)
                    }
                }
                if filtered.count > 240 {
                    Text("先显示前二百四十位，搜索或选分类看其余神明。").font(.footnote).foregroundColor(.gray)
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("神明大全")
        .sheet(item: $selected) { g in GodDetailView(god: g) }
    }
}

// 供奉记录只记自己次数
struct OfferingRecord: Codable, Identifiable {
    var id: String = UUID().uuidString
    var date: Date = Date()
    var title: String
}

struct OfferingView: View {
    @State var godName = "赵公明玄坛真君"
    @State var kindIndex = 0
    @State var wishIndex = 1
    @State var altarIndex = 0
    @State var incenseIndex = 0
    @State var seed = 0
    @State var records: [OfferingRecord] = []
    @State var totalCount = 0
    @State var todayCount = 0
    @State var lastTitle = ""
    var god: GodItem { allGods.first(where: { $0.name == godName }) ?? allGods[0] }
    var hourName: String {
        let h = Calendar(identifier: .gregorian).component(.hour, from: Date())
        return offeringHours[mod((h + 1) / 2, 12)]
    }
    var comboName: String {
        "\(god.name)·\(offeringKinds[kindIndex])·\(hourName)·\(offeringWishes[wishIndex])·\(altarStyles[altarIndex])·\(incenseKinds[incenseIndex])"
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("供奉上香").font(.title2.bold()).foregroundColor(.yellow)
                Text("供奉种类无限组合：神明\(allGods.count)位乘供品\(offeringKinds.count)种乘时辰\(offeringHours.count)乘心愿\(offeringWishes.count)种乘坛式\(altarStyles.count)种乘香型\(incenseKinds.count)种，组合\(allGods.count * offeringKinds.count * offeringHours.count * offeringWishes.count * altarStyles.count * incenseKinds.count)种起，种子无上限换一种新组合，自动起名。免费供奉，自己记功德。")
                    .font(.subheadline).foregroundColor(.gray)
                GodArt(god: god, seed: seed).frame(height: 360)
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.92, green: 0.68, blue: 0.24), lineWidth: 2))
                Text(comboName).font(.headline).foregroundColor(.yellow)
                Picker("神明", selection: $godName) {
                    ForEach(allGods.prefix(120)) { g in Text(g.name).tag(g.name) }
                }.pickerStyle(.menu)
                Picker("供品", selection: $kindIndex) {
                    ForEach(offeringKinds.indices, id: \.self) { i in Text(offeringKinds[i]).tag(i) }
                }.pickerStyle(.menu)
                Picker("心愿", selection: $wishIndex) {
                    ForEach(offeringWishes.indices, id: \.self) { i in Text(offeringWishes[i]).tag(i) }
                }.pickerStyle(.menu)
                Picker("坛式", selection: $altarIndex) {
                    ForEach(altarStyles.indices, id: \.self) { i in Text(altarStyles[i]).tag(i) }
                }.pickerStyle(.menu)
                Picker("香型", selection: $incenseIndex) {
                    ForEach(incenseKinds.indices, id: \.self) { i in Text(incenseKinds[i]).tag(i) }
                }.pickerStyle(.menu)
                BigYellowButton(title: "上香供奉") { offer() }
                BigYellowButton(title: "换一种组合") {
                    seed += 1
                    kindIndex = Int(seedHash(comboName + String(seed)) % UInt64(offeringKinds.count))
                    wishIndex = Int(seedHash(comboName + "愿" + String(seed)) % UInt64(offeringWishes.count))
                    altarIndex = Int(seedHash(comboName + "坛" + String(seed)) % UInt64(altarStyles.count))
                    incenseIndex = Int(seedHash(comboName + "香" + String(seed)) % UInt64(incenseKinds.count))
                    godName = allGods[Int(seedHash(comboName + "神" + String(seed)) % UInt64(allGods.count))].name
                }
                if !lastTitle.isEmpty {
                    Card {
                        Text("已上香").font(.headline).foregroundColor(.yellow)
                        Text(lastTitle).font(.subheadline)
                        Text(godMantra(god)).font(.subheadline).foregroundColor(.gray)
                    }
                }
                Card {
                    Text("我的功德").font(.headline).foregroundColor(.yellow)
                    Text("今日我供奉\(todayCount)次 · 累计我功德\(totalCount)次").font(.subheadline)
                    Text("只记自己上香次数，更新不清空。").font(.footnote).foregroundColor(.gray)
                }
                if !records.isEmpty {
                    Text("供奉记录").font(.headline).foregroundColor(.yellow)
                    ForEach(records.prefix(30)) { r in
                        Card {
                            Text(r.title).font(.subheadline)
                            Text(chineseDate(r.date)).font(.footnote).foregroundColor(.gray)
                        }
                    }
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("供奉上香")
        .onAppear { load() }
    }
    func load() {
        let ud = UserDefaults.standard
        totalCount = ud.integer(forKey: "gongfeng_total")
        let today = dateKey(Date())
        todayCount = ud.string(forKey: "gongfeng_today_key") == today ? ud.integer(forKey: "gongfeng_today") : 0
        if let data = ud.data(forKey: "gongfeng_records"),
           let v = try? JSONDecoder().decode([OfferingRecord].self, from: data) { records = v }
    }
    func offer() {
        totalCount += 1; todayCount += 1
        lastTitle = comboName
        records.insert(OfferingRecord(title: comboName), at: 0)
        if records.count > 100 { records = Array(records.prefix(100)) }
        let ud = UserDefaults.standard
        ud.set(totalCount, forKey: "gongfeng_total")
        ud.set(todayCount, forKey: "gongfeng_today")
        ud.set(dateKey(Date()), forKey: "gongfeng_today_key")
        if let d = try? JSONEncoder().encode(records) { ud.set(d, forKey: "gongfeng_records") }
        AudioServicesPlaySystemSound(1057)
    }
}

struct QingShenView: View {
    @State var godName = "赵公明玄坛真君"
    @State var step = 0
    var god: GodItem { allGods.first(where: { $0.name == godName }) ?? allGods[0] }
    var steps: [(String, String)] {
        [("一、净坛", "打扫神台，供品洁净新鲜，清水一杯、供果五样、红烛一对摆齐，净手净口净心。"),
         ("二、请神", "点香三炷举至眉心，念：奉请\(god.name)降临坛前，赐福消灾。\(godMantra(god))"),
         ("三、上香", "三炷香插正不歪，左手插香，香头朝上，行礼三拜，报姓名住址所求。"),
         ("四、祝祷", "心里默念所求之事，说清姓名、住址、心愿、还愿方式，心诚不贪。"),
         ("五、供灯供果", "点供灯一对，供果摆齐，茶酒三杯敬上，静候香燃过半。"),
         ("六、送神", "香燃尽后行礼三拜，念：恭送\(god.name)回天，赐福人间。供品撤下分食不浪费，金纸焚化注意防火。")]
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("请神科仪").font(.title2.bold()).foregroundColor(.yellow)
                GodArt(god: god).frame(height: 320).cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.92, green: 0.68, blue: 0.24), lineWidth: 2))
                Picker("请哪位神", selection: $godName) {
                    ForEach(allGods.prefix(120)) { g in Text(g.name).tag(g.name) }
                }.pickerStyle(.menu)
                ForEach(steps.indices, id: \.self) { i in
                    Card {
                        Text(steps[i].0).font(.headline).foregroundColor(i == step ? .yellow : .white)
                        Text(steps[i].1).font(.subheadline).foregroundColor(i == step ? .white : .gray)
                    }
                }
                BigYellowButton(title: step >= steps.count - 1 ? "科仪圆满，重新开始" : "下一步") {
                    step = step >= steps.count - 1 ? 0 : step + 1
                    AudioServicesPlaySystemSound(1057)
                }
                Text("请神科仪讲究净坛、请神、上香、祝祷、供灯、送神次序，整人害人科仪不写。")
                    .font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("请神科仪")
    }
}

struct DailyFuView: View {
    @State var seed = 0
    @State var shareItems: [Any]? = nil
    @State var saveText = ""
    let fuNames = ["平安符","招财符","文昌符","和合符","镇宅符","驱邪符","太岁符","求子符","安胎符","出行符","延寿符","净秽符","保命符","聚财符","防小人符","化煞符"]
    var fuName: String { seededPick(dateKey(Date()) + String(seed), 7, fuNames) }
    var mantra: String {
        switch fuName {
        case "招财符", "聚财符": return "五路财神，招宝纳珍，财源广进，急急如律令。"
        case "文昌符": return "文昌帝君，开启智慧，功名成就，急急如律令。"
        case "和合符": return "月老牵线，和合二仙，夫妻恩爱，急急如律令。"
        case "镇宅符": return "镇宅安宅，门神护佑，家宅平安，急急如律令。"
        case "驱邪符", "化煞符", "防小人符": return "钟馗天师，驱邪镇煞，妖魔退散，急急如律令。"
        case "太岁符": return "值年太岁，化煞保平安，急急如律令。"
        case "求子符", "安胎符": return "注生娘娘，送子添丁，母子平安，急急如律令。"
        case "出行符": return "出行平安，路神护佑，平安归来，急急如律令。"
        case "延寿符", "保命符": return "南极寿星，延寿保命，身体康健，急急如律令。"
        default: return "天官赐福，平安顺遂，急急如律令。"
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("每日一符").font(.title2.bold()).foregroundColor(.yellow)
                Text("\(chineseDate(Date())) · \(fuName) · 咒句对应当日所求，黄纸朱砂符头符身符胆符脚结构完整。")
                    .font(.subheadline).foregroundColor(.gray)
                dailyFuArt.frame(height: 520).cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(red: 0.92, green: 0.68, blue: 0.24), lineWidth: 2))
                Text(mantra).font(.headline).foregroundColor(.yellow)
                HStack(spacing: 10) {
                    BigYellowButton(title: "换一张") { seed += 1 }
                    BigYellowButton(title: "分享符图") {
                        let renderer = ImageRenderer(content: dailyFuArt.frame(width: 600, height: 900))
                        if let img = renderer.uiImage { shareItems = [img] }
                    }
                }
                BigYellowButton(title: "保存到相册") { save() }
                if !saveText.isEmpty { Text(saveText).font(.subheadline).foregroundColor(.yellow) }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("每日一符")
        .sheet(isPresented: Binding(get: { shareItems != nil }, set: { if !$0 { shareItems = nil } })) {
            if let items = shareItems { ShareSheet(items: items) }
        }
    }
    var dailyFuArt: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, cx = w / 2
            let red = Color(red: 0.80, green: 0.12, blue: 0.06)
            let ink = Color(red: 0.14, green: 0.08, blue: 0.03)
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                     with: .linearGradient(Gradient(colors: [Color(red: 0.99, green: 0.84, blue: 0.42), Color(red: 0.94, green: 0.72, blue: 0.30)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            ctx.stroke(Path(CGRect(x: w * 0.07, y: h * 0.03, width: w * 0.86, height: h * 0.94)), with: .color(red), lineWidth: 3)
            ctx.stroke(Path(CGRect(x: w * 0.11, y: h * 0.05, width: w * 0.78, height: h * 0.90)), with: .color(red.opacity(0.7)), lineWidth: 1.6)
            func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ fs: CGFloat, _ c: Color) {
                ctx.draw(Text(s).font(.system(size: fs, weight: .bold)).foregroundColor(c), at: CGPoint(x: x, y: y))
            }
            func line(_ pts: [CGPoint], _ c: Color, _ lw: CGFloat) {
                var p = Path(); p.move(to: pts[0])
                for q in pts.dropFirst() { p.addLine(to: q) }
                ctx.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            }
            // 符头三勾奉敕令
            for dx in [-0.14, 0.0, 0.14] {
                line([CGPoint(x: cx + w * CGFloat(dx) - 14, y: h * 0.09), CGPoint(x: cx + w * CGFloat(dx) + 14, y: h * 0.09),
                      CGPoint(x: cx + w * CGFloat(dx), y: h * 0.14)], red, 5)
            }
            text("奉敕令", cx, h * 0.20, 44, red)
            // 符身复文连笔
            var rngState = seedHash(fuName + dateKey(Date()) + String(seed))
            func rnd() -> CGFloat { rngState = rngState &* 6364136223846793005 &+ 1442695040888963407; return CGFloat((rngState >> 33) % 1000) / 1000 }
            for row in 0..<5 {
                var pts: [CGPoint] = []
                for k in 0...8 {
                    pts.append(CGPoint(x: cx - w * 0.22 + w * 0.44 * CGFloat(k) / 8,
                                       y: h * (0.28 + 0.09 * CGFloat(row)) + (rnd() - 0.5) * h * 0.05))
                }
                line(pts, row % 2 == 0 ? ink : red, 6)
            }
            text(String(fuName.prefix(2)), cx, h * 0.52, 54, red)
            // 两侧咒句竖排
            let side = Array(mantra.prefix(12))
            for (i, ch) in side.enumerated() {
                text(String(ch), w * 0.18, h * (0.28 + 0.045 * CGFloat(i)), 20, ink)
                if i < side.count - 1 { text(String(side[side.count - 1 - i]), w * 0.82, h * (0.28 + 0.045 * CGFloat(i)), 20, ink) }
            }
            // 符胆印章符脚
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - 26, y: h * 0.72, width: 52, height: 52)), with: .color(red), lineWidth: 4)
            text("敕", cx, h * 0.72 + 26, 30, red)
            text("急急如律令", cx, h * 0.86, 34, ink)
            ctx.fill(Path(CGRect(x: w * 0.70, y: h * 0.88, width: 54, height: 54)), with: .color(red))
            text("淑楠", w * 0.70 + 27, h * 0.88 + 27, 20, .white)
        }
    }
    func save() {
        let renderer = ImageRenderer(content: dailyFuArt.frame(width: 600, height: 900))
        guard let img = renderer.uiImage else { saveText = "符图生成失败，再点一次保存。"; return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            DispatchQueue.main.async {
                if status == .authorized || status == .limited {
                    PHPhotoLibrary.shared().performChanges {
                        PHAssetChangeRequest.creationRequestForAsset(from: img)
                    } completionHandler: { ok, _ in
                        DispatchQueue.main.async { saveText = ok ? "已保存到相册。" : "保存失败，相册权限没开。" }
                    }
                } else { saveText = "相册权限没开，请到系统设置里给淑楠供奉打开相册权限。" }
            }
        }
    }
}

struct MuYuView: View {
    @State var count = 0
    @State var mantraIndex = 0
    @State var scale: CGFloat = 1
    let mantras = ["金光咒：天地玄宗，万炁本根，广修亿劫，证吾神通。",
                   "净心咒：太上台星，应变无停，驱邪缚魅，保命护身。",
                   "平安咒：天官赐福，平安顺遂，急急如律令。",
                   "招财咒：五路财神，招宝纳珍，财源广进，急急如律令。",
                   "文昌咒：文昌帝君，开启智慧，功名成就，急急如律令。",
                   "净口咒：丹朱口神，吐秽除氛，舌神正伦，通命养神。"]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("念咒木鱼").font(.title2.bold()).foregroundColor(.yellow)
                Picker("咒语", selection: $mantraIndex) {
                    ForEach(mantras.indices, id: \.self) { i in Text(String(mantras[i].prefix(3))).tag(i) }
                }.pickerStyle(.segmented)
                Text(mantras[mantraIndex]).font(.headline).foregroundColor(.yellow)
                Button {
                    count += 1
                    UserDefaults.standard.set(count, forKey: "gongfeng_muyu")
                    AudioServicesPlaySystemSound(1057)
                    withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { scale = 0.94 }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { scale = 1 }
                    }
                } label: {
                    Canvas { ctx, size in
                        let w = size.width, h = size.height, cx = w / 2, cy = h / 2
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - w * 0.36, y: cy - h * 0.34, width: w * 0.72, height: h * 0.68)),
                                 with: .linearGradient(Gradient(colors: [Color(red: 0.72, green: 0.42, blue: 0.16), Color(red: 0.42, green: 0.22, blue: 0.08)]),
                                                       startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                        ctx.stroke(Path(ellipseIn: CGRect(x: cx - w * 0.36, y: cy - h * 0.34, width: w * 0.72, height: h * 0.68)),
                                   with: .color(Color(red: 0.30, green: 0.16, blue: 0.05)), lineWidth: 4)
                        var mouth = Path()
                        mouth.move(to: CGPoint(x: cx - w * 0.24, y: cy + h * 0.05))
                        mouth.addCurve(to: CGPoint(x: cx + w * 0.24, y: cy + h * 0.05),
                                       control1: CGPoint(x: cx - w * 0.10, y: cy + h * 0.22),
                                       control2: CGPoint(x: cx + w * 0.10, y: cy + h * 0.22))
                        ctx.stroke(mouth, with: .color(Color(red: 0.16, green: 0.08, blue: 0.03)),
                                   style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        ctx.draw(Text("功德").font(.system(size: 30, weight: .bold)).foregroundColor(Color(red: 0.98, green: 0.84, blue: 0.42)),
                                 at: CGPoint(x: cx, y: cy - h * 0.16))
                        // 木鱼槌
                        var stick = Path()
                        stick.move(to: CGPoint(x: cx + w * 0.42, y: cy - h * 0.42))
                        stick.addLine(to: CGPoint(x: cx + w * 0.16, y: cy - h * 0.10))
                        ctx.stroke(stick, with: .color(Color(red: 0.55, green: 0.32, blue: 0.12)),
                                   style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        ctx.fill(Path(ellipseIn: CGRect(x: cx + w * 0.10, y: cy - h * 0.16, width: 34, height: 34)),
                                 with: .color(Color(red: 0.72, green: 0.42, blue: 0.16)))
                    }
                    .frame(height: 320)
                    .scaleEffect(scale)
                }.buttonStyle(.plain)
                Card {
                    Text("敲木鱼念咒计数").font(.headline).foregroundColor(.yellow)
                    Text("累计敲了\(count)下 · 功德自己记，更新不清空。点木鱼敲一下念一句。").font(.subheadline)
                }
                BigYellowButton(title: "计数清零") {
                    count = 0
                    UserDefaults.standard.set(0, forKey: "gongfeng_muyu")
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("念咒木鱼")
        .onAppear { count = UserDefaults.standard.integer(forKey: "gongfeng_muyu") }
    }
}

struct WishItem: Codable, Identifiable {
    var id: String = UUID().uuidString
    var date: Date = Date()
    var godName: String
    var text: String
    var done: Bool = false
}

struct WishView: View {
    @State var wishes: [WishItem] = []
    @State var godName = "赵公明玄坛真君"
    @State var wishText = ""
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("许愿还愿").font(.title2.bold()).foregroundColor(.yellow)
                Text("许愿记下、还愿勾销，超过三十天未还愿标红提醒。免费，自己记。")
                    .font(.subheadline).foregroundColor(.gray)
                Picker("向哪位神许愿", selection: $godName) {
                    ForEach(allGods.prefix(120)) { g in Text(g.name).tag(g.name) }
                }.pickerStyle(.menu)
                TextField("写下心愿，例如：生意兴隆、家人平安", text: $wishText)
                    .textFieldStyle(.roundedBorder)
                BigYellowButton(title: "许愿") {
                    let t = wishText.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    wishes.insert(WishItem(godName: godName, text: t), at: 0)
                    wishText = ""
                    save()
                }
                if wishes.isEmpty {
                    Card { Text("还没有许愿记录，写下心愿点许愿。").font(.subheadline).foregroundColor(.gray) }
                }
                ForEach(wishes) { w in
                    Card {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(w.text).font(.headline).foregroundColor(w.done ? .gray : .white)
                                    .strikethrough(w.done)
                                Text("向\(w.godName)许愿 · \(chineseDate(w.date))\(w.done ? " · 已还愿" : "")")
                                    .font(.footnote).foregroundColor(.gray)
                                if !w.done && Date().timeIntervalSince(w.date) > 30 * 86400 {
                                    Text("超过三十天未还愿，记得还愿。").font(.footnote).foregroundColor(.red)
                                }
                            }
                            Spacer()
                            Button(w.done ? "已还愿" : "还愿") {
                                if let i = wishes.firstIndex(where: { $0.id == w.id }) {
                                    wishes[i].done = true
                                    save()
                                }
                            }.foregroundColor(.yellow)
                            Button("删除") {
                                wishes.removeAll(where: { $0.id == w.id })
                                save()
                            }.foregroundColor(.red)
                        }
                    }
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("许愿还愿")
        .onAppear {
            if let data = UserDefaults.standard.data(forKey: "gongfeng_wishes"),
               let v = try? JSONDecoder().decode([WishItem].self, from: data) { wishes = v }
        }
    }
    func save() {
        if let d = try? JSONEncoder().encode(wishes) {
            UserDefaults.standard.set(d, forKey: "gongfeng_wishes")
        }
    }
}

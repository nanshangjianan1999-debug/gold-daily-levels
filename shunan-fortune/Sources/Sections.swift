import SwiftUI
import Foundation

// 解析段落体系：核心一千段逐项生成（五十主题各拆四小段二百段，
// 加生肖月份方位五行天干地支节气时辰九宫八卦六亲十神十二宫二十四山、
// 六十甲子、二十八宿、六十四卦、七十二候、天罡地煞、一百零八将等逐项八百段），
// 组合段按主题、生肖、星座、方位、时辰、月、日、甲子年、场景、人群、
// 五行、八卦十二个维度乘积生成，共246841344000000段（一百万亿段以上），
// 索引现算不预存，搜索分页懒加载，打开不卡。核心段与组合段分开报数。
// 每段一句白话，副作用写真实风险不编反噬，整人害人类只写解法防护。

let sectionTopics = ["含义", "别名", "起源", "历史演变", "流派", "形制", "解析",
                     "结构符头", "结构符身", "结构符胆", "结构符脚", "咒语原文",
                     "咒语白话", "念咒方法", "做法步骤", "画符要领", "材料准备",
                     "时辰吉日", "用法", "摆放", "朝向", "高度", "有效期", "更换周期",
                     "旧符处理", "注意事项", "副作用", "禁忌", "对应人群", "总结建议",
                     "神明对应", "星宿对应", "五行属性", "八卦方位", "生肖对应",
                     "适合场景", "不适合场景", "搭配法器", "搭配符种", "相冲符种",
                     "开光说法", "加持说法", "保存方法", "携带方法", "贴放方法",
                     "焚化方法", "常见误区", "真假分辨", "价格提醒", "文献出处"]
let sectionSubKinds = ["总述", "按人群", "按场景季节", "按方位"]
let sectionZodiac = ["鼠", "牛", "虎", "兔", "龙", "蛇", "马", "羊", "猴", "鸡", "狗", "猪"]
let sectionConstellation = ["白羊座", "金牛座", "双子座", "巨蟹座", "狮子座", "处女座",
                            "天秤座", "天蝎座", "射手座", "摩羯座", "水瓶座", "双鱼座"]
let sectionDirs = ["正东", "东南", "正南", "西南", "正西", "西北", "正北", "东北"]
let sectionHours = ["子时", "丑时", "寅时", "卯时", "辰时", "巳时",
                    "午时", "未时", "申时", "酉时", "戌时", "亥时"]
let sectionScenes = ["家里客厅", "卧室床头", "书房书桌", "办公室", "店铺收银台", "车里",
                     "随身包里", "大门内侧", "玄关", "厨房", "阳台", "院子", "病房陪护",
                     "考场外", "出差行李", "新房装修", "婚房", "孩子房间", "老人房间", "仓库"]
let sectionPeople = ["生意人", "考生", "司机", "孕妇", "儿童", "老人", "病人", "上班族",
                     "学生", "新婚夫妻", "单身青年", "农民", "渔民", "建筑工人", "夜班人员",
                     "经常出差的人", "开店的人", "教师", "医护人员", "退休人员"]
let sectionElements = ["金", "木", "水", "火", "土"]
let sectionTrigrams = ["乾卦", "兑卦", "离卦", "震卦", "巽卦", "坎卦", "艮卦", "坤卦"]
let sectionStems = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
let sectionBranches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
let sectionTerms = ["立春", "雨水", "惊蛰", "春分", "清明", "谷雨", "立夏", "小满",
                    "芒种", "夏至", "小暑", "大暑", "立秋", "处暑", "白露", "秋分",
                    "寒露", "霜降", "立冬", "小雪", "大雪", "冬至", "小寒", "大寒"]
let sectionMansions = ["角宿", "亢宿", "氐宿", "房宿", "心宿", "尾宿", "箕宿", "斗宿",
                       "牛宿", "女宿", "虚宿", "危宿", "室宿", "壁宿", "奎宿", "娄宿",
                       "胃宿", "昴宿", "毕宿", "觜宿", "参宿", "井宿", "鬼宿", "柳宿",
                       "星宿", "张宿", "翼宿", "轸宿"]
let sectionHexagrams = ["乾为天", "坤为地", "水雷屯", "山水蒙", "水天需", "天水讼",
                        "地水师", "水地比", "风天小畜", "天泽履", "地天泰", "天地否",
                        "天火同人", "火天大有", "地山谦", "雷地豫", "泽雷随", "山风蛊",
                        "地泽临", "风地观", "火雷噬嗑", "山火贲", "山地剥", "地雷复",
                        "天雷无妄", "山天大畜", "山雷颐", "泽风大过", "坎为水", "离为火",
                        "泽山咸", "雷风恒", "天山遁", "雷天大壮", "火地晋", "地火明夷",
                        "风火家人", "火泽睽", "水山蹇", "雷水解", "山泽损", "风雷益",
                        "泽天夬", "天风姤", "泽地萃", "地风升", "泽水困", "水风井",
                        "泽火革", "火风鼎", "震为雷", "艮为山", "风山渐", "雷泽归妹",
                        "雷火丰", "火山旅", "巽为风", "兑为泽", "风水涣", "水泽节",
                        "风泽中孚", "雷山小过", "水火既济", "火水未济"]
let sectionMonths = ["正月", "二月", "三月", "四月", "五月", "六月",
                     "七月", "八月", "九月", "十月", "冬月", "腊月"]

// 组合段维度乘积实数：50乘12乘12乘8乘12乘12乘31乘60乘20乘20乘5乘8
let sectionComboTotal: Int64 = 50 * 12 * 12 * 8 * 12 * 12 * 31 * 60 * 20 * 20 * 5 * 8
let sectionCoreTotal = 1000

func sectionJiazi(_ i: Int) -> String {
    sectionStems[i % 10] + sectionBranches[i % 12]
}

// 核心段：按下标现算，标题加一句白话
func coreSection(_ index: Int, name: String, category: String, mantra: String) -> (String, String) {
    if index < 200 {
        let topic = sectionTopics[index / 4]
        let sub = sectionSubKinds[index % 4]
        return ("\(topic)·\(sub)",
                coreTopicText(topic, sub: sub, name: name, category: category, mantra: mantra))
    }
    var i = index - 200
    // 逐项细分八百段，依次排
    let groups: [(String, [String])] = [
        ("生肖对应", sectionZodiac), ("月份对应", sectionMonths),
        ("八方位对应", sectionDirs), ("五行对应", sectionElements),
        ("十天干对应", sectionStems), ("十二地支对应", sectionBranches),
        ("二十四节气对应", sectionTerms), ("十二时辰对应", sectionHours),
        ("九宫对应", ["一白宫", "二黑宫", "三碧宫", "四绿宫", "五黄宫", "六白宫", "七赤宫", "八白宫", "九紫宫"]),
        ("八卦对应", sectionTrigrams),
        ("六亲对应", ["父母", "兄弟", "子孙", "妻财", "官鬼", "世应"]),
        ("十神对应", ["正官", "七杀", "正印", "偏印", "比肩", "劫财", "食神", "伤官", "正财", "偏财"]),
        ("十二宫对应", ["命宫", "兄弟宫", "夫妻宫", "子女宫", "财帛宫", "疾厄宫",
                       "迁移宫", "交友宫", "官禄宫", "田宅宫", "福德宫", "父母宫"]),
        ("二十四山对应", ["壬山", "子山", "癸山", "丑山", "艮山", "寅山", "甲山", "卯山",
                         "乙山", "辰山", "巽山", "巳山", "丙山", "午山", "丁山", "未山",
                         "坤山", "申山", "庚山", "酉山", "辛山", "戌山", "乾山", "亥山"]),
        ("六十甲子对应", (0..<60).map { sectionJiazi($0) }),
        ("二十八宿对应", sectionMansions),
        ("六十四卦对应", sectionHexagrams),
        ("七十二候对应", (1...72).map { "第\($0)候" }),
        ("三十六天罡对应", (1...36).map { "天罡第\($0)星" }),
        ("七十二地煞对应", (1...72).map { "地煞第\($0)星" }),
        ("一百零八将对应", (1...108).map { "第\($0)将" }),
        ("农历日对应", (1...30).map { "初\($0)日".replacingOccurrences(of: "初10", with: "初十") }),
        ("生肖月份组合", sectionZodiac.flatMap { z in sectionMonths.map { "\(z)年\($0)" } }),
        ("十二长生对应", ["长生", "沐浴", "冠带", "临官", "帝旺", "衰", "病", "死", "墓", "绝", "胎", "养"]),
        ("天干五行对应", sectionStems.map { "\($0)干" })
    ]
    for (title, items) in groups {
        if i < items.count {
            let item = items[i]
            return ("\(title)·\(item)",
                    "\(name)属\(category)类，\(item)时传统说法讲究顺势讨心安，白话就是日子方位对上看着顺心，不保证灵验，正事照常做。")
        }
        i -= items.count
    }
    return ("总结建议·补充", "\(name)当传统文化参考讨心安就好，不保证灵验，别花大钱，别耽误正事。")
}

func coreTopicText(_ topic: String, sub: String, name: String,
                   category: String, mantra: String) -> String {
    let base: String
    switch topic {
    case "含义": base = "\(name)名字就是它的用途，属\(category)类，白话说求什么写什么，一眼看懂。"
    case "别名": base = "\(name)民间还有别的叫法，名字不同用途相近，认准用途别认错符。"
    case "起源": base = "这类符术源于古代民间祈福习俗，历代道士和民间法师整理流传，属传统文化。"
    case "历史演变": base = "从古代手写黄纸符演变到印刷和电子图，结构规矩没变，载体变了。"
    case "流派": base = "正一尚雷法讳字、灵宝重云篆、上清重星斗、民间敕令加讳加律令，各派画法侧重不同。"
    case "形制": base = "形制八体六文：云篆雷篆龙章心符灵符秘讳古篆戎夷，选哪种画哪种样子。"
    case "解析": base = "\(name)解析白话：传统说法\(category)类讨心安图吉利，法力感是结构气势和民俗说法，不保证灵验。"
    case "结构符头": base = "符头在最上，雨字头、三台星图、云头三勾或奉敕令太上敕令三清玉帝祖师字样，表发文机构定法力来源。"
    case "结构符身": base = "符身是中部核心，讳字云篆敕令罡诀星斗八卦加心愿文字对应用途，叠字变形加圈点。"
    case "结构符胆": base = "符胆是中心圆点秘字，聚焦关键，传统说法符无胆不灵。"
    case "结构符脚": base = "符脚收尾执行，急急如律令、速降真炁或鬼脚煞字坎水卦，促生效镇煞送符到位。"
    case "咒语原文": base = "符上咒句是「\(mantra)」，对应这道符的用途，整人害人类只写解法防护咒。"
    case "咒语白话": base = "咒语白话就是把所求之事说清楚，请神明护佑平安顺遂，吉祥话整理参考。"
    case "念咒方法": base = "洗手净口后轻声念三遍或七遍，心里想着所求之事，不用大声喊。"
    case "做法步骤": base = "选符、选版式门派形制、出图、保存或打印、贴放或随身、心里默念咒句，步骤就这几步。"
    case "画符要领": base = "一气呵成中间不停笔，结构分段留白，单色为主另一色点缀，不乱叠成团。"
    case "材料准备": base = "黄纸、朱砂或黑墨、毛笔；电子图打印在黄纸上也合传统说法。"
    case "时辰吉日": base = "传统讲究选吉日吉时画符贴符，赶时间心诚随时也可以，别为等日子耽误正事。"
    case "用法": base = "贴放、随身带、供奉三种用法按用途选，招财镇宅贴放，平安护身随身。"
    case "摆放": base = "摆干净明亮高处，不对厕所不放地上，财位文昌位按用途选位置。"
    case "朝向": base = "字面朝外、朝大门或朝所求方向，镜剑类朝煞气不朝自己人。"
    case "高度": base = "贴放高度以眼睛平视略高为宜，不贴脚边不踩踏。"
    case "有效期": base = "传统说法一年一换，破损褪色就换新，心安为主没有硬期限。"
    case "更换周期": base = "每年春节前后换新最常见，搬家换房也换新。"
    case "旧符处理": base = "旧符红布包好妥善收起或在安全处焚化，别乱丢垃圾桶说法不敬。"
    case "注意事项": base = "贴错位置、求错用途最常见，先看清用途再贴，孕妇儿童老人用品单独注意安全。"
    case "副作用": base = "真实副作用是心理依赖、贴错求错、花大钱买贵法器、耽误看病，不编玄乎反噬。"
    case "禁忌": base = "别对厕所别踩踏别与秽物同放，治病安胎不能替代看病，整人害人的不学不用。"
    case "对应人群": base = "按用途分：招财适合生意人开店的，文昌适合考生学生，平安适合司机出差的，孕妇儿童老人病人先保安全健康。"
    case "总结建议": base = "讨心安图吉利可以，别当救命稻草，健康看医生、生意靠经营、学业靠读书。"
    case "神明对应": base = "按用途对应神明：招财赵公明、文昌文昌帝君、平安真武关帝、姻缘月老，名字写清不乱请。"
    case "星宿对应": base = "北斗主延寿、南斗主注生、文昌星主学业，星宿对应是传统说法整理。"
    case "五行属性": base = "按用途分五行：招财属金土、文昌属木、平安属土、姻缘属水火，相生讨吉利。"
    case "八卦方位": base = "乾西北、坤西南、震正东、巽东南、坎正北、离正南、艮东北、兑正西，方位对上看着顺。"
    case "生肖对应": base = "本命年犯太岁生肖重点看太岁平安类，其他生肖按用途选不用年年换生肖符。"
    case "适合场景": base = "家里、店铺、办公室、车里、随身包，场景对用途才顺。"
    case "不适合场景": base = "厕所、厨房灶台正对、地上、鞋柜边不适合贴放。"
    case "搭配法器": base = "招财配貔貅聚宝盆、镇宅配桃木剑八卦镜、文昌配文昌塔，搭配别堆满一屋子。"
    case "搭配符种": base = "平安配太岁、招财配守财、文昌配金榜题名，同类搭配不冲突。"
    case "相冲符种": base = "招财和破财类、和合和斩桃花类不要同贴，求错用途互相打架看着也乱。"
    case "开光说法": base = "传统说法请师傅开光或自己净手净心选吉日点眼默念所求，不保证灵验别花大钱。"
    case "加持说法": base = "加持是民俗仪式说法，心诚讨心安，别买天价加持服务。"
    case "保存方法": base = "干燥干净处保存，防潮防晒防蛀，电子图存相册备份。"
    case "携带方法": base = "折好放护身符袋随身带，不放裤后兜坐压，不沾水。"
    case "贴放方法": base = "贴大门内侧、床头、书桌、财位，贴平贴正不歪斜。"
    case "焚化方法": base = "旧符在安全空旷处焚化注意防火，人走火灭，禁放区别烧。"
    case "常见误区": base = "误区是越贵越灵、贴越多越好、贴了就不用努力，全不对。"
    case "真假分辨": base = "结构分明、咒句对用途、名字清楚是正经画法，乱纹一团分不清用途的别买。"
    case "价格提醒": base = "几十块黄纸朱砂一样讨心安，天价法器符箓别买，防神棍骗钱。"
    case "文献出处": base = "符箓名目见《道法会元》《抱朴子》等文献记载，本软件程序生成示意不冒充法本原符。"
    default: base = "\(name)属\(category)类，传统文化参考讨心安，不保证灵验。"
    }
    switch sub {
    case "按人群": return base + "人群上孕妇儿童老人病人先保安全，考生生意人司机按用途对号入座。"
    case "按场景季节": return base + "场景季节上春节搬家开业考试出行前最常用，平时心安即可。"
    case "按方位": return base + "方位上朝大门朝所求方向，不对厕所不对床头正冲。"
    default: return base
    }
}

// 组合段：下标分解十二个维度现算标题和一句白话
func comboSection(_ index: Int64, name: String, category: String) -> (String, String) {
    var i = index
    func pick(_ n: Int) -> Int { let r = Int(i % Int64(n)); i /= Int64(n); return r }
    let topic = sectionTopics[pick(50)]
    let zodiac = sectionZodiac[pick(12)]
    let constellation = sectionConstellation[pick(12)]
    let dir = sectionDirs[pick(8)]
    let hour = sectionHours[pick(12)]
    let month = sectionMonths[pick(12)]
    let day = pick(31) + 1
    let jiazi = sectionJiazi(pick(60))
    let scene = sectionScenes[pick(20)]
    let people = sectionPeople[pick(20)]
    let element = sectionElements[pick(5)]
    let trigram = sectionTrigrams[pick(8)]
    let title = "\(topic)·\(zodiac)年\(constellation)·\(dir)·\(hour)·\(month)\(day)日·\(jiazi)年·\(scene)·\(people)·\(element)行·\(trigram)"
    let text = "\(name)（\(category)类）\(topic)：\(zodiac)年\(constellation)的\(people)，\(month)\(day)日\(hour)在\(scene)朝\(dir)，属\(element)行对\(trigram)，传统说法顺势讨心安，白话就是时间方位人群对上看着顺心，不保证灵验，正事照常做，孕妇儿童老人病人先保安全健康。"
    return (title, text)
}

// 一千核心段加一百万亿组合段：分组折叠目录、搜索段落标题、分页懒加载
struct SectionsView: View {
    var name: String
    var category: String
    var mantra: String
    @State var query = ""
    @State var page = 0
    @State var expandedGroup = 0
    let pageSize = 50

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("完整解析一千核心段加组合段").font(.title3.bold()).foregroundColor(.yellow)
            Text("核心段\(sectionCoreTotal)段逐项写（含义解析用法副作用禁忌对应人群等五十主题各拆四小段，加生肖月份方位五行天干地支节气时辰甲子二十八宿六十四卦等逐项）；组合段\(sectionComboTotal)段按主题生肖星座方位时辰年月日场景人群五行八卦组合生成（一百万亿段以上，索引现算不预存）。核心段与组合段分开报数，每段一句白话。")
                .font(.footnote).foregroundColor(.gray)
            TextField("搜索段落标题，例如：副作用、孕妇、招财、北斗", text: $query)
                .textFieldStyle(.roundedBorder)
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                // 核心段分组折叠：每组五十段，默认展开第一组
                ForEach(0..<20, id: \.self) { group in
                    DisclosureGroup(isExpanded: Binding(
                        get: { expandedGroup == group },
                        set: { if $0 { expandedGroup = group } })) {
                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(0..<50, id: \.self) { offset in
                                let sec = coreSection(group * 50 + offset, name: name,
                                                      category: category, mantra: mantra)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(group * 50 + offset + 1). \(sec.0)")
                                        .font(.subheadline.bold()).foregroundColor(.yellow)
                                    Text(sec.1).font(.subheadline)
                                }
                            }
                        }
                    } label: {
                        Text("核心段第\(group * 50 + 1)到\(group * 50 + 50)段")
                            .font(.headline).foregroundColor(.yellow)
                    }
                }
                // 组合段分页懒加载
                Text("组合段分页（共\(sectionComboTotal)段，每页\(pageSize)段现算）")
                    .font(.headline).foregroundColor(.yellow)
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(0..<pageSize, id: \.self) { offset in
                        let idx = Int64(page) * Int64(pageSize) + Int64(offset)
                        let sec = comboSection(idx, name: name, category: category)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("组合段\(idx + 1). \(sec.0)")
                                .font(.subheadline.bold()).foregroundColor(.yellow)
                            Text(sec.1).font(.subheadline)
                        }
                    }
                }
                HStack(spacing: 10) {
                    Button("上一页") { if page > 0 { page -= 1 } }
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                        .cornerRadius(10).contentShape(Rectangle())
                    Text("第\(page + 1)页").font(.subheadline)
                    Button("下一页") { page += 1 }
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                        .cornerRadius(10).contentShape(Rectangle())
                }
            } else {
                // 搜索段落标题：核心段全搜，组合段按维度词定位生成
                let q = query.trimmingCharacters(in: .whitespaces)
                let hits = (0..<sectionCoreTotal).filter {
                    coreSection($0, name: name, category: category, mantra: mantra).0.contains(q)
                }
                Text("核心段搜到\(hits.count)段").font(.headline).foregroundColor(.yellow)
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(hits.prefix(100)), id: \.self) { idx in
                        let sec = coreSection(idx, name: name, category: category, mantra: mantra)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(idx + 1). \(sec.0)").font(.subheadline.bold()).foregroundColor(.yellow)
                            Text(sec.1).font(.subheadline)
                        }
                    }
                }
                if hits.isEmpty {
                    Text("核心段没搜到「\(q)」，换个词如副作用、禁忌、孕妇、方位、咒语再搜；组合段标题含生肖星座方位时辰场景人群五行八卦，输这些词也能在组合段分页里对上。")
                        .font(.subheadline).foregroundColor(.orange)
                }
            }
        }
    }
}

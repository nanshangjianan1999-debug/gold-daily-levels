import SwiftUI
import Foundation

// 淑楠算命 1.4 / 构建4（全部中文；生辰输入用农历，换算公历排盘）
// 全套离线命理参考：生辰八字、每日运势、黄历、抽签、塔罗、星座、姓名、合盘。
// 算法口径：年柱以立春（约2月4日）为界、月柱以节气近似日期为界（非精确天文节气时刻，
// 界日前后出生可能差一柱，界面已明示）；日柱以2000-01-01戊午日为锚点按天数推算，
// 自检：2000-01-01=戊午、2000-01-07=甲子、1985-03-12=庚戌；23时后按次日日柱。
// 传统命理参考娱乐，不保证准确，不做医疗/投资/赌博确定性承诺。

let appVersion = "1.4"
let appBuild = 4
let disclaimerText = "传统命理参考娱乐，不保证准确，重要决定请理性判断；健康、投资、赌博等事项请咨询专业人士，不要只靠本软件。"

// MARK: - 基础数据

let stems = ["甲","乙","丙","丁","戊","己","庚","辛","壬","癸"]
let branches = ["子","丑","寅","卯","辰","巳","午","未","申","酉","戌","亥"]
let zodiacs = ["鼠","牛","虎","兔","龙","蛇","马","羊","猴","鸡","狗","猪"]
let elements = ["木","火","土","金","水"]
// 天干五行下标（木0火1土2金3水4）
let stemElement = [0,0,1,1,2,2,3,3,4,4]
// 地支本气五行下标
let branchElement = [4,2,0,0,2,1,1,2,3,3,2,4]

func mod(_ a: Int, _ n: Int) -> Int { let r = a % n; return r >= 0 ? r : r + n }

// 公历日期转连续天数（Howard Hinnant days_from_civil），与时区无关
func daysFromCivil(_ y0: Int, _ m: Int, _ d: Int) -> Int {
    var y = y0
    if m <= 2 { y -= 1 }
    let era = (y >= 0 ? y : y - 399) / 400
    let yoe = y - era * 400
    let mp = mod(m + 9, 12)
    let doy = (153 * mp + 2) / 5 + d - 1
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
    return era * 146097 + doe - 719468
}

struct Pillar: Equatable {
    var stem: Int
    var branch: Int
    var text: String { stems[stem] + branches[branch] }
    var elementText: String { elements[stemElement[stem]] + elements[branchElement[branch]] }
}

func pillarFromIndex60(_ i: Int) -> Pillar {
    let v = mod(i, 60)
    return Pillar(stem: v % 10, branch: v % 12)
}

// 日柱：锚点 2000-01-01 = 戊午（六十甲子下标54）
func dayPillar(year: Int, month: Int, day: Int) -> Pillar {
    let diff = daysFromCivil(year, month, day) - daysFromCivil(2000, 1, 1)
    return pillarFromIndex60(54 + diff)
}

// 节气近似：(月, 日, 该节起的月支) 立春寅、惊蛰卯、清明辰、立夏巳、芒种午、小暑未、
// 立秋申、白露酉、寒露戌、立冬亥、大雪子、小寒丑。日期为多年平均近似，非精确时刻。
let solarTerms: [(Int, Int, Int)] = [
    (1, 6, 1), (2, 4, 2), (3, 6, 3), (4, 5, 4), (5, 6, 5), (6, 6, 6),
    (7, 7, 7), (8, 8, 8), (9, 8, 9), (10, 8, 10), (11, 7, 11), (12, 7, 0)
]

func monthBranch(year: Int, month: Int, day: Int) -> Int {
    var result = 0 // 大雪后子月兜底
    var best = -1
    for t in solarTerms {
        let key = t.0 * 100 + t.1
        if month * 100 + day >= key && key > best { best = key; result = t.2 }
    }
    if best < 0 { result = 0 } // 1月6日前仍是上年大雪起的子月
    return result
}

struct Bazi {
    var yearP: Pillar
    var monthP: Pillar
    var dayP: Pillar
    var hourP: Pillar?
    var elementCounts: [Int]
    var dayMasterElement: Int
    var strong: Bool
    var luckForward: Bool
    var luckStartAge: Double
    var luckPillars: [Pillar]
}

func calcBazi(year: Int, month: Int, day: Int, hour: Int?, isMale: Bool) -> Bazi {
    // 年柱：立春（约2月4日）前算上一年
    var gy = year
    if month < 2 || (month == 2 && day < 4) { gy -= 1 }
    let yearP = Pillar(stem: mod(gy - 4, 10), branch: mod(gy - 4, 12))
    // 月柱：五虎遁
    let mb = monthBranch(year: year, month: month, day: day)
    let yinStemBase = [2, 4, 6, 8, 0][yearP.stem % 5] // 甲己丙、乙庚戊、丙辛庚、丁壬壬、戊癸甲
    let monthP = Pillar(stem: mod(yinStemBase + mod(mb - 2, 12), 10), branch: mb)
    // 日柱：23时后按次日
    var dy = year, dm = month, dd = day
    if let h = hour, h >= 23 {
        let next = Calendar(identifier: .gregorian).date(byAdding: .day, value: 1,
            to: Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day)) ?? Date()) ?? Date()
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: next)
        dy = c.year ?? year; dm = c.month ?? month; dd = c.day ?? day
    }
    let dayP = dayPillar(year: dy, month: dm, day: dd)
    // 时柱：五鼠遁
    var hourP: Pillar? = nil
    if let h = hour {
        let hb = mod((h + 1) / 2, 12)
        let ziStemBase = [0, 2, 4, 6, 8][dayP.stem % 5] // 甲己甲、乙庚丙、丙辛戊、丁壬庚、戊癸壬
        hourP = Pillar(stem: mod(ziStemBase + hb, 10), branch: hb)
    }
    // 五行计数（干支本气，时辰未知只算六字）
    var counts = [0, 0, 0, 0, 0]
    for p in [yearP, monthP, dayP] + (hourP.map { [$0] } ?? []) {
        counts[stemElement[p.stem]] += 1
        counts[branchElement[p.branch]] += 1
    }
    let dmElement = stemElement[dayP.stem]
    // 强弱粗判：同我+生我个数，月令得地加权
    let support = counts[dmElement] + counts[mod(dmElement - 1, 5)]
    var score = support
    if branchElement[monthP.branch] == dmElement || branchElement[monthP.branch] == mod(dmElement - 1, 5) { score += 1 }
    let total = counts.reduce(0, +)
    let strong = score * 2 >= total
    // 大运：阳年男、阴年女顺排
    let yangYear = yearP.stem % 2 == 0
    let forward = (yangYear && isMale) || (!yangYear && !isMale)
    // 起运岁数近似：到相邻节气天数/3
    let birthDays = daysFromCivil(year, month, day)
    var termDaysList: [Int] = []
    for yy in [year - 1, year, year + 1] {
        for t in solarTerms { termDaysList.append(daysFromCivil(yy, t.0, t.1)) }
    }
    termDaysList.sort()
    var gap = 15
    if forward {
        if let nxt = termDaysList.first(where: { $0 > birthDays }) { gap = nxt - birthDays }
    } else {
        if let prv = termDaysList.last(where: { $0 <= birthDays }) { gap = birthDays - prv }
    }
    let startAge = min(10.0, max(0.3, Double(gap) / 3.0))
    // 大运八步：由月柱顺/逆推
    let monthIndex = (0..<60).first(where: { pillarFromIndex60($0) == monthP }) ?? 0
    var luck: [Pillar] = []
    for i in 1...8 {
        luck.append(pillarFromIndex60(monthIndex + (forward ? i : -i)))
    }
    return Bazi(yearP: yearP, monthP: monthP, dayP: dayP, hourP: hourP,
                elementCounts: counts, dayMasterElement: dmElement, strong: strong,
                luckForward: forward, luckStartAge: startAge, luckPillars: luck)
}

// 十神：以日干为我
func tenGod(dayStem: Int, otherStem: Int) -> String {
    let me = stemElement[dayStem], other = stemElement[otherStem]
    let samePolarity = (dayStem % 2) == (otherStem % 2)
    if other == me { return samePolarity ? "比肩" : "劫财" }
    if other == mod(me + 1, 5) { return samePolarity ? "食神" : "伤官" } // 我生
    if other == mod(me + 2, 5) { return samePolarity ? "偏财" : "正财" } // 我克
    if other == mod(me + 3, 5) { return samePolarity ? "七杀" : "正官" } // 克我
    return samePolarity ? "偏印" : "正印" // 生我
}

func elementRelationText(dayElement: Int, otherElement: Int) -> String {
    if otherElement == dayElement { return "同气相助" }
    if otherElement == mod(dayElement - 1, 5) { return "生扶日主" }
    if otherElement == mod(dayElement + 1, 5) { return "泄秀生财" }
    if otherElement == mod(dayElement + 2, 5) { return "财星得地" }
    return "官杀临身"
}

// 种子哈希：同一人同一天结果固定
func seedHash(_ s: String) -> UInt64 {
    var h: UInt64 = 1469598103934665603
    for b in s.utf8 { h ^= UInt64(b); h = h &* 1099511628211 }
    return h
}
func seededInt(_ seed: String, _ salt: Int, _ range: ClosedRange<Int>) -> Int {
    let h = seedHash(seed + "#" + String(salt))
    return range.lowerBound + Int(h % UInt64(range.upperBound - range.lowerBound + 1))
}
func seededPick<T>(_ seed: String, _ salt: Int, _ arr: [T]) -> T {
    arr[Int(seedHash(seed + "#" + String(salt)) % UInt64(arr.count))]
}
func dateKey(_ d: Date) -> String {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
    return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
}
// 界面日期一律中文显示，不用英文式年月日写法
func chineseDate(_ d: Date) -> String {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
    return "\(c.year ?? 0)年\(c.month ?? 0)月\(c.day ?? 0)日"
}
// 旧历史记录里存的是数字日期，显示时转成中文日期
func displayHistoryDetail(_ detail: String) -> String {
    let parts = detail.split(separator: " ", maxSplits: 1)
    guard parts.count == 2 else { return detail }
    let nums = parts[0].split(separator: "-")
    guard nums.count == 3, nums.allSatisfy({ Int($0) != nil }) else { return detail }
    return "\(nums[0])年\(nums[1])月\(nums[2])日 \(parts[1])"
}
func ymd(_ d: Date) -> (Int, Int, Int) {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
    return (c.year ?? 2000, c.month ?? 1, c.day ?? 1)
}

// MARK: - 农历历表与换算（1900—2100年）
// 每年一个编码：低4位为闰月月份（0为无闰月），第16位为闰月大小，
// 其余位依次为正月到腊月大小（1为大月三十天，0为小月廿九天）。
// 基准：公历1900年1月31日为农历1900年正月初一。
// 自检：2026正月初一=公历2026年2月17日、2025正月初一=2025年1月29日、
// 2024正月初一=2024年2月10日、2000正月初一=2000年2月5日、
// 2025闰六月初一=公历2025年7月25日。

struct LunarDate: Equatable {
    var year: Int
    var month: Int
    var day: Int
    var isLeap: Bool
}

let lunarInfo: [Int] = [
    0x04bd8, 0x04ae0, 0x0a570, 0x054d5, 0x0d260, 0x0d950, 0x16554, 0x056a0, 0x09ad0, 0x055d2,
    0x04ae0, 0x0a5b6, 0x0a4d0, 0x0d250, 0x1d255, 0x0b540, 0x0d6a0, 0x0ada2, 0x095b0, 0x14977,
    0x04970, 0x0a4b0, 0x0b4b5, 0x06a50, 0x06d40, 0x1ab54, 0x02b60, 0x09570, 0x052f2, 0x04970,
    0x06566, 0x0d4a0, 0x0ea50, 0x06e95, 0x05ad0, 0x02b60, 0x186e3, 0x092e0, 0x1c8d7, 0x0c950,
    0x0d4a0, 0x1d8a6, 0x0b550, 0x056a0, 0x1a5b4, 0x025d0, 0x092d0, 0x0d2b2, 0x0a950, 0x0b557,
    0x06ca0, 0x0b550, 0x15355, 0x04da0, 0x0a5b0, 0x14573, 0x052b0, 0x0a9a8, 0x0e950, 0x06aa0,
    0x0aea6, 0x0ab50, 0x04b60, 0x0aae4, 0x0a570, 0x05260, 0x0f263, 0x0d950, 0x05b57, 0x056a0,
    0x096d0, 0x04dd5, 0x04ad0, 0x0a4d0, 0x0d4d4, 0x0d250, 0x0d558, 0x0b540, 0x0b6a0, 0x195a6,
    0x095b0, 0x049b0, 0x0a974, 0x0a4b0, 0x0b27a, 0x06a50, 0x06d40, 0x0af46, 0x0ab60, 0x09570,
    0x04af5, 0x04970, 0x064b0, 0x074a3, 0x0ea50, 0x06b58, 0x055c0, 0x0ab60, 0x096d5, 0x092e0,
    0x0c960, 0x0d954, 0x0d4a0, 0x0da50, 0x07552, 0x056a0, 0x0abb7, 0x025d0, 0x092d0, 0x0cab5,
    0x0a950, 0x0b4a0, 0x0baa4, 0x0ad50, 0x055d9, 0x04ba0, 0x0a5b0, 0x15176, 0x052b0, 0x0a930,
    0x07954, 0x06aa0, 0x0ad50, 0x05b52, 0x04b60, 0x0a6e6, 0x0a4e0, 0x0d260, 0x0ea65, 0x0d530,
    0x05aa0, 0x076a3, 0x096d0, 0x04afb, 0x04ad0, 0x0a4d0, 0x1d0b6, 0x0d250, 0x0d520, 0x0dd45,
    0x0b5a0, 0x056d0, 0x055b2, 0x049b0, 0x0a577, 0x0a4b0, 0x0aa50, 0x1b255, 0x06d20, 0x0ada0,
    0x14b63, 0x09370, 0x049f8, 0x04970, 0x064b0, 0x168a6, 0x0ea50, 0x06b20, 0x1a6c4, 0x0aae0,
    0x0a2e0, 0x0d2e3, 0x0c960, 0x0d557, 0x0d4a0, 0x0da50, 0x05d55, 0x056a0, 0x0a6d0, 0x055d4,
    0x052d0, 0x0a9b8, 0x0a950, 0x0b4a0, 0x0b6a6, 0x0ad50, 0x055a0, 0x0aba4, 0x0a5b0, 0x052b0,
    0x0b273, 0x06930, 0x07337, 0x06aa0, 0x0ad50, 0x14b55, 0x04b60, 0x0a570, 0x054e4, 0x0d160,
    0x0e968, 0x0d520, 0x0daa0, 0x16aa6, 0x056d0, 0x04ae0, 0x0a9d4, 0x0a2d0, 0x0d150, 0x0f252,
    0x0d520
]
let lunarMonthNames = ["正月", "二月", "三月", "四月", "五月", "六月",
                       "七月", "八月", "九月", "十月", "冬月", "腊月"]
let lunarDayNames = ["初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
                     "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
                     "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"]
let hourBranchNames = branches.map { $0 + "时" }

func lunarLeapMonth(_ year: Int) -> Int {
    guard year >= 1900 && year <= 2100 else { return 0 }
    return lunarInfo[year - 1900] & 0x0f
}
func lunarLeapDayCount(_ year: Int) -> Int {
    guard lunarLeapMonth(year) != 0 else { return 0 }
    return (lunarInfo[year - 1900] & 0x10000) != 0 ? 30 : 29
}
func lunarMonthDayCount(year: Int, month: Int, isLeap: Bool) -> Int {
    guard year >= 1900 && year <= 2100 && month >= 1 && month <= 12 else { return 29 }
    if isLeap { return lunarLeapMonth(year) == month ? lunarLeapDayCount(year) : 29 }
    return (lunarInfo[year - 1900] & (0x10000 >> month)) != 0 ? 30 : 29
}
func lunarYearDayCount(_ year: Int) -> Int {
    var sum = 348
    var bit = 0x8000
    while bit > 0x8 {
        if (lunarInfo[year - 1900] & bit) != 0 { sum += 1 }
        bit >>= 1
    }
    return sum + lunarLeapDayCount(year)
}
// 连续天数转公历年月日（与 daysFromCivil 互逆）
func civilFromDays(_ z0: Int) -> (Int, Int, Int) {
    let z = z0 + 719468
    let era = (z >= 0 ? z : z - 146096) / 146097
    let doe = z - era * 146097
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
    var y = yoe + era * 400
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
    let mp = (5 * doy + 2) / 153
    let d = doy - (153 * mp + 2) / 5 + 1
    let m = mp < 10 ? mp + 3 : mp - 9
    if m <= 2 { y += 1 }
    return (y, m, d)
}
// 农历转公历；超出历表或日期不存在（小月选三十、非闰月选闰）返回空
func lunarToSolar(year: Int, month: Int, day: Int, isLeap: Bool) -> (Int, Int, Int)? {
    guard year >= 1900 && year <= 2100 && month >= 1 && month <= 12 else { return nil }
    if isLeap && lunarLeapMonth(year) != month { return nil }
    guard day >= 1 && day <= lunarMonthDayCount(year: year, month: month, isLeap: isLeap) else { return nil }
    var offset = 0
    for yy in 1900..<year { offset += lunarYearDayCount(yy) }
    for mm in 1..<month {
        offset += lunarMonthDayCount(year: year, month: mm, isLeap: false)
        if lunarLeapMonth(year) == mm { offset += lunarLeapDayCount(year) }
    }
    if isLeap { offset += lunarMonthDayCount(year: year, month: month, isLeap: false) }
    offset += day - 1
    return civilFromDays(daysFromCivil(1900, 1, 31) + offset)
}
// 公历转农历（旧档案存的公历日期靠它换算显示）
func solarToLunar(year: Int, month: Int, day: Int) -> LunarDate? {
    var offset = daysFromCivil(year, month, day) - daysFromCivil(1900, 1, 31)
    guard offset >= 0 else { return nil }
    var y = 1900
    while y <= 2100 && offset >= lunarYearDayCount(y) {
        offset -= lunarYearDayCount(y)
        y += 1
    }
    guard y <= 2100 else { return nil }
    var m = 1
    var leap = false
    while true {
        let md = lunarMonthDayCount(year: y, month: m, isLeap: leap)
        if offset < md { break }
        offset -= md
        if !leap && lunarLeapMonth(y) == m {
            leap = true
        } else {
            leap = false
            m += 1
        }
    }
    return LunarDate(year: y, month: m, day: offset + 1, isLeap: leap)
}
func lunarYearGanzhiText(_ year: Int) -> String {
    stems[mod(year - 4, 10)] + branches[mod(year - 4, 12)] + zodiacs[mod(year - 4, 12)] + "年"
}
func lunarDateText(_ l: LunarDate) -> String {
    "\(l.year)年（\(lunarYearGanzhiText(l.year))）\(l.isLeap ? "闰" : "")\(lunarMonthNames[l.month - 1])\(lunarDayNames[l.day - 1])"
}

// MARK: - 数据模型与存储

struct Profile: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String = ""
    var isMale: Bool = true
    var birth: Date = Calendar(identifier: .gregorian).date(from: DateComponents(year: 1990, month: 1, day: 1, hour: 12)) ?? Date()
    var hourKnown: Bool = true
    var place: String = ""
    var displayName: String { name.isEmpty ? "未命名" : name }
    // 档案里存的是换算后的公历日期，旧档案打开自动换算成农历显示，不清空不丢失
    var lunarBirth: LunarDate? {
        let (y, m, d) = ymd(birth)
        return solarToLunar(year: y, month: m, day: d)
    }
    var lunarBirthText: String { lunarBirth.map { lunarDateText($0) } ?? "农历超出历表范围" }
    var hourBranchText: String {
        guard hourKnown else { return "时辰未知" }
        let h = Calendar(identifier: .gregorian).component(.hour, from: birth)
        return hourBranchNames[mod((h + 1) / 2, 12)]
    }
    var bazi: Bazi {
        let (y, m, d) = ymd(birth)
        let h = Calendar(identifier: .gregorian).component(.hour, from: birth)
        return calcBazi(year: y, month: m, day: d, hour: hourKnown ? h : nil, isMale: isMale)
    }
}

struct HistoryItem: Codable, Identifiable {
    var id: String = UUID().uuidString
    var date: Date = Date()
    var title: String
    var detail: String
}

let moduleDefs: [(String, String, String)] = [
    ("bazi", "生辰八字", "四柱排盘、五行十神、大运流年"),
    ("daily", "每日运势", "财运事业感情健康指数与宜忌"),
    ("huangli", "今日黄历", "农历干支、宜忌冲煞、吉时"),
    ("sign", "抽签问事", "默念问题抽一签"),
    ("tarot", "塔罗占卜", "78张牌单张与三张牌阵"),
    ("astro", "星座运势", "十二星座今日与本周"),
    ("name", "姓名测算", "笔画五格与总评"),
    ("match", "姻缘合盘", "生肖星座五行配对")
]

final class Store: ObservableObject {
    @Published var profiles: [Profile] = []
    @Published var selectedID: String = ""
    @Published var modules: [String: Bool] = [:]
    @Published var signHistory: [HistoryItem] = []
    @Published var tarotHistory: [HistoryItem] = []

    init() { load() }

    var current: Profile {
        profiles.first(where: { $0.id == selectedID }) ?? profiles.first ?? Profile()
    }
    func moduleOn(_ key: String) -> Bool { modules[key] ?? true }
    func setModule(_ key: String, _ on: Bool) { modules[key] = on; save() }

    func load() {
        let ud = UserDefaults.standard
        if let data = ud.data(forKey: "fortune_profiles"),
           let v = try? JSONDecoder().decode([Profile].self, from: data) { profiles = v }
        if profiles.isEmpty { profiles = [Profile(name: "本人")] }
        selectedID = ud.string(forKey: "fortune_selected") ?? profiles[0].id
        if let data = ud.data(forKey: "fortune_modules"),
           let v = try? JSONDecoder().decode([String: Bool].self, from: data) { modules = v }
        if let data = ud.data(forKey: "fortune_sign_history"),
           let v = try? JSONDecoder().decode([HistoryItem].self, from: data) { signHistory = v }
        if let data = ud.data(forKey: "fortune_tarot_history"),
           let v = try? JSONDecoder().decode([HistoryItem].self, from: data) { tarotHistory = v }
    }
    func save() {
        let ud = UserDefaults.standard
        if let d = try? JSONEncoder().encode(profiles) { ud.set(d, forKey: "fortune_profiles") }
        ud.set(selectedID, forKey: "fortune_selected")
        if let d = try? JSONEncoder().encode(modules) { ud.set(d, forKey: "fortune_modules") }
        if let d = try? JSONEncoder().encode(signHistory) { ud.set(d, forKey: "fortune_sign_history") }
        if let d = try? JSONEncoder().encode(tarotHistory) { ud.set(d, forKey: "fortune_tarot_history") }
    }
    func addSignHistory(_ item: HistoryItem) {
        signHistory.insert(item, at: 0)
        if signHistory.count > 100 { signHistory = Array(signHistory.prefix(100)) }
        save()
    }
    func addTarotHistory(_ item: HistoryItem) {
        tarotHistory.insert(item, at: 0)
        if tarotHistory.count > 100 { tarotHistory = Array(tarotHistory.prefix(100)) }
        save()
    }
}

// MARK: - 自动更新（打开自动查、多地址并行取最新、只弹最新版）

struct UpdateInfo: Decodable {
    var version: Int
    var build: Int?
    var versionName: String?
    var ipaUrl: String?
    var notes: String?
}

final class UpdateChecker: ObservableObject {
    @Published var pending: UpdateInfo? = nil
    // 国内可达镜像优先，raw 与中转兜底；清单 fortune-update.json 在打包仓根目录
    let urls = [
        "https://gh-proxy.com/https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/fortune-update.json",
        "https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/fortune-update.json",
        "https://gold-levels.shunan.workers.dev/fortune-update.json"
    ]
    func check() {
        Task {
            var best: UpdateInfo? = nil
            await withTaskGroup(of: UpdateInfo?.self) { group in
                for u in urls {
                    group.addTask {
                        guard let url = URL(string: u + "?t=\(Int(Date().timeIntervalSince1970))") else { return nil }
                        var req = URLRequest(url: url)
                        req.timeoutInterval = 6
                        guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
                        return try? JSONDecoder().decode(UpdateInfo.self, from: data)
                    }
                }
                for await r in group {
                    if let r = r, (r.build ?? r.version) > (best?.build ?? best?.version ?? 0) { best = r }
                }
            }
            if let b = best, (b.build ?? b.version) > appBuild {
                await MainActor.run { self.pending = b }
            }
        }
    }
}

// MARK: - 界面组件

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(red: 0.13, green: 0.10, blue: 0.16))
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.yellow.opacity(0.35), lineWidth: 1))
    }
}

struct ScoreBar: View {
    var label: String
    var value: Int
    var body: some View {
        HStack(spacing: 10) {
            Text(label).frame(width: 64, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.15))
                    RoundedRectangle(cornerRadius: 5).fill(Color.yellow)
                        .frame(width: geo.size.width * CGFloat(min(100, max(0, value))) / 100)
                }
            }.frame(height: 10)
            Text("\(value)").frame(width: 36, alignment: .trailing).foregroundColor(.yellow)
        }
    }
}

@main
struct FortuneApp: App {
    @StateObject var store = Store()
    @StateObject var updater = UpdateChecker()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(updater)
                .preferredColorScheme(.dark)
                .environment(\.locale, Locale(identifier: "zh-Hans"))
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var updater: UpdateChecker
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // 左上角统一「淑楠算命」
                    HStack {
                        Text("淑楠算命").font(.system(size: 26, weight: .bold)).foregroundColor(.yellow)
                        Spacer()
                        Text("版本\(appVersion)").font(.footnote).foregroundColor(.gray)
                    }
                    profileBar
                    ForEach(moduleDefs, id: \.0) { def in
                        if store.moduleOn(def.0) {
                            NavigationLink(destination: moduleView(def.0)) {
                                Card {
                                    Text(def.1).font(.headline).foregroundColor(.white)
                                    Text(def.2).font(.subheadline).foregroundColor(.gray)
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                    Card {
                        Text("模块开关").font(.headline).foregroundColor(.yellow)
                        ForEach(moduleDefs, id: \.0) { def in
                            Toggle(def.1, isOn: Binding(
                                get: { store.moduleOn(def.0) },
                                set: { store.setModule(def.0, $0) }))
                        }
                        Text("关掉的模块不在首页显示，选择会被记住，更新不清空。")
                            .font(.footnote).foregroundColor(.gray)
                    }
                    Text(disclaimerText).font(.footnote).foregroundColor(.gray)
                }
                .padding(16)
            }
            .background(Color(red: 0.07, green: 0.05, blue: 0.10).ignoresSafeArea())
            .navigationBarHidden(true)
        }
        .onAppear { updater.check() }
        .alert("有新版本", isPresented: Binding(
            get: { updater.pending != nil },
            set: { if !$0 { updater.pending = nil } })) {
            if let p = updater.pending, let u = p.ipaUrl, !u.isEmpty, let url = URL(string: u) {
                Button("下载更新") { UIApplication.shared.open(url); updater.pending = nil }
            }
            Button("稍后再说", role: .cancel) { updater.pending = nil }
        } message: {
            Text(updater.pending.map { "最新版本 \($0.versionName ?? "")（构建\($0.build ?? $0.version)）\n\($0.notes ?? "")" } ?? "")
        }
    }

    var profileBar: some View {
        Card {
            HStack {
                Text("当前档案").foregroundColor(.gray)
                Menu(store.current.displayName) {
                    ForEach(store.profiles) { p in
                        Button(p.displayName) { store.selectedID = p.id; store.save() }
                    }
                }.foregroundColor(.yellow)
                Spacer()
                NavigationLink("档案管理") { ProfileListView() }.foregroundColor(.yellow)
            }
            let p = store.current
            Text("\(p.isMale ? "男" : "女") · 农历\(p.lunarBirthText) · \(p.hourBranchText)\(p.place.isEmpty ? "" : " · " + p.place)")
                .font(.subheadline).foregroundColor(.gray)
        }
    }

    @ViewBuilder
    func moduleView(_ key: String) -> some View {
        switch key {
        case "bazi": BaziView()
        case "daily": DailyView()
        case "huangli": HuangliView()
        case "sign": SignView()
        case "tarot": TarotView()
        case "astro": AstroView()
        case "name": NameView()
        default: MatchView()
        }
    }
}

// MARK: - 农历生日选择（年干支生肖、月、日子大小月、闰月、时辰）

struct LunarBirthPicker: View {
    var title: String
    @Binding var date: Date
    @Binding var hourKnown: Bool
    var showHour: Bool
    @State private var year: Int
    @State private var month: Int
    @State private var day: Int
    @State private var isLeap: Bool
    @State private var hourBranch: Int // -1为时辰未知，0到11为子时到亥时

    init(title: String, date: Binding<Date>, hourKnown: Binding<Bool>, showHour: Bool) {
        self.title = title
        _date = date
        _hourKnown = hourKnown
        self.showHour = showHour
        let (y, m, d) = ymd(date.wrappedValue)
        let lunar = solarToLunar(year: y, month: m, day: d)
            ?? LunarDate(year: min(2100, max(1900, y)), month: 1, day: 1, isLeap: false)
        _year = State(initialValue: lunar.year)
        _month = State(initialValue: lunar.month)
        _day = State(initialValue: lunar.day)
        _isLeap = State(initialValue: lunar.isLeap)
        let h = Calendar(identifier: .gregorian).component(.hour, from: date.wrappedValue)
        _hourBranch = State(initialValue: hourKnown.wrappedValue ? mod((h + 1) / 2, 12) : -1)
    }

    var leapMonth: Int { lunarLeapMonth(year) }
    var yearBinding: Binding<Int> {
        Binding(get: { year }, set: { year = $0; clampDay() })
    }
    var monthBinding: Binding<Int> {
        Binding(get: { month }, set: { month = $0; clampDay() })
    }
    var leapBinding: Binding<Bool> {
        Binding(get: { isLeap }, set: { on in
            isLeap = on
            if on && leapMonth != 0 { month = leapMonth }
            clampDay()
        })
    }
    func clampDay() {
        if isLeap && month != leapMonth { isLeap = false }
        if day > maxDay { day = maxDay }
    }
    var maxDay: Int { lunarMonthDayCount(year: year, month: month, isLeap: isLeap) }
    var previewText: String {
        let lunar = LunarDate(year: year, month: month, day: min(day, maxDay), isLeap: isLeap)
        let sizeText = maxDay == 30 ? "本月大月三十天" : "本月小月廿九天"
        if let s = lunarToSolar(year: year, month: month, day: lunar.day, isLeap: isLeap) {
            return "农历\(lunarDateText(lunar))，对应公历\(s.0)年\(s.1)月\(s.2)日；\(sizeText)。"
        }
        return "农历\(lunarDateText(lunar))；\(sizeText)。"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            HStack(spacing: 0) {
                Text("农历年").frame(maxWidth: .infinity)
                Text("农历月").frame(maxWidth: .infinity)
                Text("农历日").frame(maxWidth: .infinity)
            }.font(.footnote).foregroundColor(.gray)
            HStack(spacing: 0) {
                Picker("农历年", selection: yearBinding) {
                    ForEach(1900...2100, id: \.self) { y in
                        Text("\(y)年\(lunarYearGanzhiText(y))").font(.footnote).tag(y)
                    }
                }.pickerStyle(.wheel).frame(maxWidth: .infinity).clipped()
                Picker("农历月", selection: monthBinding) {
                    ForEach(1...12, id: \.self) { m in
                        Text(lunarMonthNames[m - 1]).tag(m)
                    }
                }.pickerStyle(.wheel).frame(maxWidth: .infinity).clipped()
                Picker("农历日", selection: $day) {
                    ForEach(1...maxDay, id: \.self) { d in
                        Text(lunarDayNames[d - 1]).tag(d)
                    }
                }.pickerStyle(.wheel).frame(maxWidth: .infinity).clipped()
            }.frame(height: 120)
            if leapMonth != 0 {
                Toggle("闰\(lunarMonthNames[leapMonth - 1])（今年有闰月）", isOn: leapBinding)
            }
            if showHour {
                Picker("出生时辰", selection: $hourBranch) {
                    Text("时辰未知").tag(-1)
                    ForEach(0..<12, id: \.self) { i in
                        Text(hourBranchNames[i]).tag(i)
                    }
                }
            }
            Text(previewText).font(.footnote).foregroundColor(.gray)
        }
        .onChange(of: year) { _ in normalizeAndApply() }
        .onChange(of: month) { _ in normalizeAndApply() }
        .onChange(of: day) { _ in normalizeAndApply() }
        .onChange(of: isLeap) { on in
            if on && leapMonth != 0 && month != leapMonth { month = leapMonth }
            normalizeAndApply()
        }
        .onChange(of: hourBranch) { _ in applyDate(hourChanged: true) }
    }

    func normalizeAndApply() {
        if isLeap && month != leapMonth { isLeap = false }
        if day > maxDay { day = maxDay }
        applyDate(hourChanged: false)
    }
    func applyDate(hourChanged: Bool) {
        guard let s = lunarToSolar(year: year, month: month, day: min(day, maxDay), isLeap: isLeap) else { return }
        let cal = Calendar(identifier: .gregorian)
        var hour = cal.component(.hour, from: date)
        let minute = cal.component(.minute, from: date)
        if showHour && hourChanged {
            if hourBranch >= 0 {
                hourKnown = true
                hour = hourBranch * 2 // 子时取零时、丑时取二时，依次类推
            } else {
                hourKnown = false
            }
        }
        if let newDate = cal.date(from: DateComponents(year: s.0, month: s.1, day: s.2, hour: hour, minute: minute)),
           newDate != date {
            date = newDate
        }
    }
}

struct ProfileListView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List {
            ForEach(store.profiles) { p in
                NavigationLink(destination: ProfileEditView(profileID: p.id)) {
                    HStack {
                        Text(p.displayName)
                        if p.id == store.selectedID { Text("当前").foregroundColor(.yellow).font(.footnote) }
                        Spacer()
                        Text("农历\(p.lunarBirth?.year ?? ymd(p.birth).0)年").foregroundColor(.gray)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        store.profiles.removeAll(where: { $0.id == p.id })
                        if store.profiles.isEmpty { store.profiles = [Profile(name: "本人")] }
                        if !store.profiles.contains(where: { $0.id == store.selectedID }) {
                            store.selectedID = store.profiles[0].id
                        }
                        store.save()
                    } label: { Text("删除") }
                }
            }
            Button("新增档案") {
                let p = Profile(name: "新档案")
                store.profiles.append(p)
                store.selectedID = p.id
                store.save()
            }
        }
        .navigationTitle("档案管理")
    }
}

struct ProfileEditView: View {
    @EnvironmentObject var store: Store
    var profileID: String
    var index: Int? { store.profiles.firstIndex(where: { $0.id == profileID }) }
    var body: some View {
        Group {
            if let i = index {
                Form {
                    Section("基本信息") {
                        TextField("姓名（可选）", text: $store.profiles[i].name)
                        Picker("性别", selection: $store.profiles[i].isMale) {
                            Text("男").tag(true)
                            Text("女").tag(false)
                        }.pickerStyle(.segmented)
                        TextField("出生地（可选）", text: $store.profiles[i].place)
                    }
                    Section("出生农历") {
                        LunarBirthPicker(title: "农历生日", date: $store.profiles[i].birth,
                                         hourKnown: $store.profiles[i].hourKnown, showHour: true)
                    }
                    Section {
                        Button("设为当前档案") { store.selectedID = profileID; store.save() }
                        Button("保存") { store.save() }
                    }
                    Section {
                        Text("生日按农历选，软件自动换算公历排盘；时辰未知时只排年、月、日三柱，不硬凑时柱。出生地仅作记录，本版未做真太阳时校正。")
                            .font(.footnote).foregroundColor(.gray)
                    }
                }
            } else {
                Text("档案不存在")
            }
        }
        .navigationTitle("编辑档案")
        .onDisappear { store.save() }
    }
}

// MARK: - 生辰八字

struct BaziView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let p = store.current
        let b = p.bazi
        let (by, bm, bd) = ymd(p.birth)
        let pillars: [(String, Pillar?)] = [("年柱", b.yearP), ("月柱", b.monthP), ("日柱", b.dayP), ("时柱", b.hourP)]
        let nowYear = ymd(Date()).0
        let flowYear = Pillar(stem: mod(nowYear - 4, 10), branch: mod(nowYear - 4, 12))
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("\(p.displayName) · \(p.isMale ? "男命" : "女命")").font(.headline).foregroundColor(.yellow)
                    Text("农历生日：\(p.lunarBirthText) · \(p.hourBranchText)").font(.subheadline)
                    Text("公历对照：\(by)年\(bm)月\(bd)日，按农历生日换算公历排盘。")
                        .font(.subheadline).foregroundColor(.gray)
                    HStack(spacing: 10) {
                        ForEach(pillars, id: \.0) { item in
                            VStack(spacing: 4) {
                                Text(item.0).font(.footnote).foregroundColor(.gray)
                                Text(item.1?.text ?? "未知").font(.system(size: 26, weight: .bold))
                                    .foregroundColor(item.0 == "日柱" ? .yellow : .white)
                                Text(item.1?.elementText ?? "—").font(.footnote).foregroundColor(.gray)
                                Text(item.1.map { $0 == b.dayP ? "日主" : tenGod(dayStem: b.dayP.stem, otherStem: $0.stem) } ?? "—")
                                    .font(.footnote).foregroundColor(.orange)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                    Text("生肖\(zodiacs[b.yearP.branch]) · 日主\(stems[b.dayP.stem])\(elements[b.dayMasterElement]) · 命局\(b.strong ? "偏强" : "偏弱")（粗判）")
                }
                Card {
                    Text("五行个数").font(.headline).foregroundColor(.yellow)
                    ForEach(0..<5, id: \.self) { i in
                        ScoreBar(label: elements[i], value: b.elementCounts[i] * 100 / max(1, b.elementCounts.reduce(0, +)))
                    }
                    let fav = b.strong
                        ? [elements[mod(b.dayMasterElement + 1, 5)], elements[mod(b.dayMasterElement + 2, 5)], elements[mod(b.dayMasterElement + 3, 5)]]
                        : [elements[mod(b.dayMasterElement - 1, 5)], elements[b.dayMasterElement]]
                    Text("喜用神参考：\(fav.joined(separator: "、"))。\(b.strong ? "日主偏强，宜泄秀、生财、受制，忌再添生扶。" : "日主偏弱，宜得生扶，忌克泄太过。")这是粗判参考，格局喜忌需结合月令与组合细看。")
                        .font(.subheadline)
                }
                Card {
                    Text("十神简析").font(.headline).foregroundColor(.yellow)
                    Text("年干\(tenGod(dayStem: b.dayP.stem, otherStem: b.yearP.stem))、月干\(tenGod(dayStem: b.dayP.stem, otherStem: b.monthP.stem))\(b.hourP.map { "、时干" + tenGod(dayStem: b.dayP.stem, otherStem: $0.stem) } ?? "")。月令为\(branches[b.monthP.branch])月（\(elements[branchElement[b.monthP.branch]])旺），\(elementRelationText(dayElement: b.dayMasterElement, otherElement: branchElement[b.monthP.branch]))。")
                        .font(.subheadline)
                }
                Card {
                    Text("大运（\(b.luckForward ? "顺排" : "逆排")，约\(String(format: "%.1f", b.luckStartAge))岁起运）")
                        .font(.headline).foregroundColor(.yellow)
                    ForEach(0..<b.luckPillars.count, id: \.self) { i in
                        let start = b.luckStartAge + Double(i * 10)
                        HStack {
                            Text("\(String(format: "%.0f", start))–\(String(format: "%.0f", start + 9))岁")
                                .frame(width: 90, alignment: .leading).foregroundColor(.gray)
                            Text(b.luckPillars[i].text).font(.headline)
                            Text(elementRelationText(dayElement: b.dayMasterElement, otherElement: stemElement[b.luckPillars[i].stem]))
                                .foregroundColor(.orange)
                        }
                    }
                    Text("起运岁数按到相邻节气天数除以3近似。").font(.footnote).foregroundColor(.gray)
                }
                Card {
                    Text("流年提示").font(.headline).foregroundColor(.yellow)
                    Text("\(nowYear)年为\(flowYear.text)年（\(zodiacs[flowYear.branch])年），对日主为\(tenGod(dayStem: b.dayP.stem, otherStem: flowYear.stem))、\(elementRelationText(dayElement: b.dayMasterElement, otherElement: stemElement[flowYear.stem]))。流年只看大方向，具体吉凶要与大运、原局合看，不作确定性承诺。")
                        .font(.subheadline)
                }
                Text("算法口径：年柱以立春（约2月4日）为界，月柱以节气近似日期为界，不是精确天文节气时刻，节气交界前后出生可能差一柱；日柱以2000年1月1日戊午日为锚点推算，23时后按次日；未做真太阳时校正。")
                    .font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("生辰八字")
    }
}

// MARK: - 每日运势

struct DailyView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let p = store.current
        let seed = p.id + "|" + dateKey(Date()) + "|" + String(ymd(p.birth).0)
        let yiPool = ["整理计划", "主动沟通", "学习新知", "运动出汗", "理财复盘", "拜访长辈", "清理桌面", "早睡早起"]
        let jiPool = ["冲动消费", "熬夜透支", "与人争执", "拖延要事", "暴饮暴食", "轻信承诺"]
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("\(p.displayName)今日运势").font(.headline).foregroundColor(.yellow)
                    ScoreBar(label: "财运", value: seededInt(seed, 1, 52...98))
                    ScoreBar(label: "事业", value: seededInt(seed, 2, 52...98))
                    ScoreBar(label: "感情", value: seededInt(seed, 3, 52...98))
                    ScoreBar(label: "健康", value: seededInt(seed, 4, 55...98))
                    Text("综合指数 \(seededInt(seed, 5, 55...97))，幸运数字 \(seededInt(seed, 6, 0...9))，幸运色\(seededPick(seed, 7, ["金色", "红色", "绿色", "蓝色", "白色", "紫色"]))。")
                }
                Card {
                    Text("今日宜忌").font(.headline).foregroundColor(.yellow)
                    Text("宜：\(seededPick(seed, 11, yiPool))、\(seededPick(seed, 12, yiPool))")
                    Text("忌：\(seededPick(seed, 13, jiPool))、\(seededPick(seed, 14, jiPool))")
                    Text(seededPick(seed, 15, [
                        "今天适合把手头的事收尾，稳扎稳打比冒进更划算。",
                        "人际上有小惊喜，主动打个招呼可能打开新局面。",
                        "财运宜守不宜攻，大额支出先放一放再决定。",
                        "精力不错，适合攻克拖了很久的难题。",
                        "感情上多听少说，一句体贴话胜过长篇解释。",
                        "注意作息，身体的小信号别硬扛。"
                    ])).font(.subheadline)
                }
                Text("同一人同一天结果固定，明天自动更新。").font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("每日运势")
    }
}

// MARK: - 黄历

struct HuangliView: View {
    var body: some View {
        let today = Date()
        let (y, m, d) = ymd(today)
        let chinese = Calendar(identifier: .chinese)
        let lc = chinese.dateComponents([.year, .month, .day], from: today)
        let lunarMonths = ["正月","二月","三月","四月","五月","六月","七月","八月","九月","十月","冬月","腊月"]
        let lunarDays = ["初一","初二","初三","初四","初五","初六","初七","初八","初九","初十",
                         "十一","十二","十三","十四","十五","十六","十七","十八","十九","二十",
                         "廿一","廿二","廿三","廿四","廿五","廿六","廿七","廿八","廿九","三十"]
        let lm = min(12, max(1, lc.month ?? 1)), ld = min(30, max(1, lc.day ?? 1))
        let b = calcBazi(year: y, month: m, day: d, hour: 12, isMale: true)
        let seed = "huangli|" + dateKey(today)
        let yiPool = ["祈福", "出行", "签约", "开业", "搬家", "嫁娶", "求财", "学习", "会友", "修造"]
        let jiPool = ["动土", "远行", "借贷", "争执", "安葬", "开仓", "夜行", "手术"]
        let clash = zodiacs[mod(b.dayP.branch + 6, 12)]
        let shaDir = ["东","南","西","北"][seededInt(seed, 1, 0...3)]
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("\(y)年\(m)月\(d)日").font(.title3.bold()).foregroundColor(.yellow)
                    Text("农历\(lunarMonths[lm - 1])\(lunarDays[ld - 1])")
                    Text("干支：\(b.yearP.text)年 \(b.monthP.text)月 \(b.dayP.text)日")
                    Text("生肖\(zodiacs[b.yearP.branch]) · 日冲\(clash)（冲\(clash)煞\(shaDir)）")
                }
                Card {
                    Text("宜").font(.headline).foregroundColor(.green)
                    Text([seededPick(seed, 11, yiPool), seededPick(seed, 12, yiPool), seededPick(seed, 13, yiPool)].joined(separator: "、"))
                    Text("忌").font(.headline).foregroundColor(.red)
                    Text([seededPick(seed, 14, jiPool), seededPick(seed, 15, jiPool)].joined(separator: "、"))
                }
                Card {
                    Text("吉时参考").font(.headline).foregroundColor(.yellow)
                    let hours = (0..<3).map { i -> String in
                        let hb = seededInt(seed, 20 + i, 0...11)
                        return "\(branches[hb])时（\(mod(hb * 2 - 1, 24))–\(mod(hb * 2 + 1, 24))点）"
                    }
                    Text(hours.joined(separator: "、"))
                    Text("宜忌与吉时为传统历法风格的参考排布，非权威老黄历逐日校订。")
                        .font(.footnote).foregroundColor(.gray)
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("今日黄历")
    }
}

// MARK: - 抽签问事（签诗为本软件自写，非任何签书原文）

struct SignStick {
    var level: String
    var poem: String
    var meaning: String
}

let signSticks: [SignStick] = [
    SignStick(level: "上上", poem: "春风得意马蹄疾，一日看尽长安花", meaning: "时机成熟，顺势而为，所求之事有好结果，但别得意忘形。"),
    SignStick(level: "上上", poem: "云开雾散见青天，柳暗花明又一村", meaning: "困局将解，转机已到，坚持最后一程。"),
    SignStick(level: "上吉", poem: "山重水复疑无路，船到桥头自然直", meaning: "眼下看不清全貌，先走好下一步，答案在路上。"),
    SignStick(level: "上吉", poem: "积沙成塔非一日，滴水穿石靠恒心", meaning: "靠积累取胜，急不得，按计划推进必有回报。"),
    SignStick(level: "中吉", poem: "守得云开见月明，静待花开终有时", meaning: "需要耐心等待，时机未到不宜强求。"),
    SignStick(level: "中吉", poem: "退一步来天地宽，让三分去心自安", meaning: "退让不是认输，换个角度反而海阔天空。"),
    SignStick(level: "中平", poem: "风平浪静好行船，无风无浪亦无澜", meaning: "平稳无大碍，也无大进，适合守成整理。"),
    SignStick(level: "中平", poem: "半亩方塘一鉴开，天光云影共徘徊", meaning: "心静则明，先理清思路再行动。"),
    SignStick(level: "中平", poem: "路漫漫其修远兮，上下求索莫停步", meaning: "过程漫长，方向没错，继续求索。"),
    SignStick(level: "下吉", poem: "逆水行舟用力撑，一篙松劲退千寻", meaning: "正处逆境，一松劲就倒退，咬牙撑住这一段。"),
    SignStick(level: "下吉", poem: "屋漏偏逢连夜雨，行船又遇打头风", meaning: "麻烦叠加，先止损稳住，别扩大投入。"),
    SignStick(level: "下下", poem: "山雨欲来风满楼，未雨绸缪早当先", meaning: "风险在靠近，提前防备，暂缓重大决定。"),
    SignStick(level: "上上", poem: "大鹏一日同风起，扶摇直上九万里", meaning: "贵人助力、势头正盛，抓住机会大胆推进。"),
    SignStick(level: "上吉", poem: "有心栽花花不开，无心插柳柳成荫", meaning: "刻意强求不得，放松心态反而有意外收获。"),
    SignStick(level: "中吉", poem: "宝剑锋从磨砺出，梅花香自苦寒来", meaning: "吃过的苦会变成底气，磨炼期过后见真章。"),
    SignStick(level: "中平", poem: "不识庐山真面目，只缘身在此山中", meaning: "当局者迷，找个局外人聊聊或先放一放。"),
    SignStick(level: "中平", poem: "问渠那得清如许，为有源头活水来", meaning: "补充新知、换个信息源，问题自解。"),
    SignStick(level: "下吉", poem: "冰冻三尺非一日，解冻还需慢功夫", meaning: "积压已久的问题急解不了，慢慢化。"),
    SignStick(level: "上吉", poem: "长风破浪会有时，直挂云帆济沧海", meaning: "低谷是暂时的，目标在前方，扬帆出发。"),
    SignStick(level: "中吉", poem: "采菊东篱下，悠然见南山", meaning: "适合放慢节奏，休整之后状态更好。"),
    SignStick(level: "中平", poem: "纸上得来终觉浅，绝知此事要躬行", meaning: "别光想，动手试一小步就知道答案。"),
    SignStick(level: "下吉", poem: "一着不慎满盘输，步步为营莫贪功", meaning: "关键一步要慎重，贪快容易全盘被动。"),
    SignStick(level: "上上", poem: "春色满园关不住，一枝红杏出墙来", meaning: "好事藏不住，喜讯将至，主动分享喜悦。"),
    SignStick(level: "中平", poem: "行到水穷处，坐看云起时", meaning: "走到尽头就坐下看看，新的路会在等待中出现。")
]

struct SignView: View {
    @EnvironmentObject var store: Store
    @State var question = ""
    @State var category = "财运"
    @State var result: (Int, SignStick)? = nil
    let categories = ["财运", "事业", "感情", "健康", "出行", "其他"]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("默念你的问题，再抽一签").font(.headline).foregroundColor(.yellow)
                    TextField("想问什么（可不填）", text: $question)
                        .textFieldStyle(.roundedBorder)
                    Picker("类别", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.segmented)
                    Button("抽签") { draw() }
                        .font(.headline).frame(maxWidth: .infinity).padding(10)
                        .background(Color.yellow).foregroundColor(.black).cornerRadius(10)
                }
                if let r = result {
                    Card {
                        Text("第\(r.0)签 · \(r.1.level)").font(.title3.bold()).foregroundColor(.yellow)
                        Text(r.1.poem).font(.title3)
                        Text("解签：\(r.1.meaning)")
                        Text("就\(category)而言：\(categoryAdvice(category, level: r.1.level))")
                            .font(.subheadline).foregroundColor(.orange)
                    }
                }
                if !store.signHistory.isEmpty {
                    Card {
                        Text("抽签历史").font(.headline).foregroundColor(.yellow)
                        ForEach(store.signHistory.prefix(10)) { h in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(h.title).font(.subheadline.bold())
                                Text(displayHistoryDetail(h.detail)).font(.footnote).foregroundColor(.gray)
                            }
                        }
                    }
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("抽签问事")
    }
    func draw() {
        let idx = Int.random(in: 0..<signSticks.count)
        let stick = signSticks[idx]
        result = (idx + 1, stick)
        let q = question.isEmpty ? category : question
        store.addSignHistory(HistoryItem(
            title: "第\(idx + 1)签 \(stick.level) · \(q)",
            detail: "\(chineseDate(Date()))，\(stick.poem)。\(stick.meaning)"))
    }
    func categoryAdvice(_ c: String, level: String) -> String {
        let good = level.hasPrefix("上")
        let bad = level.hasPrefix("下")
        switch c {
        case "财运": return good ? "财气顺，可适度进取，但不做赌博式投入。" : (bad ? "守财为先，大额支出与借贷先缓。" : "收支平衡，适合记账复盘。")
        case "事业": return good ? "推进项目、主动争取，贵人在身边。" : (bad ? "低调避锋芒，先把基本盘稳住。" : "按部就班，把细节做扎实。")
        case "感情": return good ? "主动表达心意，关系有望升温。" : (bad ? "避免争执，给彼此一点空间。" : "细水长流，日常陪伴最重要。")
        case "健康": return good ? "状态回升，适合开始运动计划。" : (bad ? "注意休息，身体不适及时就医，不要只靠占卜。" : "作息规律，饮食清淡。")
        case "出行": return good ? "出行顺利，可按计划出发。" : (bad ? "行程宜改期或多留余量，注意安全。" : "可出行，提前查好路线天气。")
        default: return good ? "顺势而为。" : (bad ? "暂缓决定，先防风险。" : "稳步推进。")
        }
    }
}

// MARK: - 塔罗（78张，释义为本软件自写简短关键词）

struct TarotCard: Identifiable {
    var id: Int
    var name: String
    var upright: String
    var reversed: String
}

func buildTarotDeck() -> [TarotCard] {
    let majors: [(String, String, String)] = [
        ("愚者", "新开始、勇气、自由", "鲁莽、迟疑、逃避"),
        ("魔术师", "行动力、资源、创造", "分心、操控、未发挥"),
        ("女祭司", "直觉、沉静、内在智慧", "忽视直觉、秘密、浮躁"),
        ("皇后", "丰盛、滋养、创造力", "依赖、停滞、过度付出"),
        ("皇帝", "秩序、掌控、稳定", "僵化、强势、失控"),
        ("教皇", "传统、指引、学习", "打破常规、质疑、束缚"),
        ("恋人", "选择、契合、真心", "犹豫、分歧、诱惑"),
        ("战车", "前进、意志、胜利", "失控、方向不明、受阻"),
        ("力量", "耐心、柔韧、内在力量", "自我怀疑、急躁、脆弱"),
        ("隐者", "独处、反思、寻找答案", "孤立、逃避、迷茫"),
        ("命运之轮", "转机、周期、好运", "逆境、抗拒变化、延迟"),
        ("正义", "公平、因果、决断", "偏颇、逃避责任、失衡"),
        ("倒吊人", "换个角度、等待、放下", "拖延、无谓牺牲、固执"),
        ("死神", "结束、蜕变、新生", "抗拒结束、停滞、恐惧"),
        ("节制", "平衡、调和、耐心", "失衡、急躁、过度"),
        ("恶魔", "欲望、束缚、执念", "解脱、看清、放手"),
        ("高塔", "突变、打破、真相", "勉强维持、延迟崩塌、恐惧改变"),
        ("星星", "希望、疗愈、灵感", "失望、信心不足、迷茫"),
        ("月亮", "潜意识、不安、梦境", "真相浮现、走出迷雾、释怀"),
        ("太阳", "喜悦、成功、活力", "延迟的成功、过度乐观、阴霾"),
        ("审判", "觉醒、召唤、复盘", "自我否定、拖延决定、后悔"),
        ("世界", "圆满、完成、整合", "未完成、差临门一脚、停滞")
    ]
    var deck: [TarotCard] = majors.enumerated().map {
        TarotCard(id: $0.offset, name: $0.element.0, upright: $0.element.1, reversed: $0.element.2)
    }
    let suits: [(String, String)] = [("权杖", "行动与热情"), ("圣杯", "情感与关系"), ("宝剑", "思维与沟通"), ("星币", "物质与工作")]
    let ranks = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "侍从", "骑士", "王后", "国王"]
    let rankUp = ["新机会萌芽", "抉择与平衡", "初步成果", "稳定与守成", "冲突与挑战", "过渡与互助", "坚持与评估",
                  "快速推进", "接近完成", "圆满与负担", "学习与消息", "行动与追求", "滋养与成熟", "掌控与权威"]
    let rankRev = ["机会延迟", "僵局难决", "合作不顺", "停滞保守", "纷争未解", "过渡受阻", "信心动摇",
                   "进展缓慢", "疲惫焦虑", "压力过重", "消息延迟", "冲动冒进", "情绪波动", "固执专断"]
    var nextID = 22
    for s in suits {
        for i in 0..<14 {
            deck.append(TarotCard(id: nextID, name: s.0 + ranks[i],
                                  upright: "\(s.1)：\(rankUp[i])",
                                  reversed: "\(s.1)：\(rankRev[i])"))
            nextID += 1
        }
    }
    return deck
}

struct DrawnCard: Identifiable {
    var id = UUID()
    var card: TarotCard
    var reversed: Bool
    var flipped: Bool = false
    var position: String
}

struct TarotView: View {
    @EnvironmentObject var store: Store
    @State var spread = 3
    @State var drawn: [DrawnCard] = []
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("心里默念问题，抽牌后点牌翻开").font(.headline).foregroundColor(.yellow)
                    Picker("牌阵", selection: $spread) {
                        Text("单张").tag(1)
                        Text("三张（过去·现在·未来）").tag(3)
                    }.pickerStyle(.segmented)
                    Button("抽牌") { draw() }
                        .font(.headline).frame(maxWidth: .infinity).padding(10)
                        .background(Color.yellow).foregroundColor(.black).cornerRadius(10)
                }
                if !drawn.isEmpty {
                    HStack(spacing: 10) {
                        ForEach(drawn.indices, id: \.self) { i in
                            VStack(spacing: 6) {
                                Text(drawn[i].position).font(.footnote).foregroundColor(.gray)
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(drawn[i].flipped ? Color(red: 0.20, green: 0.14, blue: 0.28) : Color(red: 0.35, green: 0.22, blue: 0.08))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.yellow, lineWidth: 1.5))
                                    if drawn[i].flipped {
                                        VStack(spacing: 4) {
                                            Text(drawn[i].card.name).font(.headline).foregroundColor(.yellow)
                                                .multilineTextAlignment(.center)
                                            Text(drawn[i].reversed ? "逆位" : "正位")
                                                .font(.footnote).foregroundColor(drawn[i].reversed ? .red : .green)
                                        }.padding(6)
                                    } else {
                                        Text("点我\n翻牌").multilineTextAlignment(.center).foregroundColor(.yellow)
                                    }
                                }
                                .frame(height: 150)
                                .rotation3DEffect(.degrees(drawn[i].flipped ? 0 : 0), axis: (x: 0, y: 1, z: 0))
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.45)) { drawn[i].flipped = true }
                                }
                            }.frame(maxWidth: .infinity)
                        }
                    }
                    ForEach(drawn.indices, id: \.self) { i in
                        if drawn[i].flipped {
                            Card {
                                Text("\(drawn[i].position) · \(drawn[i].card.name)（\(drawn[i].reversed ? "逆位" : "正位")）")
                                    .font(.headline).foregroundColor(.yellow)
                                Text(drawn[i].reversed ? drawn[i].card.reversed : drawn[i].card.upright)
                            }
                        }
                    }
                }
                if !store.tarotHistory.isEmpty {
                    Card {
                        Text("抽牌历史").font(.headline).foregroundColor(.yellow)
                        ForEach(store.tarotHistory.prefix(10)) { h in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(h.title).font(.subheadline.bold())
                                Text(displayHistoryDetail(h.detail)).font(.footnote).foregroundColor(.gray)
                            }
                        }
                    }
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("塔罗占卜")
    }
    func draw() {
        var deck = buildTarotDeck().shuffled()
        let positions = spread == 1 ? ["指引"] : ["过去", "现在", "未来"]
        drawn = positions.map { pos in
            DrawnCard(card: deck.removeFirst(), reversed: Bool.random(), position: pos)
        }
        let summary = drawn.map { "\($0.position)：\($0.card.name)（\($0.reversed ? "逆位" : "正位")）" }.joined(separator: "；")
        store.addTarotHistory(HistoryItem(title: spread == 1 ? "单张牌" : "三张牌阵",
                                          detail: "\(chineseDate(Date()))，\(summary)"))
    }
}

// MARK: - 星座运势

let astroSigns: [(String, String, String)] = [
    ("白羊座", "3月21日到4月19日", "火"), ("金牛座", "4月20日到5月20日", "土"), ("双子座", "5月21日到6月21日", "风"),
    ("巨蟹座", "6月22日到7月22日", "水"), ("狮子座", "7月23日到8月22日", "火"), ("处女座", "8月23日到9月22日", "土"),
    ("天秤座", "9月23日到10月23日", "风"), ("天蝎座", "10月24日到11月22日", "水"), ("射手座", "11月23日到12月21日", "火"),
    ("摩羯座", "12月22日到1月19日", "土"), ("水瓶座", "1月20日到2月18日", "风"), ("双鱼座", "2月19日到3月20日", "水")
]

struct AstroView: View {
    @State var selected = 0
    var body: some View {
        let sign = astroSigns[selected]
        let seedToday = "astro|" + sign.0 + "|" + dateKey(Date())
        let week = Calendar(identifier: .gregorian).component(.weekOfYear, from: Date())
        let seedWeek = "astro|" + sign.0 + "|W\(ymd(Date()).0)-\(week)"
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 10) {
                    ForEach(astroSigns.indices, id: \.self) { i in
                        Button(astroSigns[i].0) { selected = i }
                            .padding(.vertical, 8).frame(maxWidth: .infinity)
                            .background(selected == i ? Color.yellow : Color.white.opacity(0.12))
                            .foregroundColor(selected == i ? .black : .white)
                            .cornerRadius(10)
                    }
                }
                Card {
                    Text("\(sign.0)（\(sign.1)）· \(sign.2)象星座").font(.headline).foregroundColor(.yellow)
                    Text("今日运势").font(.subheadline).foregroundColor(.gray)
                    ScoreBar(label: "综合", value: seededInt(seedToday, 1, 50...98))
                    ScoreBar(label: "爱情", value: seededInt(seedToday, 2, 50...98))
                    ScoreBar(label: "事业", value: seededInt(seedToday, 3, 50...98))
                    ScoreBar(label: "财运", value: seededInt(seedToday, 4, 50...98))
                    Text(seededPick(seedToday, 5, [
                        "今天适合主动出击，犹豫反而错过机会。",
                        "贵人运不错，有困难别硬扛，开口求助。",
                        "财运宜守，冲动消费前先想三秒。",
                        "感情升温，适合安排一次约会或深聊。",
                        "工作效率高，把难啃的骨头放在上午。",
                        "注意休息，身体状态决定今天的上限。"
                    ])).font(.subheadline)
                }
                Card {
                    Text("本周运势").font(.headline).foregroundColor(.yellow)
                    ScoreBar(label: "综合", value: seededInt(seedWeek, 1, 55...96))
                    Text(seededPick(seedWeek, 2, [
                        "本周先难后易，周中迎来转机，坚持住。",
                        "本周人际是关键，合作比单打独斗更顺。",
                        "本周适合做规划和复盘，为下周蓄力。",
                        "本周财运有小惊喜，但别贪心加码。",
                        "本周感情需要耐心，误会说开就好。"
                    ])).font(.subheadline)
                }
                Text("同一星座同一天结果固定。").font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("星座运势")
    }
}

// MARK: - 姓名测算（常用字笔画表，未收录按默认估算并提示）

let strokeTable: [Character: Int] = [
    "王":4,"李":7,"张":11,"刘":15,"陈":16,"杨":13,"黄":12,"赵":14,"吴":7,"周":8,"徐":10,"孙":10,
    "胡":11,"朱":6,"高":10,"林":8,"何":7,"郭":15,"马":10,"罗":20,"梁":11,"宋":7,"郑":19,"谢":17,
    "韩":17,"唐":10,"冯":12,"于":3,"董":15,"萧":18,"程":12,"曹":11,"袁":10,"邓":19,"许":11,"傅":12,
    "沈":8,"曾":12,"彭":12,"吕":7,"苏":22,"卢":16,"蒋":17,"蔡":17,"贾":13,"丁":2,"魏":18,"薛":19,
    "叶":15,"阎":16,"余":7,"潘":16,"杜":7,"戴":18,"夏":10,"钟":17,"汪":8,"田":5,"任":6,"姜":9,
    "范":15,"方":4,"石":5,"姚":9,"谭":19,"廖":14,"邹":17,"熊":14,"金":8,"陆":16,"郝":14,"孔":4,
    "白":5,"崔":11,"康":11,"毛":4,"邱":12,"秦":10,"江":7,"史":5,"顾":21,"侯":9,"邵":12,"孟":8,
    "龙":16,"万":15,"段":9,"雷":13,"钱":16,"汤":13,"尹":4,"黎":15,"易":8,"常":11,"武":8,"莫":13,
    "贺":12,"赖":16,"龚":22,"文":4,"庞":12,"樊":15,"兰":23,"殷":10,"施":9,"陶":16,"洪":10,"翟":14,
    "安":6,"颜":18,"倪":10,"严":20,"牛":4,"温":14,"芦":10,"季":8,"俞":9,"章":11,"鲁":15,"葛":15,
    "伍":6,"韦":9,"申":5,"尤":4,"毕":11,"聂":18,"丛":5,"焦":12,"向":6,"柳":9,"邢":12,"路":13,
    "岳":8,"齐":14,"沿":9,"梅":11,"莫":13,"庄":13,"辛":7,"管":14,"祝":10,"左":5,"涂":11,"谷":7,
    "祁":10,"时":10,"舒":12,"耿":10,"牟":6,"卜":2,"路":13,"詹":13,"关":19,"苗":11,"凌":12,"费":12,
    "纪":9,"靳":13,"盛":12,"童":12,"欧":15,"甄":14,"项":12,"曲":6,"成":7,"游":13,"阳":17,"裴":14,
    "席":10,"卫":16,"查":9,"屈":8,"鲍":16,"位":7,"覃":12,"霍":16,"翁":10,"隋":17,"植":12,"甘":5,
    "景":12,"薄":19,"单":12,"包":5,"司":5,"柏":9,"宁":14,"柯":9,"阮":12,"桂":10,"闵":12,"欧":15,
    "伟":11,"芳":10,"娜":10,"秀":7,"英":11,"敏":11,"静":16,"丽":19,"强":12,"磊":15,"军":9,"洋":10,
    "艳":24,"勇":9,"杰":12,"娟":10,"涛":11,"明":8,"超":12,"雪":11,"霞":17,"平":5,"刚":10,"桂":10,
    "香":9,"玲":10,"华":14,"建":9,"文":4,"玉":5,"萍":14,"红":9,"梅":11,"玲":10,"芬":10,"燕":16,
    "玲":10,"丹":4,"萍":14,"梅":11,"雪":11,"云":12,"飞":9,"峰":10,"波":9,"宇":6,"浩":11,"凯":12,
    "健":11,"俊":9,"峰":10,"帅":5,"辉":15,"鹏":19,"翔":12,"晨":11,"子":3,"涵":12,"雨":8,"桐":10,
    "欣":8,"怡":9,"梓":11,"萱":15,"诗":13,"语":14,"思":9,"远":17,"博":12,"文":4,"哲":10,"睿":14,
    "天":4,"一":1,"小":3,"大":3,"中":4,"国":11,"民":5,"家":10,"和":8,"平":5,"安":6,"乐":15,
    "福":14,"禄":13,"寿":14,"喜":12,"财":10,"富":12,"贵":12,"荣":14,"华":14,"春":9,"秋":9,"冬":5,
    "夏":10,"山":3,"水":4,"海":11,"江":7,"河":9,"湖":13,"林":8,"森":12,"木":4,"花":10,"草":12,
    "月":4,"日":4,"星":9,"辰":7,"光":6,"明":8,"亮":9,"辉":15,"耀":20,"晨":11,"曦":20,"阳":17
]

struct NameView: View {
    @State var name = ""
    @State var result: String? = nil
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("输入姓名测五格").font(.headline).foregroundColor(.yellow)
                    TextField("例如：王小明", text: $name).textFieldStyle(.roundedBorder)
                    Button("测算") { calc() }
                        .font(.headline).frame(maxWidth: .infinity).padding(10)
                        .background(Color.yellow).foregroundColor(.black).cornerRadius(10)
                }
                if let r = result {
                    Card { Text(r).font(.subheadline) }
                }
                Text("笔画按常用字表计算，未收录的字按默认笔画估算并会提示，结果仅供参考。")
                    .font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("姓名测算")
    }
    func calc() {
        let chars = Array(name.trimmingCharacters(in: .whitespaces))
        guard chars.count >= 2 else { result = "请至少输入姓和名两个字。"; return }
        var strokes: [Int] = []
        var unknown: [String] = []
        for c in chars {
            if let s = strokeTable[c] { strokes.append(s) }
            else { strokes.append(8); unknown.append(String(c)) }
        }
        let surname = strokes[0]
        let given = Array(strokes.dropFirst())
        let tian = surname + 1
        let ren = surname + given[0]
        let di = given.count == 1 ? given[0] + 1 : given.reduce(0, +)
        let total = strokes.reduce(0, +)
        let wai = total - ren + 1
        func grade(_ n: Int) -> String {
            let good = [1,3,5,6,7,8,11,13,15,16,17,18,21,23,24,25,29,31,32,33,35,37,39,41,45,47,48,52]
            return good.contains(n) ? "吉" : "平"
        }
        let score = [tian, ren, di, wai, total].filter { grade($0) == "吉" }.count * 16 + 20
        result = """
        姓名：\(name)（笔画 \(strokes.map(String.init).joined(separator: "、"))）
        天格 \(tian)（\(grade(tian))）· 人格 \(ren)（\(grade(ren))）· 地格 \(di)（\(grade(di))）
        外格 \(wai)（\(grade(wai))）· 总格 \(total)（\(grade(total))）
        综合参考分：\(score) 分。\(score >= 84 ? "五格搭配较顺，名字寓意与数理都不错。" : (score >= 68 ? "五格中平偏吉，日常使用无大碍。" : "五格吉数偏少，但名字好坏更看寓意与本人喜欢，不必迷信改名。"))
        \(unknown.isEmpty ? "" : "提示：「\(unknown.joined())」不在常用字笔画表内，已按默认8画估算，结果可能不准。")
        """
    }
}

// MARK: - 姻缘合盘

struct MatchView: View {
    @State var dateA = Calendar(identifier: .gregorian).date(from: DateComponents(year: 1990, month: 1, day: 1)) ?? Date()
    @State var dateB = Calendar(identifier: .gregorian).date(from: DateComponents(year: 1992, month: 6, day: 15)) ?? Date()
    @State var result: String? = nil
    @State var score: Int? = nil
    @State var hourKnownA = true
    @State var hourKnownB = true
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("两人农历生日").font(.headline).foregroundColor(.yellow)
                    LunarBirthPicker(title: "甲方农历生日", date: $dateA, hourKnown: $hourKnownA, showHour: false)
                    LunarBirthPicker(title: "乙方农历生日", date: $dateB, hourKnown: $hourKnownB, showHour: false)
                    Button("合盘") { calc() }
                        .font(.headline).frame(maxWidth: .infinity).padding(10)
                        .background(Color.yellow).foregroundColor(.black).cornerRadius(10)
                }
                if let s = score {
                    Card {
                        ScoreBar(label: "契合度", value: s)
                        Text(result ?? "").font(.subheadline)
                    }
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("姻缘合盘")
    }
    func zodiacIndex(_ d: Date) -> Int {
        let (y, m, day) = ymd(d)
        var gy = y
        if m < 2 || (m == 2 && day < 4) { gy -= 1 }
        return mod(gy - 4, 12)
    }
    func astroIndex(_ d: Date) -> Int {
        let (_, m, day) = ymd(d)
        let v = m * 100 + day
        let starts = [321, 420, 521, 622, 723, 823, 923, 1024, 1123, 1222, 120, 219]
        // 从摩羯跨年处理：按日期落点查
        let ranges: [(Int, Int, Int)] = [
            (120, 218, 10), (219, 320, 11), (321, 419, 0), (420, 520, 1), (521, 621, 2),
            (622, 722, 3), (723, 822, 4), (823, 922, 5), (923, 1023, 6), (1024, 1122, 7),
            (1123, 1221, 8), (1222, 1231, 9), (101, 119, 9)
        ]
        _ = starts
        for r in ranges where v >= r.0 && v <= r.1 { return r.2 }
        return 9
    }
    func calc() {
        let za = zodiacIndex(dateA), zb = zodiacIndex(dateB)
        var s = 60
        var notes: [String] = []
        let (say, sam, sad) = ymd(dateA), (sby, sbm, sbd) = ymd(dateB)
        if let la = solarToLunar(year: say, month: sam, day: sad),
           let lb = solarToLunar(year: sby, month: sbm, day: sbd) {
            notes.append("甲方农历\(lunarDateText(la))，对应公历\(say)年\(sam)月\(sad)日；乙方农历\(lunarDateText(lb))，对应公历\(sby)年\(sbm)月\(sbd)日。按农历生日换算公历合盘。")
        }
        // 生肖三合/六合/相冲
        let sanhe: [[Int]] = [[8, 0, 4], [11, 3, 7], [2, 6, 10], [5, 9, 1]]
        if sanhe.contains(where: { $0.contains(za) && $0.contains(zb) && za != zb }) {
            s += 18; notes.append("生肖三合（\(zodiacs[za])与\(zodiacs[zb])），天生合拍。")
        } else if mod(za + zb, 12) == 1 || (za + zb == 13) {
            s += 14; notes.append("生肖六合（\(zodiacs[za])与\(zodiacs[zb])），互补互助。")
        } else if mod(za - zb, 12) == 6 {
            s -= 12; notes.append("生肖相冲（\(zodiacs[za])与\(zodiacs[zb])），性格易顶牛，需要多包容。")
        } else if za == zb {
            s += 6; notes.append("同生肖，懂彼此，但也容易同犯一个毛病。")
        } else {
            notes.append("生肖\(zodiacs[za])与\(zodiacs[zb])无冲无合，平常相处看磨合。")
        }
        // 星座元素
        let aa = astroIndex(dateA), ab = astroIndex(dateB)
        let ea = astroSigns[aa].2, eb = astroSigns[ab].2
        if ea == eb { s += 10; notes.append("同为\(ea)象星座（\(astroSigns[aa].0)与\(astroSigns[ab].0)），节奏一致。") }
        else if (ea == "火" && eb == "风") || (ea == "风" && eb == "火") || (ea == "土" && eb == "水") || (ea == "水" && eb == "土") {
            s += 8; notes.append("\(ea)象与\(eb)象相生（\(astroSigns[aa].0)与\(astroSigns[ab].0)），互相滋养。")
        } else {
            s -= 4; notes.append("\(ea)象与\(eb)象（\(astroSigns[aa].0)与\(astroSigns[ab].0)）节奏不同，需要磨合。")
        }
        // 五行日主互补
        let (ya, ma, da) = ymd(dateA), (yb, mb, db) = ymd(dateB)
        let ba = calcBazi(year: ya, month: ma, day: da, hour: nil, isMale: true)
        let bb = calcBazi(year: yb, month: mb, day: db, hour: nil, isMale: false)
        let rel = elementRelationText(dayElement: ba.dayMasterElement, otherElement: bb.dayMasterElement)
        if rel == "生扶日主" || rel == "同气相助" { s += 8 }
        notes.append("五行日主：甲方\(elements[ba.dayMasterElement])、乙方\(elements[bb.dayMasterElement])，乙方对甲方为\(rel)。")
        score = min(98, max(35, s))
        result = notes.joined(separator: "\n") + "\n相处建议：合盘分数只是参考，真正决定长久的是沟通与担当；有分歧先听完对方再回应，重要决定一起商量。"
    }
}

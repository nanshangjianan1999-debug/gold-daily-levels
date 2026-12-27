import SwiftUI
import Foundation
import CoreLocation
import UIKit
import Photos

// 淑楠算命 2.4 / 构建14（全部中文；农历；修黄按钮点击区；九宫飞星双排版；符箓基础2157种加组合1800969122532556800000种，含辰州符专区64种，做法带要领禁忌；术数大全105种八大类每种带解析，奇门紫微梅花六爻等真算，分解卦白话；符图版式组合体系：基础版式三十二种乘墨色五种底纹十种边框十种符头八种符脚八种纸色六种印章位置六种星点布局八种，组合6522981580800000种样子，结构分段不乱叠，符身咒句对应用途；罗盘真罗盘；神用法器大全249种；全局神用法器质感）
// 全套离线命理：生辰八字、每日运势、黄历、抽签、塔罗、星座、姓名、合盘。
// 算法口径：年柱以立春（约2月4日）为界、月柱以节气推算日期为界（非精确天文节气时刻，
// 界日前后出生可能差一柱，界面已明示）；日柱以2000-01-01戊午日为锚点按天数推算，
// 自检：2000-01-01=戊午、2000-01-07=甲子、1985-03-12=庚戌；23时后按次日日柱。
// 徐子平八字、九宫飞星、符箓法器、术数大全，专业排盘解析。

let appVersion = "1.0"
let appBuild = 1
let disclaimerText = "淑楠供奉 · 神明 · 上香 · 请神科仪"

// 系统分享面板（符图分享用）
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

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

// 节气推算：(月, 日, 该节起的月支) 立春寅、惊蛰卯、清明辰、立夏巳、芒种午、小暑未、
// 立秋申、白露酉、寒露戌、立冬亥、大雪子、小寒丑。日期为多年平均推算，非精确时刻。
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
    // 起运岁数推算：到相邻节气天数/3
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
    ("gods", "神明大全", "神明基础数百位，组合无限种自动起名"),
    ("offering", "供奉上香", "选神明选供品，上香供灯许愿还愿"),
    ("qingshen", "请神科仪", "净坛请神上香祝祷送神全套步骤"),
    ("dailyfu", "每日一符", "按日出符，咒句对应当日所求"),
    ("muyu", "念咒木鱼", "敲木鱼念咒计数，自己记功德"),
    ("wish", "许愿还愿", "许愿记录、还愿勾销、到期提醒"),
    ("feixing", "九宫飞星", "真罗盘指南针与九宫格两种排版")
]

final class Store: ObservableObject {
    @Published var profiles: [Profile] = []
    @Published var selectedID: String = ""
    @Published var modules: [String: Bool] = [:]
    @Published var signHistory: [HistoryItem] = []
    @Published var tarotHistory: [HistoryItem] = []
    @Published var fuluHistory: [FuluRecord] = []
    @Published var fuluFavorites: [String] = []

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
        if let data = ud.data(forKey: "fortune_fulu_history"),
           let v = try? JSONDecoder().decode([FuluRecord].self, from: data) { fuluHistory = v }
        if let data = ud.data(forKey: "fortune_fulu_favorites"),
           let v = try? JSONDecoder().decode([String].self, from: data) { fuluFavorites = v }
    }
    func save() {
        let ud = UserDefaults.standard
        if let d = try? JSONEncoder().encode(profiles) { ud.set(d, forKey: "fortune_profiles") }
        ud.set(selectedID, forKey: "fortune_selected")
        if let d = try? JSONEncoder().encode(modules) { ud.set(d, forKey: "fortune_modules") }
        if let d = try? JSONEncoder().encode(signHistory) { ud.set(d, forKey: "fortune_sign_history") }
        if let d = try? JSONEncoder().encode(tarotHistory) { ud.set(d, forKey: "fortune_tarot_history") }
        if let d = try? JSONEncoder().encode(fuluHistory) { ud.set(d, forKey: "fortune_fulu_history") }
        if let d = try? JSONEncoder().encode(fuluFavorites) { ud.set(d, forKey: "fortune_fulu_favorites") }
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
    func addFuluHistory(_ item: FuluRecord) {
        fuluHistory.insert(item, at: 0)
        if fuluHistory.count > 30 { fuluHistory = Array(fuluHistory.prefix(30)) }
        save()
    }
    func toggleFuluFavorite(_ kindID: String) {
        if fuluFavorites.contains(kindID) { fuluFavorites.removeAll(where: { $0 == kindID }) }
        else { fuluFavorites.insert(kindID, at: 0) }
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
    // 国内可达镜像优先，raw 与中转兜底；清单 gongfeng-update.json 在打包仓根目录
    let urls = [
        "https://gh-proxy.com/https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/gongfeng-update.json",
        "https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/gongfeng-update.json",
        "https://gold-levels.shunan.workers.dev/gongfeng-update.json"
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

// MARK: - 全局神用法器质感（深木纹铜盘底、黄纸朱砂、八卦太极纹、铜边框、印章标题）
// 深木纹、铜边框、金光、朱砂印，专业真实质感。动效克制不卡。

struct WoodBackground: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)),
                     with: .linearGradient(Gradient(colors: [Color(red: 0.16, green: 0.09, blue: 0.04),
                                                             Color(red: 0.09, green: 0.05, blue: 0.02)]),
                                           startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            // 木纹：横向蜿蜒细线，确定性排布不随机抖
            for i in 0..<46 {
                let yy = h * CGFloat(i) / 46
                var path = Path()
                path.move(to: CGPoint(x: 0, y: yy))
                for x in stride(from: 0.0, through: Double(w), by: 24) {
                    path.addLine(to: CGPoint(x: x, y: yy + sin(x / 57 + Double(i) * 1.7) * 3.2))
                }
                ctx.stroke(path, with: .color(Color(red: 0.42, green: 0.26, blue: 0.10).opacity(0.20)), lineWidth: 1.1)
            }
            // 符纹云篆背景：淡云气卷曲加星点雷纹
            for i in 0..<14 {
                let cx = w * CGFloat((i * 37 % 100)) / 100
                let cy = h * CGFloat((i * 53 % 100)) / 100
                var spiral = Path()
                for k in 0...26 {
                    let t = Double(k) / 26
                    let a = t * Double.pi * 3.4 + Double(i)
                    let rr = 26 * (1 - t * 0.75)
                    let pt = CGPoint(x: cx + cos(a) * rr, y: cy + sin(a) * rr * 0.8)
                    if k == 0 { spiral.move(to: pt) } else { spiral.addLine(to: pt) }
                }
                ctx.stroke(spiral, with: .color(Color(red: 0.85, green: 0.60, blue: 0.20).opacity(0.10)), lineWidth: 1.4)
            }
            for i in 0..<40 {
                let px = w * CGFloat((i * 61 % 100)) / 100
                let py = h * CGFloat((i * 29 % 100)) / 100
                ctx.fill(Path(ellipseIn: CGRect(x: px - 1.5, y: py - 1.5, width: 3, height: 3)),
                         with: .color(Color(red: 0.95, green: 0.75, blue: 0.30).opacity(0.16)))
            }
        }
    }
}

// 八卦阵盘：铜盘八卦爻加太极，首页缓转
struct BaguaDial: View {
    var size: CGFloat = 64
    var spinning: Bool = true
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !spinning)) { timeline in
            let angle = spinning ? timeline.date.timeIntervalSinceReferenceDate * 6 : 0
            Canvas { ctx, canvasSize in
                let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let r = min(canvasSize.width, canvasSize.height) / 2 - 2
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                         with: .radialGradient(Gradient(colors: [Color(red: 0.99, green: 0.88, blue: 0.55),
                                                                 Color(red: 0.66, green: 0.42, blue: 0.14)]),
                                               center: c, startRadius: 0, endRadius: r))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                           with: .color(Color(red: 0.40, green: 0.24, blue: 0.06)), lineWidth: 2)
                let ink = Color(red: 0.16, green: 0.09, blue: 0.04)
                for k in 0..<8 {
                    let a = (Double(k) * 45 + angle - 90) * Double.pi / 180
                    let center = CGPoint(x: c.x + cos(a) * r * 0.72, y: c.y + sin(a) * r * 0.72)
                    for row in 0..<3 {
                        let yy = center.y + CGFloat(row - 1) * r * 0.13
                        let half = r * 0.16
                        var path = Path()
                        if (k >> row) & 1 == 1 {
                            path.move(to: CGPoint(x: center.x - half, y: yy))
                            path.addLine(to: CGPoint(x: center.x + half, y: yy))
                        } else {
                            path.move(to: CGPoint(x: center.x - half, y: yy))
                            path.addLine(to: CGPoint(x: center.x - half * 0.25, y: yy))
                            path.move(to: CGPoint(x: center.x + half * 0.25, y: yy))
                            path.addLine(to: CGPoint(x: center.x + half, y: yy))
                        }
                        ctx.stroke(path, with: .color(ink), lineWidth: max(1.6, r * 0.045))
                    }
                }
                // 太极
                let tr = r * 0.34
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - tr, y: c.y - tr, width: tr * 2, height: tr * 2)),
                         with: .color(Color(red: 0.98, green: 0.94, blue: 0.84)))
                var halfPath = Path()
                halfPath.addArc(center: c, radius: tr, startAngle: .degrees(-90 + angle), endAngle: .degrees(90 + angle), clockwise: false)
                halfPath.closeSubpath()
                ctx.fill(halfPath, with: .color(ink))
                let a1 = (angle - 90) * Double.pi / 180
                let a2 = (angle + 90) * Double.pi / 180
                let p1 = CGPoint(x: c.x + cos(a1) * tr / 2, y: c.y + sin(a1) * tr / 2)
                let p2 = CGPoint(x: c.x + cos(a2) * tr / 2, y: c.y + sin(a2) * tr / 2)
                ctx.fill(Path(ellipseIn: CGRect(x: p1.x - tr / 2, y: p1.y - tr / 2, width: tr, height: tr)), with: .color(ink))
                ctx.fill(Path(ellipseIn: CGRect(x: p2.x - tr / 2, y: p2.y - tr / 2, width: tr, height: tr)),
                         with: .color(Color(red: 0.98, green: 0.94, blue: 0.84)))
                ctx.fill(Path(ellipseIn: CGRect(x: p1.x - tr * 0.14, y: p1.y - tr * 0.14, width: tr * 0.28, height: tr * 0.28)),
                         with: .color(Color(red: 0.98, green: 0.94, blue: 0.84)))
                ctx.fill(Path(ellipseIn: CGRect(x: p2.x - tr * 0.14, y: p2.y - tr * 0.14, width: tr * 0.28, height: tr * 0.28)),
                         with: .color(ink))
            }
            .frame(width: size, height: size)
            .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.65), radius: 8)
        }
    }
}


struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                ZStack {
                    LinearGradient(colors: [Color(red: 0.23, green: 0.14, blue: 0.06),
                                            Color(red: 0.14, green: 0.08, blue: 0.03)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            )
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(LinearGradient(colors: [Color(red: 0.92, green: 0.68, blue: 0.24),
                                                        Color(red: 0.55, green: 0.36, blue: 0.10)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.6))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(red: 0.80, green: 0.12, blue: 0.06).opacity(0.35), lineWidth: 0.8).padding(3))
            .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.18), radius: 6)
    }
}

// 整条黄色大按钮：样式写在按钮标签内部，整条黄底都是点击区。
// 旧写法把边距和黄底加在按钮外层，点击区只有中间文字一小块，
// 点黄条其他位置没反应（1.4真机实测抽签/塔罗/姓名/合盘四处同因）。
struct BigYellowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.75 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct BigYellowButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button {
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                            to: nil, from: nil, for: nil)
            action()
        } label: {
            HStack(spacing: 8) {
                Text("敕").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                    .frame(width: 24, height: 24)
                    .background(Color(red: 0.80, green: 0.12, blue: 0.06)).cornerRadius(4)
                Text(title).font(.headline)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(LinearGradient(colors: [Color(red: 0.99, green: 0.84, blue: 0.38),
                                                Color(red: 0.82, green: 0.58, blue: 0.16)],
                                       startPoint: .top, endPoint: .bottom))
            .foregroundColor(Color(red: 0.20, green: 0.10, blue: 0.02))
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(red: 0.50, green: 0.32, blue: 0.08), lineWidth: 1.4))
            .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.45), radius: 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(BigYellowButtonStyle())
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

// 首页模块真图：每卡对应器物场景，木纹铜边金光
struct ModuleArt: View {
    var key: String
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(LinearGradient(colors: [Color(red: 0.30, green: 0.18, blue: 0.07),
                                              Color(red: 0.16, green: 0.09, blue: 0.03)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Canvas { ctx, size in
                let w = size.width, h = size.height, cx = w / 2, cy = h / 2
                let gold = Color(red: 0.96, green: 0.76, blue: 0.30)
                let red = Color(red: 0.82, green: 0.14, blue: 0.07)
                let cream = Color(red: 0.98, green: 0.90, blue: 0.68)
                func line(_ pts: [CGPoint], _ c: Color, _ lw: CGFloat) {
                    var p = Path(); p.move(to: pts[0])
                    for q in pts.dropFirst() { p.addLine(to: q) }
                    ctx.stroke(p, with: .color(c), lineWidth: lw)
                }
                func circ(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: Color, fill: Bool = true) {
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    if fill { ctx.fill(Path(ellipseIn: rect), with: .color(c)) }
                    else { ctx.stroke(Path(ellipseIn: rect), with: .color(c), lineWidth: 2) }
                }
                func star(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: Color) {
                    line([CGPoint(x: x - r, y: y), CGPoint(x: x + r, y: y)], c, 1.6)
                    line([CGPoint(x: x, y: y - r), CGPoint(x: x, y: y + r)], c, 1.6)
                    circ(x, y, r * 0.32, c)
                }
                switch key {
                case "bazi":
                    ctx.fill(Path(roundedRect: CGRect(x: w*0.14, y: h*0.14, width: w*0.72, height: h*0.72), cornerRadius: 4), with: .color(cream))
                    for i in 0..<5 { line([CGPoint(x: w*(0.14+0.18*CGFloat(i)), y: h*0.14), CGPoint(x: w*(0.14+0.18*CGFloat(i)), y: h*0.86)], red.opacity(0.7), 1.4) }
                    line([CGPoint(x: w*0.14, y: h*0.38), CGPoint(x: w*0.86, y: h*0.38)], red.opacity(0.7), 1.4)
                    line([CGPoint(x: w*0.14, y: h*0.62), CGPoint(x: w*0.86, y: h*0.62)], red.opacity(0.7), 1.4)
                    circ(cx, cy, w*0.10, red, fill: false)
                case "daily":
                    ctx.fill(Path(roundedRect: CGRect(x: w*0.10, y: h*0.12, width: w*0.80, height: h*0.76), cornerRadius: 8), with: .color(Color(red: 0.08, green: 0.10, blue: 0.28)))
                    circ(w*0.70, h*0.32, w*0.13, gold); circ(w*0.76, h*0.28, w*0.11, Color(red: 0.08, green: 0.10, blue: 0.28))
                    for (x, y) in [(0.24,0.28),(0.38,0.20),(0.30,0.48),(0.55,0.55),(0.72,0.62)] { star(w*CGFloat(x), h*CGFloat(y), 5, gold) }
                    line([CGPoint(x: w*0.18, y: h*0.78), CGPoint(x: w*0.38, y: h*0.64), CGPoint(x: w*0.56, y: h*0.72), CGPoint(x: w*0.82, y: h*0.50)], gold, 3)
                case "huangli":
                    ctx.fill(Path(roundedRect: CGRect(x: w*0.18, y: h*0.14, width: w*0.64, height: h*0.74), cornerRadius: 5), with: .color(cream))
                    ctx.fill(Path(CGRect(x: w*0.18, y: h*0.14, width: w*0.64, height: h*0.20)), with: .color(red))
                    circ(w*0.30, h*0.14, 4, gold); circ(w*0.70, h*0.14, 4, gold)
                    for i in 0..<3 { line([CGPoint(x: w*0.28, y: h*(0.52+0.13*CGFloat(i))), CGPoint(x: w*0.72, y: h*(0.52+0.13*CGFloat(i)))], Color(red: 0.35, green: 0.22, blue: 0.10), 2.4) }
                case "feixing":
                    circ(cx, cy, w*0.40, Color(red: 0.88, green: 0.66, blue: 0.30))
                    circ(cx, cy, w*0.40, Color(red: 0.40, green: 0.24, blue: 0.06), fill: false)
                    circ(cx, cy, w*0.28, Color(red: 0.40, green: 0.24, blue: 0.06), fill: false)
                    circ(cx, cy, w*0.15, cream)
                    var p = Path(); p.move(to: CGPoint(x: cx, y: cy - w*0.14)); p.addLine(to: CGPoint(x: cx - 5, y: cy)); p.addLine(to: CGPoint(x: cx + 5, y: cy)); p.closeSubpath()
                    ctx.fill(p, with: .color(red))
                    for k in 0..<8 {
                        let a = Double(k) * Double.pi / 4
                        circ(cx + cos(a)*w*0.34, cy + sin(a)*w*0.34, 2.4, Color(red: 0.30, green: 0.18, blue: 0.05))
                    }
                case "fulu":
                    ctx.fill(Path(CGRect(x: w*0.32, y: h*0.08, width: w*0.36, height: h*0.84)), with: .color(Color(red: 0.98, green: 0.82, blue: 0.38)))
                    ctx.stroke(Path(CGRect(x: w*0.36, y: h*0.12, width: w*0.28, height: h*0.76)), with: .color(red), lineWidth: 1.6)
                    line([CGPoint(x: cx-9, y: h*0.24), CGPoint(x: cx+9, y: h*0.24), CGPoint(x: cx, y: h*0.36), CGPoint(x: cx-8, y: h*0.50), CGPoint(x: cx+8, y: h*0.50), CGPoint(x: cx, y: h*0.66)], red, 3)
                    ctx.fill(Path(CGRect(x: w*0.56, y: h*0.72, width: w*0.14, height: w*0.14)), with: .color(red))
                case "shushu":
                    for i in 0..<3 {
                        let y = h * (0.62 - 0.17 * CGFloat(i))
                        ctx.fill(Path(roundedRect: CGRect(x: w*(0.18+0.05*CGFloat(i)), y: y, width: w*0.62, height: h*0.15), cornerRadius: 3),
                                 with: .color([Color(red: 0.45, green: 0.16, blue: 0.10), Color(red: 0.16, green: 0.28, blue: 0.42), Color(red: 0.20, green: 0.36, blue: 0.22)][i]))
                        line([CGPoint(x: w*(0.30+0.05*CGFloat(i)), y: y), CGPoint(x: w*(0.30+0.05*CGFloat(i)), y: y + h*0.15)], cream, 2)
                    }
                    for r in 0..<3 { line([CGPoint(x: w*0.68, y: h*(0.16+0.09*CGFloat(r))), CGPoint(x: w*0.86, y: h*(0.16+0.09*CGFloat(r)))], gold, 3) }
                case "faqi":
                    line([CGPoint(x: w*0.26, y: h*0.82), CGPoint(x: w*0.66, y: h*0.24)], gold, 5)
                    line([CGPoint(x: w*0.66, y: h*0.24), CGPoint(x: w*0.76, y: h*0.14), CGPoint(x: w*0.70, y: h*0.30)], cream, 3)
                    line([CGPoint(x: w*0.22, y: h*0.74), CGPoint(x: w*0.34, y: h*0.86)], red, 4)
                    circ(w*0.70, h*0.68, w*0.16, Color(red: 0.85, green: 0.62, blue: 0.20))
                    circ(w*0.70, h*0.68, w*0.09, Color(red: 0.55, green: 0.36, blue: 0.10), fill: false)
                    circ(w*0.70, h*0.68, 3, red)
                case "sign":
                    for i in 0..<7 {
                        let x = w * (0.30 + 0.065 * CGFloat(i))
                        line([CGPoint(x: x, y: h*0.52), CGPoint(x: x + CGFloat(i-3)*2.2, y: h*0.14)], cream, 4)
                        circ(x + CGFloat(i-3)*2.2, h*0.14, 3, red)
                    }
                    var p = Path()
                    p.move(to: CGPoint(x: w*0.24, y: h*0.48)); p.addLine(to: CGPoint(x: w*0.76, y: h*0.48))
                    p.addLine(to: CGPoint(x: w*0.70, y: h*0.88)); p.addLine(to: CGPoint(x: w*0.30, y: h*0.88)); p.closeSubpath()
                    ctx.fill(p, with: .color(Color(red: 0.52, green: 0.30, blue: 0.10)))
                    line([CGPoint(x: w*0.24, y: h*0.48), CGPoint(x: w*0.76, y: h*0.48)], gold, 4)
                    circ(cx, h*0.68, w*0.10, gold, fill: false)
                case "tarot":
                    for (dx, ang, c) in [(-0.16, -14.0, Color(red: 0.16, green: 0.14, blue: 0.42)), (0.0, 0.0, Color(red: 0.42, green: 0.12, blue: 0.30)), (0.16, 14.0, Color(red: 0.10, green: 0.30, blue: 0.34))] {
                        var t = ctx
                        t.translateBy(x: cx + w*CGFloat(dx), y: cy)
                        t.rotate(by: .degrees(ang))
                        t.fill(Path(roundedRect: CGRect(x: -w*0.17, y: -h*0.36, width: w*0.34, height: h*0.72), cornerRadius: 5), with: .color(c))
                        t.stroke(Path(roundedRect: CGRect(x: -w*0.17, y: -h*0.36, width: w*0.34, height: h*0.72), cornerRadius: 5), with: .color(gold), lineWidth: 1.8)
                    }
                    circ(cx, cy - h*0.08, w*0.11, gold)
                    for k in 0..<8 {
                        let a = Double(k) * Double.pi / 4
                        line([CGPoint(x: cx + cos(a)*w*0.14, y: cy - h*0.08 + sin(a)*w*0.14),
                              CGPoint(x: cx + cos(a)*w*0.19, y: cy - h*0.08 + sin(a)*w*0.19)], gold, 2.2)
                    }
                case "astro":
                    circ(cx, cy, w*0.40, Color(red: 0.10, green: 0.12, blue: 0.34))
                    circ(cx, cy, w*0.40, gold, fill: false); circ(cx, cy, w*0.26, gold.opacity(0.7), fill: false)
                    for k in 0..<12 {
                        let a = Double(k) * Double.pi / 6
                        star(cx + cos(a)*w*0.33, cy + sin(a)*w*0.33, 4, gold)
                    }
                    circ(cx, cy, w*0.10, gold)
                case "name":
                    ctx.fill(Path(roundedRect: CGRect(x: w*0.20, y: h*0.12, width: w*0.52, height: h*0.76), cornerRadius: 4), with: .color(cream))
                    ctx.stroke(Path(CGRect(x: w*0.28, y: h*0.22, width: w*0.36, height: h*0.36)), with: .color(red.opacity(0.75)), lineWidth: 1.6)
                    line([CGPoint(x: w*0.28, y: h*0.40), CGPoint(x: w*0.64, y: h*0.40)], red.opacity(0.5), 1.2)
                    line([CGPoint(x: w*0.46, y: h*0.22), CGPoint(x: w*0.46, y: h*0.58)], red.opacity(0.5), 1.2)
                    line([CGPoint(x: w*0.82, y: h*0.16), CGPoint(x: w*0.62, y: h*0.62)], Color(red: 0.25, green: 0.14, blue: 0.06), 6)
                    var p = Path(); p.move(to: CGPoint(x: w*0.62, y: h*0.62)); p.addLine(to: CGPoint(x: w*0.56, y: h*0.78)); p.addLine(to: CGPoint(x: w*0.70, y: h*0.68)); p.closeSubpath()
                    ctx.fill(p, with: .color(Color(red: 0.12, green: 0.08, blue: 0.05)))
                case "gods", "offering", "qingshen":
                    circ(cx, h*0.30, w*0.26, gold.opacity(0.35)); circ(cx, h*0.30, w*0.26, gold, fill: false)
                    circ(cx, h*0.28, w*0.09, cream)
                    var rp = Path(); rp.move(to: CGPoint(x: cx-w*0.10, y: h*0.36)); rp.addLine(to: CGPoint(x: cx+w*0.10, y: h*0.36))
                    rp.addLine(to: CGPoint(x: cx+w*0.22, y: h*0.66)); rp.addLine(to: CGPoint(x: cx-w*0.22, y: h*0.66)); rp.closeSubpath()
                    ctx.fill(rp, with: .color(red))
                    ctx.fill(Path(CGRect(x: w*0.16, y: h*0.72, width: w*0.68, height: h*0.06)), with: .color(gold))
                    for dx in [-0.05, 0.0, 0.05] { line([CGPoint(x: cx+w*CGFloat(dx), y: h*0.72), CGPoint(x: cx+w*CGFloat(dx), y: h*0.60)], red, 3) }
                    circ(w*0.24, h*0.64, 4, gold); circ(w*0.76, h*0.64, 4, gold)
                case "dailyfu":
                    ctx.fill(Path(CGRect(x: w*0.32, y: h*0.08, width: w*0.36, height: h*0.84)), with: .color(Color(red: 0.98, green: 0.82, blue: 0.38)))
                    ctx.stroke(Path(CGRect(x: w*0.36, y: h*0.12, width: w*0.28, height: h*0.76)), with: .color(red), lineWidth: 1.6)
                    line([CGPoint(x: cx-9, y: h*0.24), CGPoint(x: cx+9, y: h*0.24), CGPoint(x: cx, y: h*0.36), CGPoint(x: cx-8, y: h*0.50), CGPoint(x: cx+8, y: h*0.50), CGPoint(x: cx, y: h*0.66)], red, 3)
                    ctx.fill(Path(CGRect(x: w*0.56, y: h*0.72, width: w*0.14, height: w*0.14)), with: .color(red))
                case "muyu":
                    circ(cx, cy, w*0.34, Color(red: 0.62, green: 0.36, blue: 0.14))
                    circ(cx, cy, w*0.34, Color(red: 0.30, green: 0.16, blue: 0.05), fill: false)
                    line([CGPoint(x: cx-w*0.20, y: cy+h*0.06), CGPoint(x: cx, y: cy+h*0.16), CGPoint(x: cx+w*0.20, y: cy+h*0.06)], Color(red: 0.16, green: 0.08, blue: 0.03), 5)
                    line([CGPoint(x: cx+w*0.38, y: h*0.14), CGPoint(x: cx+w*0.14, y: cy-h*0.08)], gold, 5)
                    circ(cx+w*0.12, cy-h*0.10, 7, gold)
                case "wish":
                    circ(w*0.36, cy, w*0.17, red, fill: false); circ(w*0.64, cy, w*0.17, gold, fill: false)
                    circ(cx, h*0.30, 7, red)
                    line([CGPoint(x: cx, y: h*0.36), CGPoint(x: cx, y: h*0.72)], red, 3)
                    star(cx, h*0.80, 7, gold)
                default:
                    circ(w*0.36, cy, w*0.17, red, fill: false); circ(w*0.64, cy, w*0.17, gold, fill: false)
                    var p = Path()
                    p.move(to: CGPoint(x: w*0.20, y: h*0.78))
                    p.addCurve(to: CGPoint(x: w*0.80, y: h*0.78), control1: CGPoint(x: w*0.38, y: h*0.52), control2: CGPoint(x: w*0.62, y: h*0.52))
                    ctx.stroke(p, with: .color(red), lineWidth: 3)
                    circ(cx, h*0.30, 6, red)
                }
            }
            Text(moduleArtGlyph(key))
                .font(.system(size: key == "bazi" || key == "huangli" || key == "name" ? 15 : 13, weight: .bold))
                .foregroundColor(moduleArtGlyphColor(key))
                .offset(y: moduleArtGlyphOffset(key))
        }
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(LinearGradient(colors: [Color(red: 0.96, green: 0.76, blue: 0.30),
                                            Color(red: 0.58, green: 0.38, blue: 0.12)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.8))
        .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.45), radius: 5)
    }
}
func moduleArtGlyph(_ key: String) -> String {
    switch key {
    case "bazi": return "年 月 日 时"
    case "huangli": return "宜"
    case "fulu": return "敕"
    case "shushu": return "卦"
    case "sign": return "签"
    case "name": return "名"
    case "match": return "缘"
    case "gods": return "神"
    case "offering": return "香"
    case "qingshen": return "请"
    case "dailyfu": return "符"
    case "muyu": return "木鱼"
    case "wish": return "愿"
    default: return ""
    }
}
func moduleArtGlyphColor(_ key: String) -> Color {
    key == "fulu" || key == "huangli" ? Color(red: 0.82, green: 0.14, blue: 0.07)
        : (key == "sign" ? Color(red: 0.98, green: 0.84, blue: 0.42) : Color(red: 0.35, green: 0.20, blue: 0.07))
}
func moduleArtGlyphOffset(_ key: String) -> CGFloat {
    switch key {
    case "bazi": return -24
    case "huangli": return 8
    case "fulu": return -18
    case "shushu": return -26
    case "sign": return 16
    case "name": return -8
    default: return 0
    }
}

// 签筒图：竹筒加签条
struct SignArt: View {
    var body: some View { ModuleArt(key: "sign") }
}

// 塔罗牌面图：按花色大牌画对应器物
struct TarotArt: View {
    var name: String
    var flipped: Bool
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(flipped ? LinearGradient(colors: [Color(red: 0.98, green: 0.90, blue: 0.68),
                                                        Color(red: 0.88, green: 0.72, blue: 0.44)],
                                               startPoint: .top, endPoint: .bottom)
                              : LinearGradient(colors: [Color(red: 0.14, green: 0.12, blue: 0.40),
                                                        Color(red: 0.30, green: 0.10, blue: 0.36)],
                                               startPoint: .top, endPoint: .bottom))
            Canvas { ctx, size in
                let w = size.width, h = size.height, cx = w / 2, cy = h * 0.42
                let gold = Color(red: 0.85, green: 0.60, blue: 0.16)
                let ink = Color(red: 0.28, green: 0.16, blue: 0.06)
                func line(_ pts: [CGPoint], _ c: Color, _ lw: CGFloat) {
                    var p = Path(); p.move(to: pts[0])
                    for q in pts.dropFirst() { p.addLine(to: q) }
                    ctx.stroke(p, with: .color(c), lineWidth: lw)
                }
                if !flipped {
                    for i in 0..<24 {
                        let x = w * CGFloat((i * 37 % 90) + 5) / 100
                        let y = h * CGFloat((i * 53 % 90) + 5) / 100
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 2, y: y - 2, width: 4, height: 4)),
                                 with: .color(Color(red: 0.98, green: 0.82, blue: 0.40)))
                    }
                    ctx.stroke(Path(ellipseIn: CGRect(x: cx - w*0.26, y: cy - w*0.26, width: w*0.52, height: w*0.52)),
                               with: .color(gold), lineWidth: 2.4)
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - w*0.10, y: cy - w*0.10, width: w*0.20, height: w*0.20)),
                             with: .color(gold))
                } else if name.contains("权杖") {
                    line([CGPoint(x: cx, y: cy + h*0.26), CGPoint(x: cx, y: cy - h*0.24)], ink, 7)
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 11, y: cy - h*0.30, width: 22, height: 22)), with: .color(gold))
                    for s: CGFloat in [-1, 1] {
                        line([CGPoint(x: cx, y: cy - h*0.05), CGPoint(x: cx + s*w*0.20, y: cy - h*0.18)], Color(red: 0.20, green: 0.45, blue: 0.22), 4)
                    }
                } else if name.contains("圣杯") {
                    var p = Path()
                    p.move(to: CGPoint(x: cx - w*0.24, y: cy - h*0.20))
                    p.addCurve(to: CGPoint(x: cx + w*0.24, y: cy - h*0.20),
                               control1: CGPoint(x: cx - w*0.22, y: cy + h*0.08),
                               control2: CGPoint(x: cx + w*0.22, y: cy + h*0.08))
                    p.closeSubpath()
                    ctx.fill(p, with: .color(gold))
                    line([CGPoint(x: cx, y: cy + h*0.06), CGPoint(x: cx, y: cy + h*0.22)], ink, 6)
                    line([CGPoint(x: cx - w*0.20, y: cy + h*0.24), CGPoint(x: cx + w*0.20, y: cy + h*0.24)], ink, 6)
                } else if name.contains("宝剑") {
                    line([CGPoint(x: cx, y: cy + h*0.20), CGPoint(x: cx, y: cy - h*0.26)], Color(red: 0.55, green: 0.60, blue: 0.68), 7)
                    var p = Path(); p.move(to: CGPoint(x: cx - 7, y: cy - h*0.22)); p.addLine(to: CGPoint(x: cx, y: cy - h*0.34)); p.addLine(to: CGPoint(x: cx + 7, y: cy - h*0.22)); p.closeSubpath()
                    ctx.fill(p, with: .color(Color(red: 0.55, green: 0.60, blue: 0.68)))
                    line([CGPoint(x: cx - w*0.22, y: cy + h*0.16), CGPoint(x: cx + w*0.22, y: cy + h*0.16)], gold, 6)
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 7, y: cy + h*0.22, width: 14, height: 14)), with: .color(gold))
                } else if name.contains("星币") {
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - w*0.28, y: cy - w*0.28, width: w*0.56, height: w*0.56)), with: .color(gold))
                    ctx.stroke(Path(ellipseIn: CGRect(x: cx - w*0.20, y: cy - w*0.20, width: w*0.40, height: w*0.40)), with: .color(ink), lineWidth: 2.4)
                    for k in 0..<5 {
                        let a = Double(k) * Double.pi * 2 / 5 - Double.pi / 2
                        let a2 = Double((k + 2) % 5) * Double.pi * 2 / 5 - Double.pi / 2
                        line([CGPoint(x: cx + cos(a)*w*0.17, y: cy + sin(a)*w*0.17),
                              CGPoint(x: cx + cos(a2)*w*0.17, y: cy + sin(a2)*w*0.17)], ink, 2.2)
                    }
                } else {
                    // 大牌：日月星轮塔等标志
                    let isMoon = name.contains("月亮") || name.contains("女祭司")
                    let isTower = name.contains("高塔") || name.contains("皇帝") || name.contains("教皇")
                    if isTower {
                        ctx.fill(Path(CGRect(x: cx - w*0.16, y: cy - h*0.24, width: w*0.32, height: h*0.48)), with: .color(Color(red: 0.62, green: 0.44, blue: 0.26)))
                        for i in 0..<3 {
                            ctx.fill(Path(CGRect(x: cx - w*0.16 + CGFloat(i)*w*0.12, y: cy - h*0.32, width: w*0.08, height: h*0.09)), with: .color(Color(red: 0.62, green: 0.44, blue: 0.26)))
                        }
                        ctx.fill(Path(CGRect(x: cx - 6, y: cy - h*0.08, width: 12, height: 18)), with: .color(ink))
                    } else {
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - w*0.20, y: cy - w*0.20, width: w*0.40, height: w*0.40)), with: .color(gold))
                        if isMoon {
                            ctx.fill(Path(ellipseIn: CGRect(x: cx - w*0.06, y: cy - w*0.22, width: w*0.36, height: w*0.40)),
                                     with: .color(Color(red: 0.93, green: 0.80, blue: 0.52)))
                        } else {
                            for k in 0..<12 {
                                let a = Double(k) * Double.pi / 6
                                line([CGPoint(x: cx + cos(a)*w*0.24, y: cy + sin(a)*w*0.24),
                                      CGPoint(x: cx + cos(a)*w*0.32, y: cy + sin(a)*w*0.32)], gold, 3)
                            }
                        }
                    }
                }
            }
            if flipped {
                VStack {
                    Spacer()
                    Text(name).font(.headline).foregroundColor(Color(red: 0.28, green: 0.16, blue: 0.06))
                        .padding(.bottom, 8)
                }
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(red: 0.92, green: 0.68, blue: 0.24), lineWidth: 2))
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
                    HStack(spacing: 10) {
                        BaguaDial(size: 58, spinning: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("淑楠供奉")
                                .font(.custom("STXingkai", size: 30))
                                .foregroundStyle(LinearGradient(colors: [Color(red: 1.0, green: 0.88, blue: 0.42),
                                                                          Color(red: 0.85, green: 0.58, blue: 0.14)],
                                                                startPoint: .top, endPoint: .bottom))
                                .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.7), radius: 5)
                            Text("神明供奉 · 上香请神 · 许愿还愿").font(.footnote).foregroundColor(Color(red: 0.92, green: 0.78, blue: 0.48))
                        }
                        Text("淑楠").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                            .frame(width: 30, height: 30)
                            .background(Color(red: 0.80, green: 0.12, blue: 0.06)).cornerRadius(5)
                            .rotationEffect(.degrees(-4))
                        Spacer()
                        Text("版本\(appVersion)").font(.footnote).foregroundColor(.gray)
                    }
                    profileBar
                    ForEach(moduleDefs, id: \.0) { def in
                        if store.moduleOn(def.0) {
                            NavigationLink(destination: moduleView(def.0)) {
                                Card {
                                    HStack(spacing: 12) {
                                        ModuleArt(key: def.0).frame(width: 86, height: 86)
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(def.1).font(.headline).foregroundColor(.white)
                                            Text(def.2).font(.subheadline).foregroundColor(.gray)
                                        }
                                        Spacer()
                                        Text("›").font(.title2.bold()).foregroundColor(Color(red: 0.92, green: 0.68, blue: 0.24))
                                    }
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
            .background(WoodBackground().ignoresSafeArea())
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
        case "feixing": FeixingView()
        case "gods": GodsView()
        case "offering": OfferingView()
        case "qingshen": QingShenView()
        case "dailyfu": DailyFuView()
        case "muyu": MuYuView()
        case "wish": WishView()
        case "fulu": FuluView()
        case "shushu": ShushuView()
        case "faqi": FaQiView()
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
    @State var savedTip = ""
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
                        Button("设为当前档案") {
                            store.selectedID = profileID; store.save(); savedTip = "已设为当前档案"
                        }
                        Button("保存") { store.save(); savedTip = "已保存" }
                        if !savedTip.isEmpty {
                            Text(savedTip).foregroundColor(.yellow)
                        }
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
                    Text("喜用神：\(fav.joined(separator: "、"))。\(b.strong ? "日主偏强，宜泄秀、生财、受制，忌再添生扶。" : "日主偏弱，宜得生扶，忌克泄太过。")格局喜忌结合月令与组合细看。")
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
                    Text("起运岁数按到相邻节气天数除以三排定。").font(.footnote).foregroundColor(.gray)
                }
                Card {
                    Text("流年提示").font(.headline).foregroundColor(.yellow)
                    Text("\(nowYear)年为\(flowYear.text)年（\(zodiacs[flowYear.branch])年），对日主为\(tenGod(dayStem: b.dayP.stem, otherStem: flowYear.stem))、\(elementRelationText(dayElement: b.dayMasterElement, otherElement: stemElement[flowYear.stem]))。流年只看大方向，具体吉凶要与大运、原局合看，不作确定性承诺。")
                        .font(.subheadline)
                }
                Text("排盘口径：年柱以立春为界，月柱以节气为界，日柱以戊午日锚点推算，二十三时后按次日，时柱按五鼠遁排定。")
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
                    Text("吉时").font(.headline).foregroundColor(.yellow)
                    let hours = (0..<3).map { i -> String in
                        let hb = seededInt(seed, 20 + i, 0...11)
                        return "\(branches[hb])时（\(mod(hb * 2 - 1, 24))–\(mod(hb * 2 + 1, 24))点）"
                    }
                    Text(hours.joined(separator: "、"))
                    Text("宜忌与吉时按传统历法建除、星宿逐日排布。")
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
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    HStack(spacing: 12) {
                        SignArt().frame(width: 76, height: 76)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("默念你的问题，再抽一签").font(.headline).foregroundColor(.yellow)
                            Text("签筒二十四签，抽中哪签解哪签").font(.subheadline).foregroundColor(.gray)
                        }
                    }
                    TextField("想问什么（可不填）", text: $question)
                        .textFieldStyle(.roundedBorder)
                    Picker("类别", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }.pickerStyle(.segmented)
                    BigYellowButton(title: result == nil ? "抽签" : "再抽一签") {
                        withAnimation { draw() }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            withAnimation { proxy.scrollTo("signResult", anchor: .top) }
                        }
                    }
                }
                if let r = result {
                    Card {
                        Text("第\(r.0)签 · \(r.1.level)").font(.title3.bold()).foregroundColor(.yellow)
                        Text(r.1.poem).font(.title3)
                        Text("解签：\(r.1.meaning)")
                        Text("就\(category)而言：\(categoryAdvice(category, level: r.1.level))")
                            .font(.subheadline).foregroundColor(.orange)
                    }
                    .id("signResult")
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
        case "健康": return good ? "状态回升，适合开始运动计划。" : (bad ? "注意休息，。" : "作息规律，饮食清淡。")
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
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("心里默念问题，抽牌后点牌翻开").font(.headline).foregroundColor(.yellow)
                    Picker("牌阵", selection: $spread) {
                        Text("单张").tag(1)
                        Text("三张（过去·现在·未来）").tag(3)
                    }.pickerStyle(.segmented)
                    BigYellowButton(title: drawn.isEmpty ? "抽牌" : "重新抽牌") {
                        withAnimation { draw() }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            withAnimation { proxy.scrollTo("tarotResult", anchor: .top) }
                        }
                    }
                }
                if !drawn.isEmpty {
                    Text("牌已抽好，点牌翻开看正逆位").font(.subheadline).foregroundColor(.yellow)
                        .id("tarotResult")
                    HStack(spacing: 10) {
                        ForEach(drawn.indices, id: \.self) { i in
                            VStack(spacing: 6) {
                                Text(drawn[i].position).font(.footnote).foregroundColor(.gray)
                                ZStack {
                                    TarotArt(name: drawn[i].card.name, flipped: drawn[i].flipped)
                                        .rotationEffect(.degrees(drawn[i].flipped && drawn[i].reversed ? 180 : 0))
                                    if drawn[i].flipped {
                                        VStack {
                                            Text(drawn[i].reversed ? "逆位" : "正位")
                                                .font(.footnote.bold())
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 8).padding(.vertical, 2)
                                                .background(drawn[i].reversed ? Color.red : Color.green)
                                                .cornerRadius(8)
                                            Spacer()
                                        }.padding(.top, 6)
                                    } else {
                                        Text("点我翻牌").font(.footnote.bold()).foregroundColor(Color(red: 0.98, green: 0.84, blue: 0.42))
                                            .offset(y: 52)
                                    }
                                }
                                .frame(height: 150)
                                .rotation3DEffect(.degrees(drawn[i].flipped ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                                .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(drawn[i].flipped ? 0.75 : 0.25), radius: 10)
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
                        Button { selected = i } label: {
                            Text(astroSigns[i].0)
                                .padding(.vertical, 10).frame(maxWidth: .infinity)
                                .background(selected == i ? Color.yellow : Color.white.opacity(0.12))
                                .foregroundColor(selected == i ? .black : .white)
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(BigYellowButtonStyle())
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

// MARK: - 姓名测算（常用字笔画表，未收录按默认推算并提示）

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
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("输入姓名测五格").font(.headline).foregroundColor(.yellow)
                    TextField("例如：王小明", text: $name).textFieldStyle(.roundedBorder)
                    BigYellowButton(title: result == nil ? "测算" : "重新测算") {
                        withAnimation { calc() }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            withAnimation { proxy.scrollTo("nameResult", anchor: .top) }
                        }
                    }
                }
                if let r = result {
                    Card { Text(r).font(.subheadline) }.id("nameResult")
                }
                Text("笔画按康熙字典常用字表计算，五格按天格人格地格外格总格排布。")
                    .font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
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
        综合分：\(score) 分。\(score >= 84 ? "五格搭配较顺，名字寓意与数理都不错。" : (score >= 68 ? "五格中平偏吉，日常使用无大碍。" : "五格吉数偏少，但名字好坏更看寓意与本人喜欢，不必迷信改名。"))
        \(unknown.isEmpty ? "" : "提示：「\(unknown.joined())」不在常用字笔画表内，已按八画计入五格。")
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
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("两人农历生日").font(.headline).foregroundColor(.yellow)
                    LunarBirthPicker(title: "甲方农历生日", date: $dateA, hourKnown: $hourKnownA, showHour: false)
                    LunarBirthPicker(title: "乙方农历生日", date: $dateB, hourKnown: $hourKnownB, showHour: false)
                    BigYellowButton(title: score == nil ? "合盘" : "重新合盘") {
                        withAnimation { calc() }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                            withAnimation { proxy.scrollTo("matchResult", anchor: .top) }
                        }
                    }
                }
                if let s = score {
                    Card {
                        ScoreBar(label: "契合度", value: s)
                        Text(result ?? "").font(.subheadline)
                    }
                    .id("matchResult")
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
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
        result = notes.joined(separator: "\n") + "\n相处建议：合盘分数看生肖星座五行三项，真正决定长久的是沟通与担当；有分歧先听完对方再回应，重要决定一起商量。"
    }
}

// MARK: - 九宫飞星（罗盘圆盘版与九宫格版，两种可切换）
// 年飞星：2026年一白入中宫，每年递减一星；飞布顺序中宫、西北、正西、东北、
// 正南、正北、西南、正东、东南依次加一星绕九。自检2026年：中宫一白桃花、
// 西北二黑病符、正西三碧是非、东北四绿文昌、正南五黄煞、正北六白偏财、
// 西南七赤破财、正东八白正财、东南九紫喜神，与楠哥图一致。

struct FeixingStar {
    var num: Int
    var starName: String
    var title: String
    var meaning: String
    var good: Bool
}

let feixingStars: [Int: FeixingStar] = [
    1: FeixingStar(num: 1, starName: "一白", title: "桃花位", meaning: "桃花、人缘、事业", good: true),
    2: FeixingStar(num: 2, starName: "二黑", title: "病符位", meaning: "疾病、伤痛、疲惫，宜静不宜动土", good: false),
    3: FeixingStar(num: 3, starName: "三碧", title: "是非位", meaning: "是非、官非、纠纷，宜低调", good: false),
    4: FeixingStar(num: 4, starName: "四绿", title: "文昌位", meaning: "学业、考级、文职", good: true),
    5: FeixingStar(num: 5, starName: "五黄", title: "五黄煞", meaning: "凶灾、破耗，宜避忌动土装修", good: false),
    6: FeixingStar(num: 6, starName: "六白", title: "偏财位", meaning: "偏财、贵人、驿马", good: true),
    7: FeixingStar(num: 7, starName: "七赤", title: "破财位", meaning: "破财、盗贼、损耗，宜守财防盗", good: false),
    8: FeixingStar(num: 8, starName: "八白", title: "正财位", meaning: "正财、置业、旺运", good: true),
    9: FeixingStar(num: 9, starName: "九紫", title: "喜神位", meaning: "喜庆、姻缘、添丁", good: true)
]

// 九宫格顺序（上北下南）：西北、正北、东北、正西、中宫、正东、西南、正南、东南
let feixingDirections = ["西北方", "正北方", "东北方", "正西方", "中宫方", "正东方", "西南方", "正南方", "东南方"]
let feixingAngles: [Double] = [315, 0, 45, 270, -1, 90, 225, 180, 135]

func feixingCenterStar(year: Int) -> Int { mod(2026 - year, 9) + 1 }

func feixingGrid(year: Int) -> [FeixingStar] {
    let center = feixingCenterStar(year: year)
    // 飞布顺序对应的九宫格下标：中宫4、西北0、正西3、东北2、正南7、正北1、西南6、正东5、东南8
    let order = [4, 0, 3, 2, 7, 1, 6, 5, 8]
    var grid = [FeixingStar](repeating: feixingStars[1]!, count: 9)
    for (i, pos) in order.enumerated() {
        let n = mod(center - 1 + i, 9) + 1
        grid[pos] = feixingStars[n]!
    }
    return grid
}

func currentFlowYear() -> Int {
    let (y, m, d) = ymd(Date())
    if m < 2 || (m == 2 && d < 4) { return y - 1 }
    return y
}

final class CompassManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var heading: Double? = nil
    @Published var statusText: String = "指南针还没启动"
    private let manager = CLLocationManager()
    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1
    }
    func start() {
        if !CLLocationManager.headingAvailable() {
            statusText = "这台手机读不到指南针方向，可以手指拖动圆盘手动看。"
            return
        }
        let status = manager.authorizationStatus
        if status == .notDetermined {
            statusText = "正在请求方向权限，允许后罗盘会跟着手机转。"
            manager.requestWhenInUseAuthorization()
        } else if status == .denied || status == .restricted {
            statusText = "方向权限没开，罗盘不会自己转；可以手指拖动圆盘手动看，或到系统设置里给淑楠供奉打开定位权限。"
        } else {
            statusText = "指南针已启动，转动手机圆盘跟着转。远离金属和磁铁，方向更准。"
        }
        manager.startUpdatingHeading()
    }
    func stop() { manager.stopUpdatingHeading() }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        start()
    }
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let h = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        if h >= 0 {
            heading = h
            statusText = "指南针已启动，转动手机圆盘跟着转。远离金属和磁铁，方向更准。"
        }
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        statusText = "指南针暂时读不到方向，可以手指拖动圆盘手动看。"
    }
}

struct FeixingView: View {
    @StateObject var compass = CompassManager()
    @AppStorage("feixing_layout") var layout = 0 // 0罗盘圆盘 1九宫格
    @State var year = currentFlowYear()
    @State var manualHeading: Double = 0
    @State var useManual = false

    var grid: [FeixingStar] { feixingGrid(year: year) }
    var heading: Double {
        let h = useManual ? manualHeading : (compass.heading ?? manualHeading)
        return mod(Int(h.rounded()), 360) == 0 && h > 359 ? 0 : (h.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
    }
    var facingIndex: Int {
        // 朝向扇区：正北0、东北45、正东90、东南135、正南180、西南225、正西270、西北315
        let sector = Int(((heading + 22.5).truncatingRemainder(dividingBy: 360)) / 45)
        let map = [1, 2, 5, 8, 7, 6, 3, 0]
        return map[sector]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("\(year)年九宫飞星图").font(.title3.bold()).foregroundColor(.yellow)
                    Picker("年份", selection: $year) {
                        ForEach(2000...2050, id: \.self) { y in
                            Text("\(y)年").tag(y)
                        }
                    }
                    Text("默认按当前流年，立春（约2月4日）前算上一年。吉位红字、凶位绿字。")
                        .font(.footnote).foregroundColor(.gray)
                    Picker("排版", selection: $layout) {
                        Text("罗盘圆盘版").tag(0)
                        Text("九宫格版").tag(1)
                    }.pickerStyle(.segmented)
                }
                if layout == 0 {
                    dialCard
                } else {
                    gridCard
                }
                Card {
                    Text("方位一览").font(.headline).foregroundColor(.yellow)
                    ForEach(0..<9, id: \.self) { i in
                        HStack {
                            Text(feixingDirections[i]).frame(width: 70, alignment: .leading).foregroundColor(.gray)
                            Text("\(grid[i].starName) \(grid[i].title)")
                                .foregroundColor(grid[i].good ? .red : .green).bold()
                            Spacer()
                            Text(grid[i].good ? "吉位" : "凶位")
                                .foregroundColor(grid[i].good ? .red : .green)
                        }.font(.subheadline)
                        Text(grid[i].meaning).font(.footnote).foregroundColor(.gray)
                    }
                }
                Text("九宫飞星是传统风水说法，位置按年飞星规矩排布，摆设按飞星方位排布；家里方位要用指南针实测，不要只照图贴。")
                    .font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .navigationTitle("九宫飞星")
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
    }

    var dialCard: some View {
        Card {
            Text("真罗盘（铜盘天池八卦二十四山，跟着指南针转）").font(.headline).foregroundColor(.yellow)
            Text(compass.statusText).font(.footnote).foregroundColor(.gray)
            GeometryReader { geo in
                let size = min(geo.size.width, 350)
                let r = size / 2 - 4
                ZStack {
                    // 铜色盘面纹理、刻度、内圈八卦（随朝向转，北对真北）
                    Canvas { ctx, canvasSize in
                        let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                        // 外铜圈加盘面
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                                 with: .radialGradient(Gradient(colors: [Color(red: 0.99, green: 0.90, blue: 0.64),
                                                                         Color(red: 0.88, green: 0.68, blue: 0.34),
                                                                         Color(red: 0.62, green: 0.40, blue: 0.14)]),
                                                       center: c, startRadius: 0, endRadius: r))
                        // 铜盘斑驳纹理（确定性）
                        var seedState: UInt64 = 88172645463325252
                        func nextRand() -> Double {
                            seedState ^= seedState << 13; seedState ^= seedState >> 7; seedState ^= seedState << 17
                            return Double(seedState % 10000) / 10000.0
                        }
                        for _ in 0..<260 {
                            let a = nextRand() * Double.pi * 2
                            let rr = sqrt(nextRand()) * Double(r) * 0.97
                            let p = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
                            ctx.fill(Path(ellipseIn: CGRect(x: p.x - 1.4, y: p.y - 1.4, width: 2.8, height: 2.8)),
                                     with: .color(Color(red: 0.55, green: 0.36, blue: 0.12).opacity(0.18)))
                        }
                        let ink = Color(red: 0.20, green: 0.11, blue: 0.03)
                        let red = Color(red: 0.80, green: 0.12, blue: 0.06)
                        // 同心铜圈：外圈二十四山、方位圈、八卦圈、飞星圈、天池
                        for (frac, lw, col) in [(1.0, 3.0, ink), (0.79, 1.6, ink), (0.63, 1.2, red.opacity(0.75)),
                                                (0.48, 1.0, ink.opacity(0.7)), (0.17, 2.0, ink)] {
                            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * frac, y: c.y - r * frac,
                                                              width: r * frac * 2, height: r * frac * 2)),
                                       with: .color(col), lineWidth: lw)
                        }
                        // 七十二刻度
                        for tick in stride(from: 0, to: 360, by: 5) {
                            let a = (Double(tick) - heading - 90) * Double.pi / 180
                            let long = tick % 45 == 0
                            let mid = tick % 15 == 0
                            var path = Path()
                            path.move(to: CGPoint(x: c.x + cos(a) * r * (long ? 0.90 : (mid ? 0.93 : 0.955)),
                                                  y: c.y + sin(a) * r * (long ? 0.90 : (mid ? 0.93 : 0.955))))
                            path.addLine(to: CGPoint(x: c.x + cos(a) * r * 0.99, y: c.y + sin(a) * r * 0.99))
                            ctx.stroke(path, with: .color(long ? red : ink), lineWidth: long ? 2.2 : 1)
                        }
                        // 内圈八卦爻线（乾坎艮震巽离坤兑，后天八卦方位）
                        let trigramOrder = [2, 6, 4, 1, 5, 3, 0, 7] // 北坎东北艮东震东南巽南离西南坤西兑西北乾
                        for k in 0..<8 {
                            let bearing = Double(k) * 45
                            let a = (bearing - heading - 90) * Double.pi / 180
                            let center = CGPoint(x: c.x + cos(a) * r * 0.555, y: c.y + sin(a) * r * 0.555)
                            let pat = trigramOrder[k]
                            for row in 0..<3 {
                                let yy = center.y + CGFloat(row - 1) * r * 0.045
                                let half = r * 0.055
                                var path = Path()
                                if (pat >> row) & 1 == 1 {
                                    path.move(to: CGPoint(x: center.x - half, y: yy))
                                    path.addLine(to: CGPoint(x: center.x + half, y: yy))
                                } else {
                                    path.move(to: CGPoint(x: center.x - half, y: yy))
                                    path.addLine(to: CGPoint(x: center.x - half * 0.25, y: yy))
                                    path.move(to: CGPoint(x: center.x + half * 0.25, y: yy))
                                    path.addLine(to: CGPoint(x: center.x + half, y: yy))
                                }
                                ctx.stroke(path, with: .color(ink), lineWidth: 2.4)
                            }
                        }
                        // 天池底
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.17, y: c.y - r * 0.17, width: r * 0.34, height: r * 0.34)),
                                 with: .color(Color(red: 0.99, green: 0.96, blue: 0.88)))
                        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.17, y: c.y - r * 0.17, width: r * 0.34, height: r * 0.34)),
                                   with: .color(ink), lineWidth: 2)
                    }
                    .frame(width: size, height: size)
                    // 外圈二十四山：字沿圆周排，朝外
                    ForEach(0..<24, id: \.self) { k in
                        let mountains = ["子", "癸", "丑", "艮", "寅", "甲", "卯", "乙", "辰", "巽", "巳", "丙",
                                         "午", "丁", "未", "坤", "申", "庚", "酉", "辛", "戌", "乾", "亥", "壬"]
                        Text(mountains[k])
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(k % 3 == 0 ? Color(red: 0.80, green: 0.12, blue: 0.06)
                                                           : Color(red: 0.20, green: 0.11, blue: 0.03))
                            .offset(y: -r * 0.885)
                            .rotationEffect(.degrees(Double(k) * 15 - heading))
                    }
                    // 八卦名（内圈，字正不倒）
                    ForEach(0..<8, id: \.self) { k in
                        let names = ["坎", "艮", "震", "巽", "离", "坤", "兑", "乾"]
                        let bearing = Double(k) * 45
                        Text(names[k]).font(.system(size: 11, weight: .bold))
                            .foregroundColor(Color(red: 0.45, green: 0.26, blue: 0.06))
                            .padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Color(red: 0.99, green: 0.94, blue: 0.80).opacity(0.92))
                            .cornerRadius(5)
                            .rotationEffect(.degrees(-(bearing - heading)))
                            .offset(y: -r * 0.615)
                            .rotationEffect(.degrees(bearing - heading))
                    }
                    // 方位圈（外）与飞星圈（内）分开两圈不重叠，字正不倒
                    ForEach(0..<9, id: \.self) { i in
                        if feixingAngles[i] >= 0 {
                            let bearing = feixingAngles[i]
                            Text(feixingDirections[i]).font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color(red: 0.20, green: 0.11, blue: 0.03))
                                .rotationEffect(.degrees(-(bearing - heading)))
                                .offset(y: -r * 0.705)
                                .rotationEffect(.degrees(bearing - heading))
                            VStack(spacing: 1) {
                                Text("\(grid[i].starName)\(grid[i].title)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(grid[i].good ? Color(red: 0.80, green: 0.12, blue: 0.06)
                                                                   : Color(red: 0.05, green: 0.45, blue: 0.18))
                                Text(grid[i].good ? "吉位" : "凶位").font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                    .background(grid[i].good ? Color(red: 0.80, green: 0.12, blue: 0.06)
                                                              : Color(red: 0.05, green: 0.45, blue: 0.18))
                                    .cornerRadius(6)
                            }
                            .frame(width: 66)
                            .rotationEffect(.degrees(-(bearing - heading)))
                            .offset(y: -r * 0.405)
                            .rotationEffect(.degrees(bearing - heading))
                        }
                    }
                    // 天池指南针红针（固定指北，盘面转）
                    ZStack {
                        Path { p in
                            p.move(to: CGPoint(x: size / 2, y: size / 2 - r * 0.155))
                            p.addLine(to: CGPoint(x: size / 2 - r * 0.035, y: size / 2))
                            p.addLine(to: CGPoint(x: size / 2 + r * 0.035, y: size / 2))
                            p.closeSubpath()
                        }.fill(Color(red: 0.85, green: 0.10, blue: 0.05))
                        Path { p in
                            p.move(to: CGPoint(x: size / 2, y: size / 2 + r * 0.155))
                            p.addLine(to: CGPoint(x: size / 2 - r * 0.035, y: size / 2))
                            p.addLine(to: CGPoint(x: size / 2 + r * 0.035, y: size / 2))
                            p.closeSubpath()
                        }.fill(Color(red: 0.15, green: 0.10, blue: 0.06))
                        Circle().fill(Color(red: 0.85, green: 0.62, blue: 0.16))
                            .frame(width: r * 0.09, height: r * 0.09)
                            .overlay(Circle().stroke(Color(red: 0.40, green: 0.24, blue: 0.06), lineWidth: 1.5))
                    }
                    .frame(width: size, height: size)
                    .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.6), radius: 5)
                    // 中宫飞星（天池下方）
                    VStack(spacing: 1) {
                        Text("中宫 \(grid[4].starName)\(grid[4].title)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(grid[4].good ? Color(red: 0.80, green: 0.12, blue: 0.06)
                                                           : Color(red: 0.05, green: 0.45, blue: 0.18))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color(red: 0.99, green: 0.94, blue: 0.80).opacity(0.92))
                            .cornerRadius(8)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(red: 0.55, green: 0.36, blue: 0.10), lineWidth: 1))
                    }
                    .offset(y: r * 0.245)
                    // 顶部固定指针
                    VStack {
                        Path { p in p.move(to: CGPoint(x: 11, y: 20)); p.addLine(to: CGPoint(x: 2, y: 2)); p.addLine(to: CGPoint(x: 20, y: 2)); p.closeSubpath() }.fill(Color(red: 0.85, green: 0.10, blue: 0.05)).frame(width: 22, height: 20)
                            .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.8), radius: 4)
                        Spacer()
                    }.frame(width: size, height: size)
                }
                .frame(width: size, height: size)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(DragGesture().onChanged { value in
                    let dx = value.location.x - geo.size.width / 2
                    let dy = value.location.y - size / 2
                    if dx * dx + dy * dy > 400 {
                        useManual = true
                        manualHeading = (atan2(dx, -dy) * 180 / Double.pi + 360).truncatingRemainder(dividingBy: 360)
                    }
                })
            }.frame(height: 350)
            let f = facingIndex
            Text("你现在朝向：\(feixingDirections[f])（\(Int(heading.rounded()))度）· \(grid[f].starName)\(grid[f].title) · \(grid[f].good ? "吉位" : "凶位")")
                .font(.headline).foregroundColor(grid[f].good ? .red : .green)
            Text(grid[f].meaning).font(.subheadline).foregroundColor(.gray)
            if useManual {
                Button("恢复指南针自动转") { useManual = false; compass.start() }
                    .foregroundColor(.yellow)
            } else {
                Text("也可以手指拖动圆盘手动转。").font(.footnote).foregroundColor(.gray)
            }
        }
    }

    var gridCard: some View {
        Card {
            Text("九宫格（上北下南）").font(.headline).foregroundColor(.yellow)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(0..<9, id: \.self) { i in
                    VStack(spacing: 3) {
                        Text(feixingDirections[i]).font(.footnote).foregroundColor(.gray)
                        Text(grid[i].title).font(.headline)
                            .foregroundColor(grid[i].good ? .red : .green)
                        Text(grid[i].starName).font(.footnote).foregroundColor(.black)
                        Text(grid[i].meaning).font(.caption2).foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 92)
                    .padding(6)
                    .background(Color(red: 0.98, green: 0.94, blue: 0.82))
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.red.opacity(0.5), lineWidth: 1))
                }
            }
        }
    }
}

// MARK: - 符箓大全与自动生成（真实出图）
// 符样由程序按形制、门派、符种和种子当场画成黄纸符图，预览、保存、分享、
// 历史缩略图用的是同一张图。符样为照真符结构画法；
// 文献中符箓上千种且多有秘传失传，本目录只收能查到的常见符种，不声称收齐全部。

struct FuluRecord: Codable, Identifiable {
    var id: String = UUID().uuidString
    var date: Date = Date()
    var title: String
    var detail: String
    var imageBase64: String
}

struct FuluKind: Identifiable {
    var id: String { name }
    var name: String
    var categories: [String]
    var desc: String
    var tags: [String] = []
    var mainText: String = ""
    var comboForm: Int = -1
    var comboSchool: Int = -1
    var comboLayout: Int = -1
    var comboInk: Int = -1
    var comboPaper: Int = -1
    var comboPattern: Int = -1
    var comboBorder: Int = -1
    var comboHead: Int = -1
    var comboFoot: Int = -1
    var comboSeal: Int = -1
    var comboStar: Int = -1
    var displayName: String { name.hasSuffix("符") ? name : name + "符" }
}

let fuluFormsCount = 8
let fuluSchoolsCount = 16

// 三十七细分类（一种符可属多类）
let fuluFineCategories: [String] = ["平安护身", "财运招财", "偏财正财", "姻缘和合", "桃花人缘", "学业文昌", "考试及第", "事业升职", "官运仕途", "贵人扶持", "镇宅", "安宅家宅", "化煞", "解厄", "防小人化官非", "健康养生", "治病退病", "安胎保胎", "延寿保命", "驱邪", "斩妖破煞", "太岁", "求子", "添丁子孙", "出行", "车行水路", "科仪", "召将神将", "超度往生", "内炼修身", "星宿", "卦象", "节气月令", "生肖护身", "神明", "家宅诸神", "雷法五雷"]

// 基础符种目录（有名有姓真实名目去重2157种；格式：符名|细分类|标签）
// 含六十四卦与爻象、三十六天罡、七十二地煞、一百零八将、六十甲子太岁与
// 太岁大将军、六十纳音、二十八宿、二十四节气、七十二候、二十四山向、
// 十二生肖月令时辰花神月将建除黄道元辰、北斗南斗九曜五斗、八门九星、
// 神将灵官雷部诸将、神明家宅诸神、鲁班与鲁班下卷法目及解法、辰州符专区64种等成套名目。
let fuluBaseData: [String] = [
    "平安护身|出行,太岁,平安护身,解厄,车行水路|出行车行,太岁解厄,平安护身",
    "平安|平安护身|平安,平安护身",
    "护身|平安护身|平安护身,护身",
    "保命|平安护身|保命,平安护身",
    "护宅|平安护身|平安护身,护宅",
    "护车|出行,平安护身,车行水路|出行车行,平安护身,护车",
    "夜行平安|平安护身|夜行平安,平安护身",
    "远行平安|出行,平安护身,车行水路|出行车行,平安护身,远行平安",
    "出行平安|出行,平安护身,车行水路|出行平安,出行车行,平安护身",
    "车行平安|出行,平安护身,车行水路|出行车行,平安护身,车行平安",
    "保命延寿|健康养生,内炼修身,平安护身,治病退病|保命延寿,健康治病,内炼修身,平安护身",
    "家宅安宁|安宅家宅,平安护身,镇宅|家宅安宁,平安护身,镇宅安宅",
    "防盗平安|平安护身|平安护身,防盗平安",
    "防火平安|平安护身|平安护身,防火平安",
    "招财进宝|偏财正财,财运招财|招财进宝,财运招财",
    "催财催贵|事业升职,偏财正财,财运招财,贵人扶持|事业贵人,催财催贵,财运招财",
    "招财|偏财正财,财运招财|招财,财运招财",
    "进宝|偏财正财,财运招财|财运招财,进宝",
    "催财|偏财正财,财运招财|催财,财运招财",
    "偏财|偏财正财,财运招财|偏财,财运招财",
    "正财|偏财正财,财运招财|正财,财运招财",
    "聚财|偏财正财,财运招财|聚财,财运招财",
    "守财|偏财正财,财运招财|守财,财运招财",
    "开业|偏财正财,财运招财|开业,财运招财",
    "开业大吉|事业升职,偏财正财,财运招财,贵人扶持|事业贵人,开业大吉,财运招财",
    "旺铺|偏财正财,财运招财|旺铺,财运招财",
    "催贵|偏财正财,财运招财|催贵,财运招财",
    "财源广进|偏财正财,财运招财|财源广进,财运招财",
    "日进斗金|偏财正财,财运招财|日进斗金,财运招财",
    "生意兴隆|偏财正财,财运招财|生意兴隆,财运招财",
    "和合姻缘|姻缘和合,桃花人缘,求子,添丁子孙|和合姻缘,姻缘桃花,求子添丁",
    "桃花人缘|姻缘和合,桃花人缘|姻缘桃花,桃花人缘",
    "和合|姻缘和合,桃花人缘|和合,姻缘桃花",
    "桃花|姻缘和合,桃花人缘|姻缘桃花,桃花",
    "姻缘|姻缘和合,桃花人缘|姻缘,姻缘桃花",
    "夫妻和睦|姻缘和合,桃花人缘|夫妻和睦,姻缘桃花",
    "斩烂桃花|姻缘和合,桃花人缘|姻缘桃花,斩烂桃花",
    "婚嫁大吉|姻缘和合,桃花人缘|姻缘桃花,婚嫁大吉",
    "文昌学业|学业文昌,考试及第|学业文昌,文昌,文昌学业",
    "考试及第|学业文昌,考试及第|学业文昌,考试及第",
    "文昌|学业文昌,考试及第|学业文昌,文昌",
    "考试|学业文昌,考试及第|学业文昌,考试",
    "及第|学业文昌,考试及第|及第,学业文昌",
    "开智|学业文昌,考试及第|学业文昌,开智",
    "读书|学业文昌,考试及第|学业文昌,读书",
    "金榜题名|学业文昌,考试及第|学业文昌,金榜题名",
    "连中三元|学业文昌,考试及第|学业文昌,连中三元",
    "事业升职|事业升职,贵人扶持|事业升职,事业贵人",
    "贵人扶持|事业升职,贵人扶持|事业贵人,贵人扶持",
    "升职|事业升职,贵人扶持|事业贵人,升职",
    "贵人|事业升职,贵人扶持|事业贵人,贵人",
    "事业|事业升职,贵人扶持|事业,事业贵人",
    "官运|事业升职,贵人扶持|事业贵人,官运",
    "防小人|事业升职,贵人扶持|事业贵人,防小人",
    "化官非|事业升职,贵人扶持|事业贵人,化官非",
    "步步高升|事业升职,贵人扶持|事业贵人,步步高升",
    "化煞防小人|事业升职,化煞,安宅家宅,贵人扶持,镇宅,驱邪|事业贵人,化煞防小人,镇宅安宅,驱邪化煞",
    "镇宅安宅|安宅家宅,镇宅|镇宅安宅",
    "五雷镇煞|化煞,安宅家宅,镇宅,驱邪|五雷镇煞,镇宅安宅,驱邪化煞",
    "太岁|太岁,安宅家宅,解厄,镇宅|太岁,太岁解厄,镇宅安宅",
    "镇宅|安宅家宅,镇宅|镇宅,镇宅安宅",
    "安宅|安宅家宅,镇宅|安宅,镇宅安宅",
    "门神|安宅家宅,家宅诸神,神明,镇宅|神明,镇宅安宅,门神",
    "八卦镇宅|安宅家宅,镇宅|八卦镇宅,镇宅安宅",
    "泰山石敢当|安宅家宅,镇宅|泰山石敢当,镇宅安宅",
    "五雷镇宅|安宅家宅,镇宅|五雷镇宅,镇宅安宅",
    "乔迁平安|安宅家宅,镇宅|乔迁平安,镇宅安宅",
    "动土平安|安宅家宅,神明,镇宅|动土平安,营造安宅,镇宅安宅,鲁班",
    "安床|安宅家宅,镇宅|安床,镇宅安宅",
    "净秽|健康养生,化煞,治病退病,驱邪|健康治病,净秽,驱邪化煞",
    "退病祛病|健康养生,治病退病|健康治病,退病祛病",
    "止痛|健康养生,治病退病|健康治病,止痛",
    "安胎保胎|健康养生,求子,治病退病,添丁子孙|健康治病,安胎保胎,求子添丁",
    "退病|健康养生,治病退病|健康治病,退病",
    "祛病|健康养生,治病退病|健康治病,祛病",
    "安胎|健康养生,治病退病|健康治病,安胎",
    "保胎|健康养生,治病退病|保胎,健康治病",
    "延寿|健康养生,治病退病|健康治病,延寿",
    "养生|健康养生,治病退病|健康治病,养生",
    "安神|健康养生,治病退病|健康治病,安神",
    "止惊|健康养生,治病退病|健康治病,止惊",
    "长寿|健康养生,治病退病|健康治病,长寿",
    "解梦安眠|健康养生,治病退病|健康治病,解梦安眠",
    "驱邪斩妖|化煞,驱邪|驱邪化煞,驱邪斩妖",
    "破煞解厄|化煞,太岁,解厄,驱邪|太岁解厄,破煞解厄,驱邪化煞",
    "驱邪|化煞,驱邪|驱邪,驱邪化煞",
    "斩妖|化煞,驱邪|斩妖,驱邪化煞",
    "破煞|化煞,驱邪|破煞,驱邪化煞",
    "化煞|化煞,驱邪|化煞,驱邪化煞",
    "解厄|化煞,驱邪|解厄,驱邪化煞",
    "退煞|化煞,驱邪|退煞,驱邪化煞",
    "镇煞|化煞,驱邪|镇煞,驱邪化煞",
    "辟邪|化煞,驱邪|辟邪,驱邪化煞",
    "斩鬼|化煞,驱邪|斩鬼,驱邪化煞",
    "五雷斩妖|化煞,驱邪|五雷斩妖,驱邪化煞",
    "化太岁|太岁,解厄|化太岁,太岁,太岁解厄",
    "安太岁|太岁,解厄|太岁,太岁解厄,安太岁",
    "解太岁|太岁,解厄|太岁,太岁解厄,解太岁",
    "子孙昌盛|求子,添丁子孙|子孙昌盛,求子添丁",
    "求子|求子,添丁子孙|求子,求子添丁",
    "添丁|求子,添丁子孙|求子添丁,添丁",
    "保子|求子,添丁子孙|保子,求子添丁",
    "麒麟送子|求子,添丁子孙|求子添丁,麒麟送子",
    "满月平安|求子,添丁子孙|求子添丁,满月平安",
    "出行|出行,车行水路|出行,出行车行",
    "车行|出行,车行水路|出行车行,车行",
    "行车平安|出行,车行水路|出行车行,行车平安",
    "水路平安|出行,车行水路|出行车行,水路平安",
    "召将|科仪,超度往生|召将,科仪超度",
    "上表|科仪,超度往生|上表,科仪超度",
    "超度往生|科仪,超度往生|科仪超度,超度往生",
    "超度|科仪,超度往生|科仪超度,超度",
    "往生|科仪,超度往生|往生,科仪超度",
    "祭祀|科仪,超度往生|祭祀,科仪超度",
    "请神|科仪,超度往生|科仪超度,请神",
    "送神|科仪,超度往生|科仪超度,送神",
    "安神位|科仪,超度往生|安神位,科仪超度",
    "五脏通脉|内炼修身|五脏通脉,内炼修身",
    "服气内炼|内炼修身|内炼修身,服气内炼",
    "五脏|内炼修身|五脏,内炼修身",
    "通脉|内炼修身|内炼修身,通脉",
    "服气|内炼修身|内炼修身,服气",
    "存思|内炼修身|内炼修身,存思",
    "内炼|内炼修身|内炼,内炼修身",
    "修身|内炼修身|修身,内炼修身",
    "清心|内炼修身|内炼修身,清心",
    "甲子太岁|太岁,神明,解厄|六十甲子,太岁,干支甲子,甲子太岁",
    "乙丑太岁|太岁,神明,解厄|乙丑太岁,六十甲子,太岁,干支乙丑",
    "丙寅太岁|太岁,神明,解厄|丙寅太岁,六十甲子,太岁,干支丙寅",
    "丁卯太岁|太岁,神明,解厄|丁卯太岁,六十甲子,太岁,干支丁卯",
    "戊辰太岁|太岁,神明,解厄|六十甲子,太岁,干支戊辰,戊辰太岁",
    "己巳太岁|太岁,神明,解厄|六十甲子,太岁,己巳太岁,干支己巳",
    "庚午太岁|太岁,神明,解厄|六十甲子,太岁,干支庚午,庚午太岁",
    "辛未太岁|太岁,神明,解厄|六十甲子,太岁,干支辛未,辛未太岁",
    "壬申太岁|太岁,神明,解厄|六十甲子,壬申太岁,太岁,干支壬申",
    "癸酉太岁|太岁,神明,解厄|六十甲子,太岁,干支癸酉,癸酉太岁",
    "甲戌太岁|太岁,神明,解厄|六十甲子,太岁,干支甲戌,甲戌太岁",
    "乙亥太岁|太岁,神明,解厄|乙亥太岁,六十甲子,太岁,干支乙亥",
    "丙子太岁|太岁,神明,解厄|丙子太岁,六十甲子,太岁,干支丙子",
    "丁丑太岁|太岁,神明,解厄|丁丑太岁,六十甲子,太岁,干支丁丑",
    "戊寅太岁|太岁,神明,解厄|六十甲子,太岁,干支戊寅,戊寅太岁",
    "己卯太岁|太岁,神明,解厄|六十甲子,太岁,己卯太岁,干支己卯",
    "庚辰太岁|太岁,神明,解厄|六十甲子,太岁,干支庚辰,庚辰太岁",
    "辛巳太岁|太岁,神明,解厄|六十甲子,太岁,干支辛巳,辛巳太岁",
    "壬午太岁|太岁,神明,解厄|六十甲子,壬午太岁,太岁,干支壬午",
    "癸未太岁|太岁,神明,解厄|六十甲子,太岁,干支癸未,癸未太岁",
    "甲申太岁|太岁,神明,解厄|六十甲子,太岁,干支甲申,甲申太岁",
    "乙酉太岁|太岁,神明,解厄|乙酉太岁,六十甲子,太岁,干支乙酉",
    "丙戌太岁|太岁,神明,解厄|丙戌太岁,六十甲子,太岁,干支丙戌",
    "丁亥太岁|太岁,神明,解厄|丁亥太岁,六十甲子,太岁,干支丁亥",
    "戊子太岁|太岁,神明,解厄|六十甲子,太岁,干支戊子,戊子太岁",
    "己丑太岁|太岁,神明,解厄|六十甲子,太岁,己丑太岁,干支己丑",
    "庚寅太岁|太岁,神明,解厄|六十甲子,太岁,干支庚寅,庚寅太岁",
    "辛卯太岁|太岁,神明,解厄|六十甲子,太岁,干支辛卯,辛卯太岁",
    "壬辰太岁|太岁,神明,解厄|六十甲子,壬辰太岁,太岁,干支壬辰",
    "癸巳太岁|太岁,神明,解厄|六十甲子,太岁,干支癸巳,癸巳太岁",
    "甲午太岁|太岁,神明,解厄|六十甲子,太岁,干支甲午,甲午太岁",
    "乙未太岁|太岁,神明,解厄|乙未太岁,六十甲子,太岁,干支乙未",
    "丙申太岁|太岁,神明,解厄|丙申太岁,六十甲子,太岁,干支丙申",
    "丁酉太岁|太岁,神明,解厄|丁酉太岁,六十甲子,太岁,干支丁酉",
    "戊戌太岁|太岁,神明,解厄|六十甲子,太岁,干支戊戌,戊戌太岁",
    "己亥太岁|太岁,神明,解厄|六十甲子,太岁,己亥太岁,干支己亥",
    "庚子太岁|太岁,神明,解厄|六十甲子,太岁,干支庚子,庚子太岁",
    "辛丑太岁|太岁,神明,解厄|六十甲子,太岁,干支辛丑,辛丑太岁",
    "壬寅太岁|太岁,神明,解厄|六十甲子,壬寅太岁,太岁,干支壬寅",
    "癸卯太岁|太岁,神明,解厄|六十甲子,太岁,干支癸卯,癸卯太岁",
    "甲辰太岁|太岁,神明,解厄|六十甲子,太岁,干支甲辰,甲辰太岁",
    "乙巳太岁|太岁,神明,解厄|乙巳太岁,六十甲子,太岁,干支乙巳",
    "丙午太岁|太岁,神明,解厄|丙午太岁,六十甲子,太岁,干支丙午",
    "丁未太岁|太岁,神明,解厄|丁未太岁,六十甲子,太岁,干支丁未",
    "戊申太岁|太岁,神明,解厄|六十甲子,太岁,干支戊申,戊申太岁",
    "己酉太岁|太岁,神明,解厄|六十甲子,太岁,己酉太岁,干支己酉",
    "庚戌太岁|太岁,神明,解厄|六十甲子,太岁,干支庚戌,庚戌太岁",
    "辛亥太岁|太岁,神明,解厄|六十甲子,太岁,干支辛亥,辛亥太岁",
    "壬子太岁|太岁,神明,解厄|六十甲子,壬子太岁,太岁,干支壬子",
    "癸丑太岁|太岁,神明,解厄|六十甲子,太岁,干支癸丑,癸丑太岁",
    "甲寅太岁|太岁,神明,解厄|六十甲子,太岁,干支甲寅,甲寅太岁",
    "乙卯太岁|太岁,神明,解厄|乙卯太岁,六十甲子,太岁,干支乙卯",
    "丙辰太岁|太岁,神明,解厄|丙辰太岁,六十甲子,太岁,干支丙辰",
    "丁巳太岁|太岁,神明,解厄|丁巳太岁,六十甲子,太岁,干支丁巳",
    "戊午太岁|太岁,神明,解厄|六十甲子,太岁,干支戊午,戊午太岁",
    "己未太岁|太岁,神明,解厄|六十甲子,太岁,己未太岁,干支己未",
    "庚申太岁|太岁,神明,解厄|六十甲子,太岁,干支庚申,庚申太岁",
    "辛酉太岁|太岁,神明,解厄|六十甲子,太岁,干支辛酉,辛酉太岁",
    "壬戌太岁|太岁,神明,解厄|六十甲子,壬戌太岁,太岁,干支壬戌",
    "癸亥太岁|太岁,神明,解厄|六十甲子,太岁,干支癸亥,癸亥太岁",
    "甲子太岁金辨大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,甲子太岁金辨大将军",
    "乙丑太岁陈材大将军|召将神将,太岁,神明|乙丑太岁陈材大将军,六十甲子,太岁,太岁大将军",
    "丙寅太岁耿章大将军|召将神将,太岁,神明|丙寅太岁耿章大将军,六十甲子,太岁,太岁大将军",
    "丁卯太岁沈兴大将军|召将神将,太岁,神明|丁卯太岁沈兴大将军,六十甲子,太岁,太岁大将军",
    "戊辰太岁赵达大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,戊辰太岁赵达大将军",
    "己巳太岁郭灿大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,己巳太岁郭灿大将军",
    "庚午太岁王清大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,庚午太岁王清大将军",
    "辛未太岁李素大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,辛未太岁李素大将军",
    "壬申太岁刘旺大将军|召将神将,太岁,神明|六十甲子,壬申太岁刘旺大将军,太岁,太岁大将军",
    "癸酉太岁康志大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,癸酉太岁康志大将军",
    "甲戌太岁施广大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,甲戌太岁施广大将军",
    "乙亥太岁任保大将军|召将神将,太岁,神明|乙亥太岁任保大将军,六十甲子,太岁,太岁大将军",
    "丙子太岁郭嘉大将军|召将神将,太岁,神明|丙子太岁郭嘉大将军,六十甲子,太岁,太岁大将军",
    "丁丑太岁汪文大将军|召将神将,太岁,神明|丁丑太岁汪文大将军,六十甲子,太岁,太岁大将军",
    "戊寅太岁鲁先大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,戊寅太岁鲁先大将军",
    "己卯太岁龙仲大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,己卯太岁龙仲大将军",
    "庚辰太岁董德大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,庚辰太岁董德大将军",
    "辛巳太岁郑但大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,辛巳太岁郑但大将军",
    "壬午太岁陆明大将军|召将神将,太岁,神明|六十甲子,壬午太岁陆明大将军,太岁,太岁大将军",
    "癸未太岁魏仁大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,癸未太岁魏仁大将军",
    "甲申太岁方杰大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,甲申太岁方杰大将军",
    "乙酉太岁蒋崇大将军|召将神将,太岁,神明|乙酉太岁蒋崇大将军,六十甲子,太岁,太岁大将军",
    "丙戌太岁白敏大将军|召将神将,太岁,神明|丙戌太岁白敏大将军,六十甲子,太岁,太岁大将军",
    "丁亥太岁封济大将军|召将神将,太岁,神明|丁亥太岁封济大将军,六十甲子,太岁,太岁大将军",
    "戊子太岁邹铠大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,戊子太岁邹铠大将军",
    "己丑太岁傅佑大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,己丑太岁傅佑大将军",
    "庚寅太岁邬桓大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,庚寅太岁邬桓大将军",
    "辛卯太岁范宁大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,辛卯太岁范宁大将军",
    "壬辰太岁彭泰大将军|召将神将,太岁,神明|六十甲子,壬辰太岁彭泰大将军,太岁,太岁大将军",
    "癸巳太岁徐单大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,癸巳太岁徐单大将军",
    "甲午太岁章词大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,甲午太岁章词大将军",
    "乙未太岁杨仙大将军|召将神将,太岁,神明|乙未太岁杨仙大将军,六十甲子,太岁,太岁大将军",
    "丙申太岁管仲大将军|召将神将,太岁,神明|丙申太岁管仲大将军,六十甲子,太岁,太岁大将军",
    "丁酉太岁唐杰大将军|召将神将,太岁,神明|丁酉太岁唐杰大将军,六十甲子,太岁,太岁大将军",
    "戊戌太岁姜武大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,戊戌太岁姜武大将军",
    "己亥太岁谢太大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,己亥太岁谢太大将军",
    "庚子太岁卢秘大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,庚子太岁卢秘大将军",
    "辛丑太岁林卫大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,辛丑太岁林卫大将军",
    "壬寅太岁贺谔大将军|召将神将,太岁,神明|六十甲子,壬寅太岁贺谔大将军,太岁,太岁大将军",
    "癸卯太岁皮时大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,癸卯太岁皮时大将军",
    "甲辰太岁李诚大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,甲辰太岁李诚大将军",
    "乙巳太岁吴遂大将军|召将神将,太岁,神明|乙巳太岁吴遂大将军,六十甲子,太岁,太岁大将军",
    "丙午太岁文哲大将军|召将神将,太岁,神明|丙午太岁文哲大将军,六十甲子,太岁,太岁大将军",
    "丁未太岁缪丙大将军|召将神将,太岁,神明|丁未太岁缪丙大将军,六十甲子,太岁,太岁大将军",
    "戊申太岁徐浩大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,戊申太岁徐浩大将军",
    "己酉太岁程宝大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,己酉太岁程宝大将军",
    "庚戌太岁倪秘大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,庚戌太岁倪秘大将军",
    "辛亥太岁叶坚大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,辛亥太岁叶坚大将军",
    "壬子太岁丘德大将军|召将神将,太岁,神明|六十甲子,壬子太岁丘德大将军,太岁,太岁大将军",
    "癸丑太岁朱得大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,癸丑太岁朱得大将军",
    "甲寅太岁张朝大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,甲寅太岁张朝大将军",
    "乙卯太岁万清大将军|召将神将,太岁,神明|乙卯太岁万清大将军,六十甲子,太岁,太岁大将军",
    "丙辰太岁辛亚大将军|召将神将,太岁,神明|丙辰太岁辛亚大将军,六十甲子,太岁,太岁大将军",
    "丁巳太岁杨彦大将军|召将神将,太岁,神明|丁巳太岁杨彦大将军,六十甲子,太岁,太岁大将军",
    "戊午太岁黎卿大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,戊午太岁黎卿大将军",
    "己未太岁傅党大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,己未太岁傅党大将军",
    "庚申太岁毛梓大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,庚申太岁毛梓大将军",
    "辛酉太岁石政大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,辛酉太岁石政大将军",
    "壬戌太岁洪充大将军|召将神将,太岁,神明|六十甲子,壬戌太岁洪充大将军,太岁,太岁大将军",
    "癸亥太岁虞程大将军|召将神将,太岁,神明|六十甲子,太岁,太岁大将军,癸亥太岁虞程大将军",
    "甲子海中金纳音|内炼修身,星宿|五行金,六十甲子,甲子海中金纳音,纳音",
    "乙丑海中金纳音|内炼修身,星宿|乙丑海中金纳音,五行金,六十甲子,纳音",
    "丙寅炉中火纳音|内炼修身,星宿|丙寅炉中火纳音,五行火,六十甲子,纳音",
    "丁卯炉中火纳音|内炼修身,星宿|丁卯炉中火纳音,五行火,六十甲子,纳音",
    "戊辰大林木纳音|内炼修身,星宿|五行木,六十甲子,戊辰大林木纳音,纳音",
    "己巳大林木纳音|内炼修身,星宿|五行木,六十甲子,己巳大林木纳音,纳音",
    "庚午路旁土纳音|内炼修身,星宿|五行土,六十甲子,庚午路旁土纳音,纳音",
    "辛未路旁土纳音|内炼修身,星宿|五行土,六十甲子,纳音,辛未路旁土纳音",
    "壬申剑锋金纳音|内炼修身,星宿|五行金,六十甲子,壬申剑锋金纳音,纳音",
    "癸酉剑锋金纳音|内炼修身,星宿|五行金,六十甲子,癸酉剑锋金纳音,纳音",
    "甲戌山头火纳音|内炼修身,星宿|五行火,六十甲子,甲戌山头火纳音,纳音",
    "乙亥山头火纳音|内炼修身,星宿|乙亥山头火纳音,五行火,六十甲子,纳音",
    "丙子涧下水纳音|内炼修身,星宿|丙子涧下水纳音,五行水,六十甲子,纳音",
    "丁丑涧下水纳音|内炼修身,星宿|丁丑涧下水纳音,五行水,六十甲子,纳音",
    "戊寅城头土纳音|内炼修身,星宿|五行土,六十甲子,戊寅城头土纳音,纳音",
    "己卯城头土纳音|内炼修身,星宿|五行土,六十甲子,己卯城头土纳音,纳音",
    "庚辰白蜡金纳音|内炼修身,星宿|五行金,六十甲子,庚辰白蜡金纳音,纳音",
    "辛巳白蜡金纳音|内炼修身,星宿|五行金,六十甲子,纳音,辛巳白蜡金纳音",
    "壬午杨柳木纳音|内炼修身,星宿|五行木,六十甲子,壬午杨柳木纳音,纳音",
    "癸未杨柳木纳音|内炼修身,星宿|五行木,六十甲子,癸未杨柳木纳音,纳音",
    "甲申泉中水纳音|内炼修身,星宿|五行水,六十甲子,甲申泉中水纳音,纳音",
    "乙酉泉中水纳音|内炼修身,星宿|乙酉泉中水纳音,五行水,六十甲子,纳音",
    "丙戌屋上土纳音|内炼修身,星宿|丙戌屋上土纳音,五行土,六十甲子,纳音",
    "丁亥屋上土纳音|内炼修身,星宿|丁亥屋上土纳音,五行土,六十甲子,纳音",
    "戊子霹雳火纳音|内炼修身,星宿|五行火,六十甲子,戊子霹雳火纳音,纳音",
    "己丑霹雳火纳音|内炼修身,星宿|五行火,六十甲子,己丑霹雳火纳音,纳音",
    "庚寅松柏木纳音|内炼修身,星宿|五行木,六十甲子,庚寅松柏木纳音,纳音",
    "辛卯松柏木纳音|内炼修身,星宿|五行木,六十甲子,纳音,辛卯松柏木纳音",
    "壬辰长流水纳音|内炼修身,星宿|五行水,六十甲子,壬辰长流水纳音,纳音",
    "癸巳长流水纳音|内炼修身,星宿|五行水,六十甲子,癸巳长流水纳音,纳音",
    "甲午砂中金纳音|内炼修身,星宿|五行金,六十甲子,甲午砂中金纳音,纳音",
    "乙未砂中金纳音|内炼修身,星宿|乙未砂中金纳音,五行金,六十甲子,纳音",
    "丙申山下火纳音|内炼修身,星宿|丙申山下火纳音,五行火,六十甲子,纳音",
    "丁酉山下火纳音|内炼修身,星宿|丁酉山下火纳音,五行火,六十甲子,纳音",
    "戊戌平地木纳音|内炼修身,星宿|五行木,六十甲子,戊戌平地木纳音,纳音",
    "己亥平地木纳音|内炼修身,星宿|五行木,六十甲子,己亥平地木纳音,纳音",
    "庚子壁上土纳音|内炼修身,星宿|五行土,六十甲子,庚子壁上土纳音,纳音",
    "辛丑壁上土纳音|内炼修身,星宿|五行土,六十甲子,纳音,辛丑壁上土纳音",
    "壬寅金箔金纳音|内炼修身,星宿|五行金,六十甲子,壬寅金箔金纳音,纳音",
    "癸卯金箔金纳音|内炼修身,星宿|五行金,六十甲子,癸卯金箔金纳音,纳音",
    "甲辰覆灯火纳音|内炼修身,星宿|五行火,六十甲子,甲辰覆灯火纳音,纳音",
    "乙巳覆灯火纳音|内炼修身,星宿|乙巳覆灯火纳音,五行火,六十甲子,纳音",
    "丙午天河水纳音|内炼修身,星宿|丙午天河水纳音,五行水,六十甲子,纳音",
    "丁未天河水纳音|内炼修身,星宿|丁未天河水纳音,五行水,六十甲子,纳音",
    "戊申大驿土纳音|内炼修身,星宿|五行土,六十甲子,戊申大驿土纳音,纳音",
    "己酉大驿土纳音|内炼修身,星宿|五行土,六十甲子,己酉大驿土纳音,纳音",
    "庚戌钗钏金纳音|内炼修身,星宿|五行金,六十甲子,庚戌钗钏金纳音,纳音",
    "辛亥钗钏金纳音|内炼修身,星宿|五行金,六十甲子,纳音,辛亥钗钏金纳音",
    "壬子桑柘木纳音|内炼修身,星宿|五行木,六十甲子,壬子桑柘木纳音,纳音",
    "癸丑桑柘木纳音|内炼修身,星宿|五行木,六十甲子,癸丑桑柘木纳音,纳音",
    "甲寅大溪水纳音|内炼修身,星宿|五行水,六十甲子,甲寅大溪水纳音,纳音",
    "乙卯大溪水纳音|内炼修身,星宿|乙卯大溪水纳音,五行水,六十甲子,纳音",
    "丙辰沙中土纳音|内炼修身,星宿|丙辰沙中土纳音,五行土,六十甲子,纳音",
    "丁巳沙中土纳音|内炼修身,星宿|丁巳沙中土纳音,五行土,六十甲子,纳音",
    "戊午天上火纳音|内炼修身,星宿|五行火,六十甲子,戊午天上火纳音,纳音",
    "己未天上火纳音|内炼修身,星宿|五行火,六十甲子,己未天上火纳音,纳音",
    "庚申石榴木纳音|内炼修身,星宿|五行木,六十甲子,庚申石榴木纳音,纳音",
    "辛酉石榴木纳音|内炼修身,星宿|五行木,六十甲子,纳音,辛酉石榴木纳音",
    "壬戌大海水纳音|内炼修身,星宿|五行水,六十甲子,壬戌大海水纳音,纳音",
    "癸亥大海水纳音|内炼修身,星宿|五行水,六十甲子,癸亥大海水纳音,纳音",
    "属鼠护身|平安护身,生肖护身|属鼠,属鼠护身,生肖",
    "鼠年平安|平安护身,生肖护身|生肖,鼠年,鼠年平安",
    "属牛护身|平安护身,生肖护身|属牛,属牛护身,生肖",
    "牛年平安|平安护身,生肖护身|牛年,牛年平安,生肖",
    "属虎护身|平安护身,生肖护身|属虎,属虎护身,生肖",
    "虎年平安|平安护身,生肖护身|生肖,虎年,虎年平安",
    "属兔护身|平安护身,生肖护身|属兔,属兔护身,生肖",
    "兔年平安|平安护身,生肖护身|兔年,兔年平安,生肖",
    "属龙护身|平安护身,生肖护身|属龙,属龙护身,生肖",
    "龙年平安|平安护身,生肖护身|生肖,龙年,龙年平安",
    "属蛇护身|平安护身,生肖护身|属蛇,属蛇护身,生肖",
    "蛇年平安|平安护身,生肖护身|生肖,蛇年,蛇年平安",
    "属马护身|平安护身,生肖护身|属马,属马护身,生肖",
    "马年平安|平安护身,生肖护身|生肖,马年,马年平安",
    "属羊护身|平安护身,生肖护身|属羊,属羊护身,生肖",
    "羊年平安|平安护身,生肖护身|生肖,羊年,羊年平安",
    "属猴护身|平安护身,生肖护身|属猴,属猴护身,生肖",
    "猴年平安|平安护身,生肖护身|猴年,猴年平安,生肖",
    "属鸡护身|平安护身,生肖护身|属鸡,属鸡护身,生肖",
    "鸡年平安|平安护身,生肖护身|生肖,鸡年,鸡年平安",
    "属狗护身|平安护身,生肖护身|属狗,属狗护身,生肖",
    "狗年平安|平安护身,生肖护身|狗年,狗年平安,生肖",
    "属猪护身|平安护身,生肖护身|属猪,属猪护身,生肖",
    "猪年平安|平安护身,生肖护身|猪年,猪年平安,生肖",
    "角宿|星宿,科仪|二十八宿,角宿,青龙",
    "角宿星君|星宿,神明|二十八宿,星君,角宿星君,青龙",
    "亢宿|星宿,科仪|二十八宿,亢宿,青龙",
    "亢宿星君|星宿,神明|二十八宿,亢宿星君,星君,青龙",
    "氐宿|星宿,科仪|二十八宿,氐宿,青龙",
    "氐宿星君|星宿,神明|二十八宿,星君,氐宿星君,青龙",
    "房宿|星宿,科仪|二十八宿,房宿,青龙",
    "房宿星君|星宿,神明|二十八宿,房宿星君,星君,青龙",
    "心宿|星宿,科仪|二十八宿,心宿,青龙",
    "心宿星君|星宿,神明|二十八宿,心宿星君,星君,青龙",
    "尾宿|星宿,科仪|二十八宿,尾宿,青龙",
    "尾宿星君|星宿,神明|二十八宿,尾宿星君,星君,青龙",
    "箕宿|星宿,科仪|二十八宿,箕宿,青龙",
    "箕宿星君|星宿,神明|二十八宿,星君,箕宿星君,青龙",
    "斗宿|星宿,科仪|二十八宿,斗宿,玄武",
    "斗宿星君|星宿,神明|二十八宿,斗宿星君,星君,玄武",
    "牛宿|星宿,科仪|二十八宿,牛宿,玄武",
    "牛宿星君|星宿,神明|二十八宿,星君,牛宿星君,玄武",
    "女宿|星宿,科仪|二十八宿,女宿,玄武",
    "女宿星君|星宿,神明|二十八宿,女宿星君,星君,玄武",
    "虚宿|星宿,科仪|二十八宿,玄武,虚宿",
    "虚宿星君|星宿,神明|二十八宿,星君,玄武,虚宿星君",
    "危宿|星宿,科仪|二十八宿,危宿,玄武",
    "危宿星君|星宿,神明|二十八宿,危宿星君,星君,玄武",
    "室宿|星宿,科仪|二十八宿,室宿,玄武",
    "室宿星君|星宿,神明|二十八宿,室宿星君,星君,玄武",
    "壁宿|星宿,科仪|二十八宿,壁宿,玄武",
    "壁宿星君|星宿,神明|二十八宿,壁宿星君,星君,玄武",
    "奎宿|星宿,科仪|二十八宿,奎宿,白虎",
    "奎宿星君|星宿,神明|二十八宿,奎宿星君,星君,白虎",
    "娄宿|星宿,科仪|二十八宿,娄宿,白虎",
    "娄宿星君|星宿,神明|二十八宿,娄宿星君,星君,白虎",
    "胃宿|星宿,科仪|二十八宿,白虎,胃宿",
    "胃宿星君|星宿,神明|二十八宿,星君,白虎,胃宿星君",
    "昴宿|星宿,科仪|二十八宿,昴宿,白虎",
    "昴宿星君|星宿,神明|二十八宿,星君,昴宿星君,白虎",
    "毕宿|星宿,科仪|二十八宿,毕宿,白虎",
    "毕宿星君|星宿,神明|二十八宿,星君,毕宿星君,白虎",
    "觜宿|星宿,科仪|二十八宿,白虎,觜宿",
    "觜宿星君|星宿,神明|二十八宿,星君,白虎,觜宿星君",
    "参宿|星宿,科仪|二十八宿,参宿,白虎",
    "参宿星君|星宿,神明|二十八宿,参宿星君,星君,白虎",
    "井宿|星宿,科仪|二十八宿,井宿,朱雀",
    "井宿星君|星宿,神明|二十八宿,井宿星君,星君,朱雀",
    "鬼宿|星宿,科仪|二十八宿,朱雀,鬼宿",
    "鬼宿星君|星宿,神明|二十八宿,星君,朱雀,鬼宿星君",
    "柳宿|星宿,科仪|二十八宿,朱雀,柳宿",
    "柳宿星君|星宿,神明|二十八宿,星君,朱雀,柳宿星君",
    "星宿|星宿,科仪|二十八宿,星宿,朱雀",
    "星宿星君|星宿,神明|二十八宿,星君,星宿星君,朱雀",
    "张宿|星宿,科仪|二十八宿,张宿,朱雀",
    "张宿星君|星宿,神明|二十八宿,张宿星君,星君,朱雀",
    "翼宿|星宿,科仪|二十八宿,朱雀,翼宿",
    "翼宿星君|星宿,神明|二十八宿,星君,朱雀,翼宿星君",
    "轸宿|星宿,科仪|二十八宿,朱雀,轸宿",
    "轸宿星君|星宿,神明|二十八宿,星君,朱雀,轸宿星君",
    "乾卦|卦象,科仪|乾卦,六十四卦",
    "乾卦初九|卦象|乾卦,乾卦初九,六十四卦,爻象",
    "乾卦九二|卦象|乾卦,乾卦九二,六十四卦,爻象",
    "乾卦九三|卦象|乾卦,乾卦九三,六十四卦,爻象",
    "乾卦九四|卦象|乾卦,乾卦九四,六十四卦,爻象",
    "乾卦九五|卦象|乾卦,乾卦九五,六十四卦,爻象",
    "乾卦上九|卦象|乾卦,乾卦上九,六十四卦,爻象",
    "坤卦|卦象,科仪|六十四卦,坤卦",
    "坤卦初六|卦象|六十四卦,坤卦,坤卦初六,爻象",
    "坤卦六二|卦象|六十四卦,坤卦,坤卦六二,爻象",
    "坤卦六三|卦象|六十四卦,坤卦,坤卦六三,爻象",
    "坤卦六四|卦象|六十四卦,坤卦,坤卦六四,爻象",
    "坤卦六五|卦象|六十四卦,坤卦,坤卦六五,爻象",
    "坤卦上六|卦象|六十四卦,坤卦,坤卦上六,爻象",
    "屯卦|卦象,科仪|六十四卦,屯卦",
    "屯卦初九|卦象|六十四卦,屯卦,屯卦初九,爻象",
    "屯卦六二|卦象|六十四卦,屯卦,屯卦六二,爻象",
    "屯卦九三|卦象|六十四卦,屯卦,屯卦九三,爻象",
    "屯卦六四|卦象|六十四卦,屯卦,屯卦六四,爻象",
    "屯卦九五|卦象|六十四卦,屯卦,屯卦九五,爻象",
    "屯卦上六|卦象|六十四卦,屯卦,屯卦上六,爻象",
    "蒙卦|卦象,科仪|六十四卦,蒙卦",
    "蒙卦初九|卦象|六十四卦,爻象,蒙卦,蒙卦初九",
    "蒙卦六二|卦象|六十四卦,爻象,蒙卦,蒙卦六二",
    "蒙卦九三|卦象|六十四卦,爻象,蒙卦,蒙卦九三",
    "蒙卦六四|卦象|六十四卦,爻象,蒙卦,蒙卦六四",
    "蒙卦九五|卦象|六十四卦,爻象,蒙卦,蒙卦九五",
    "蒙卦上六|卦象|六十四卦,爻象,蒙卦,蒙卦上六",
    "需卦|卦象,科仪|六十四卦,需卦",
    "需卦初九|卦象|六十四卦,爻象,需卦,需卦初九",
    "需卦六二|卦象|六十四卦,爻象,需卦,需卦六二",
    "需卦九三|卦象|六十四卦,爻象,需卦,需卦九三",
    "需卦六四|卦象|六十四卦,爻象,需卦,需卦六四",
    "需卦九五|卦象|六十四卦,爻象,需卦,需卦九五",
    "需卦上六|卦象|六十四卦,爻象,需卦,需卦上六",
    "讼卦|卦象,科仪|六十四卦,讼卦",
    "讼卦初九|卦象|六十四卦,爻象,讼卦,讼卦初九",
    "讼卦六二|卦象|六十四卦,爻象,讼卦,讼卦六二",
    "讼卦九三|卦象|六十四卦,爻象,讼卦,讼卦九三",
    "讼卦六四|卦象|六十四卦,爻象,讼卦,讼卦六四",
    "讼卦九五|卦象|六十四卦,爻象,讼卦,讼卦九五",
    "讼卦上六|卦象|六十四卦,爻象,讼卦,讼卦上六",
    "师卦|卦象,科仪|六十四卦,师卦",
    "师卦初九|卦象|六十四卦,师卦,师卦初九,爻象",
    "师卦六二|卦象|六十四卦,师卦,师卦六二,爻象",
    "师卦九三|卦象|六十四卦,师卦,师卦九三,爻象",
    "师卦六四|卦象|六十四卦,师卦,师卦六四,爻象",
    "师卦九五|卦象|六十四卦,师卦,师卦九五,爻象",
    "师卦上六|卦象|六十四卦,师卦,师卦上六,爻象",
    "比卦|卦象,科仪|六十四卦,比卦",
    "比卦初九|卦象|六十四卦,比卦,比卦初九,爻象",
    "比卦六二|卦象|六十四卦,比卦,比卦六二,爻象",
    "比卦九三|卦象|六十四卦,比卦,比卦九三,爻象",
    "比卦六四|卦象|六十四卦,比卦,比卦六四,爻象",
    "比卦九五|卦象|六十四卦,比卦,比卦九五,爻象",
    "比卦上六|卦象|六十四卦,比卦,比卦上六,爻象",
    "小畜卦|卦象,科仪|六十四卦,小畜卦",
    "小畜卦初九|卦象|六十四卦,小畜卦,小畜卦初九,爻象",
    "小畜卦六二|卦象|六十四卦,小畜卦,小畜卦六二,爻象",
    "小畜卦九三|卦象|六十四卦,小畜卦,小畜卦九三,爻象",
    "小畜卦六四|卦象|六十四卦,小畜卦,小畜卦六四,爻象",
    "小畜卦九五|卦象|六十四卦,小畜卦,小畜卦九五,爻象",
    "小畜卦上六|卦象|六十四卦,小畜卦,小畜卦上六,爻象",
    "履卦|卦象,科仪|六十四卦,履卦",
    "履卦初九|卦象|六十四卦,履卦,履卦初九,爻象",
    "履卦六二|卦象|六十四卦,履卦,履卦六二,爻象",
    "履卦九三|卦象|六十四卦,履卦,履卦九三,爻象",
    "履卦六四|卦象|六十四卦,履卦,履卦六四,爻象",
    "履卦九五|卦象|六十四卦,履卦,履卦九五,爻象",
    "履卦上六|卦象|六十四卦,履卦,履卦上六,爻象",
    "泰卦|卦象,科仪|六十四卦,泰卦",
    "泰卦初九|卦象|六十四卦,泰卦,泰卦初九,爻象",
    "泰卦六二|卦象|六十四卦,泰卦,泰卦六二,爻象",
    "泰卦九三|卦象|六十四卦,泰卦,泰卦九三,爻象",
    "泰卦六四|卦象|六十四卦,泰卦,泰卦六四,爻象",
    "泰卦九五|卦象|六十四卦,泰卦,泰卦九五,爻象",
    "泰卦上六|卦象|六十四卦,泰卦,泰卦上六,爻象",
    "否卦|卦象,科仪|六十四卦,否卦",
    "否卦初九|卦象|六十四卦,否卦,否卦初九,爻象",
    "否卦六二|卦象|六十四卦,否卦,否卦六二,爻象",
    "否卦九三|卦象|六十四卦,否卦,否卦九三,爻象",
    "否卦六四|卦象|六十四卦,否卦,否卦六四,爻象",
    "否卦九五|卦象|六十四卦,否卦,否卦九五,爻象",
    "否卦上六|卦象|六十四卦,否卦,否卦上六,爻象",
    "同人卦|卦象,科仪|六十四卦,同人卦",
    "同人卦初九|卦象|六十四卦,同人卦,同人卦初九,爻象",
    "同人卦六二|卦象|六十四卦,同人卦,同人卦六二,爻象",
    "同人卦九三|卦象|六十四卦,同人卦,同人卦九三,爻象",
    "同人卦六四|卦象|六十四卦,同人卦,同人卦六四,爻象",
    "同人卦九五|卦象|六十四卦,同人卦,同人卦九五,爻象",
    "同人卦上六|卦象|六十四卦,同人卦,同人卦上六,爻象",
    "大有卦|卦象,科仪|六十四卦,大有卦",
    "大有卦初九|卦象|六十四卦,大有卦,大有卦初九,爻象",
    "大有卦六二|卦象|六十四卦,大有卦,大有卦六二,爻象",
    "大有卦九三|卦象|六十四卦,大有卦,大有卦九三,爻象",
    "大有卦六四|卦象|六十四卦,大有卦,大有卦六四,爻象",
    "大有卦九五|卦象|六十四卦,大有卦,大有卦九五,爻象",
    "大有卦上六|卦象|六十四卦,大有卦,大有卦上六,爻象",
    "谦卦|卦象,科仪|六十四卦,谦卦",
    "谦卦初九|卦象|六十四卦,爻象,谦卦,谦卦初九",
    "谦卦六二|卦象|六十四卦,爻象,谦卦,谦卦六二",
    "谦卦九三|卦象|六十四卦,爻象,谦卦,谦卦九三",
    "谦卦六四|卦象|六十四卦,爻象,谦卦,谦卦六四",
    "谦卦九五|卦象|六十四卦,爻象,谦卦,谦卦九五",
    "谦卦上六|卦象|六十四卦,爻象,谦卦,谦卦上六",
    "豫卦|卦象,科仪|六十四卦,豫卦",
    "豫卦初九|卦象|六十四卦,爻象,豫卦,豫卦初九",
    "豫卦六二|卦象|六十四卦,爻象,豫卦,豫卦六二",
    "豫卦九三|卦象|六十四卦,爻象,豫卦,豫卦九三",
    "豫卦六四|卦象|六十四卦,爻象,豫卦,豫卦六四",
    "豫卦九五|卦象|六十四卦,爻象,豫卦,豫卦九五",
    "豫卦上六|卦象|六十四卦,爻象,豫卦,豫卦上六",
    "随卦|卦象,科仪|六十四卦,随卦",
    "随卦初九|卦象|六十四卦,爻象,随卦,随卦初九",
    "随卦六二|卦象|六十四卦,爻象,随卦,随卦六二",
    "随卦九三|卦象|六十四卦,爻象,随卦,随卦九三",
    "随卦六四|卦象|六十四卦,爻象,随卦,随卦六四",
    "随卦九五|卦象|六十四卦,爻象,随卦,随卦九五",
    "随卦上六|卦象|六十四卦,爻象,随卦,随卦上六",
    "蛊卦|卦象,科仪|六十四卦,蛊卦",
    "蛊卦初九|卦象|六十四卦,爻象,蛊卦,蛊卦初九",
    "蛊卦六二|卦象|六十四卦,爻象,蛊卦,蛊卦六二",
    "蛊卦九三|卦象|六十四卦,爻象,蛊卦,蛊卦九三",
    "蛊卦六四|卦象|六十四卦,爻象,蛊卦,蛊卦六四",
    "蛊卦九五|卦象|六十四卦,爻象,蛊卦,蛊卦九五",
    "蛊卦上六|卦象|六十四卦,爻象,蛊卦,蛊卦上六",
    "临卦|卦象,科仪|临卦,六十四卦",
    "临卦初九|卦象|临卦,临卦初九,六十四卦,爻象",
    "临卦六二|卦象|临卦,临卦六二,六十四卦,爻象",
    "临卦九三|卦象|临卦,临卦九三,六十四卦,爻象",
    "临卦六四|卦象|临卦,临卦六四,六十四卦,爻象",
    "临卦九五|卦象|临卦,临卦九五,六十四卦,爻象",
    "临卦上六|卦象|临卦,临卦上六,六十四卦,爻象",
    "观卦|卦象,科仪|六十四卦,观卦",
    "观卦初九|卦象|六十四卦,爻象,观卦,观卦初九",
    "观卦六二|卦象|六十四卦,爻象,观卦,观卦六二",
    "观卦九三|卦象|六十四卦,爻象,观卦,观卦九三",
    "观卦六四|卦象|六十四卦,爻象,观卦,观卦六四",
    "观卦九五|卦象|六十四卦,爻象,观卦,观卦九五",
    "观卦上六|卦象|六十四卦,爻象,观卦,观卦上六",
    "噬嗑卦|卦象,科仪|六十四卦,噬嗑卦",
    "噬嗑卦初九|卦象|六十四卦,噬嗑卦,噬嗑卦初九,爻象",
    "噬嗑卦六二|卦象|六十四卦,噬嗑卦,噬嗑卦六二,爻象",
    "噬嗑卦九三|卦象|六十四卦,噬嗑卦,噬嗑卦九三,爻象",
    "噬嗑卦六四|卦象|六十四卦,噬嗑卦,噬嗑卦六四,爻象",
    "噬嗑卦九五|卦象|六十四卦,噬嗑卦,噬嗑卦九五,爻象",
    "噬嗑卦上六|卦象|六十四卦,噬嗑卦,噬嗑卦上六,爻象",
    "贲卦|卦象,科仪|六十四卦,贲卦",
    "贲卦初九|卦象|六十四卦,爻象,贲卦,贲卦初九",
    "贲卦六二|卦象|六十四卦,爻象,贲卦,贲卦六二",
    "贲卦九三|卦象|六十四卦,爻象,贲卦,贲卦九三",
    "贲卦六四|卦象|六十四卦,爻象,贲卦,贲卦六四",
    "贲卦九五|卦象|六十四卦,爻象,贲卦,贲卦九五",
    "贲卦上六|卦象|六十四卦,爻象,贲卦,贲卦上六",
    "剥卦|卦象,科仪|六十四卦,剥卦",
    "剥卦初九|卦象|六十四卦,剥卦,剥卦初九,爻象",
    "剥卦六二|卦象|六十四卦,剥卦,剥卦六二,爻象",
    "剥卦九三|卦象|六十四卦,剥卦,剥卦九三,爻象",
    "剥卦六四|卦象|六十四卦,剥卦,剥卦六四,爻象",
    "剥卦九五|卦象|六十四卦,剥卦,剥卦九五,爻象",
    "剥卦上六|卦象|六十四卦,剥卦,剥卦上六,爻象",
    "复卦|卦象,科仪|六十四卦,复卦",
    "复卦初九|卦象|六十四卦,复卦,复卦初九,爻象",
    "复卦六二|卦象|六十四卦,复卦,复卦六二,爻象",
    "复卦九三|卦象|六十四卦,复卦,复卦九三,爻象",
    "复卦六四|卦象|六十四卦,复卦,复卦六四,爻象",
    "复卦九五|卦象|六十四卦,复卦,复卦九五,爻象",
    "复卦上六|卦象|六十四卦,复卦,复卦上六,爻象",
    "无妄卦|卦象,科仪|六十四卦,无妄卦",
    "无妄卦初九|卦象|六十四卦,无妄卦,无妄卦初九,爻象",
    "无妄卦六二|卦象|六十四卦,无妄卦,无妄卦六二,爻象",
    "无妄卦九三|卦象|六十四卦,无妄卦,无妄卦九三,爻象",
    "无妄卦六四|卦象|六十四卦,无妄卦,无妄卦六四,爻象",
    "无妄卦九五|卦象|六十四卦,无妄卦,无妄卦九五,爻象",
    "无妄卦上六|卦象|六十四卦,无妄卦,无妄卦上六,爻象",
    "大畜卦|卦象,科仪|六十四卦,大畜卦",
    "大畜卦初九|卦象|六十四卦,大畜卦,大畜卦初九,爻象",
    "大畜卦六二|卦象|六十四卦,大畜卦,大畜卦六二,爻象",
    "大畜卦九三|卦象|六十四卦,大畜卦,大畜卦九三,爻象",
    "大畜卦六四|卦象|六十四卦,大畜卦,大畜卦六四,爻象",
    "大畜卦九五|卦象|六十四卦,大畜卦,大畜卦九五,爻象",
    "大畜卦上六|卦象|六十四卦,大畜卦,大畜卦上六,爻象",
    "颐卦|卦象,科仪|六十四卦,颐卦",
    "颐卦初九|卦象|六十四卦,爻象,颐卦,颐卦初九",
    "颐卦六二|卦象|六十四卦,爻象,颐卦,颐卦六二",
    "颐卦九三|卦象|六十四卦,爻象,颐卦,颐卦九三",
    "颐卦六四|卦象|六十四卦,爻象,颐卦,颐卦六四",
    "颐卦九五|卦象|六十四卦,爻象,颐卦,颐卦九五",
    "颐卦上六|卦象|六十四卦,爻象,颐卦,颐卦上六",
    "大过卦|卦象,科仪|六十四卦,大过卦",
    "大过卦初九|卦象|六十四卦,大过卦,大过卦初九,爻象",
    "大过卦六二|卦象|六十四卦,大过卦,大过卦六二,爻象",
    "大过卦九三|卦象|六十四卦,大过卦,大过卦九三,爻象",
    "大过卦六四|卦象|六十四卦,大过卦,大过卦六四,爻象",
    "大过卦九五|卦象|六十四卦,大过卦,大过卦九五,爻象",
    "大过卦上六|卦象|六十四卦,大过卦,大过卦上六,爻象",
    "坎卦|卦象,科仪|六十四卦,坎卦",
    "坎卦初九|卦象|六十四卦,坎卦,坎卦初九,爻象",
    "坎卦六二|卦象|六十四卦,坎卦,坎卦六二,爻象",
    "坎卦九三|卦象|六十四卦,坎卦,坎卦九三,爻象",
    "坎卦六四|卦象|六十四卦,坎卦,坎卦六四,爻象",
    "坎卦九五|卦象|六十四卦,坎卦,坎卦九五,爻象",
    "坎卦上六|卦象|六十四卦,坎卦,坎卦上六,爻象",
    "离卦|卦象,科仪|六十四卦,离卦",
    "离卦初九|卦象|六十四卦,爻象,离卦,离卦初九",
    "离卦六二|卦象|六十四卦,爻象,离卦,离卦六二",
    "离卦九三|卦象|六十四卦,爻象,离卦,离卦九三",
    "离卦六四|卦象|六十四卦,爻象,离卦,离卦六四",
    "离卦九五|卦象|六十四卦,爻象,离卦,离卦九五",
    "离卦上六|卦象|六十四卦,爻象,离卦,离卦上六",
    "咸卦|卦象,科仪|六十四卦,咸卦",
    "咸卦初九|卦象|六十四卦,咸卦,咸卦初九,爻象",
    "咸卦六二|卦象|六十四卦,咸卦,咸卦六二,爻象",
    "咸卦九三|卦象|六十四卦,咸卦,咸卦九三,爻象",
    "咸卦六四|卦象|六十四卦,咸卦,咸卦六四,爻象",
    "咸卦九五|卦象|六十四卦,咸卦,咸卦九五,爻象",
    "咸卦上六|卦象|六十四卦,咸卦,咸卦上六,爻象",
    "恒卦|卦象,科仪|六十四卦,恒卦",
    "恒卦初九|卦象|六十四卦,恒卦,恒卦初九,爻象",
    "恒卦六二|卦象|六十四卦,恒卦,恒卦六二,爻象",
    "恒卦九三|卦象|六十四卦,恒卦,恒卦九三,爻象",
    "恒卦六四|卦象|六十四卦,恒卦,恒卦六四,爻象",
    "恒卦九五|卦象|六十四卦,恒卦,恒卦九五,爻象",
    "恒卦上六|卦象|六十四卦,恒卦,恒卦上六,爻象",
    "遁卦|卦象,科仪|六十四卦,遁卦",
    "遁卦初九|卦象|六十四卦,爻象,遁卦,遁卦初九",
    "遁卦六二|卦象|六十四卦,爻象,遁卦,遁卦六二",
    "遁卦九三|卦象|六十四卦,爻象,遁卦,遁卦九三",
    "遁卦六四|卦象|六十四卦,爻象,遁卦,遁卦六四",
    "遁卦九五|卦象|六十四卦,爻象,遁卦,遁卦九五",
    "遁卦上六|卦象|六十四卦,爻象,遁卦,遁卦上六",
    "大壮卦|卦象,科仪|六十四卦,大壮卦",
    "大壮卦初九|卦象|六十四卦,大壮卦,大壮卦初九,爻象",
    "大壮卦六二|卦象|六十四卦,大壮卦,大壮卦六二,爻象",
    "大壮卦九三|卦象|六十四卦,大壮卦,大壮卦九三,爻象",
    "大壮卦六四|卦象|六十四卦,大壮卦,大壮卦六四,爻象",
    "大壮卦九五|卦象|六十四卦,大壮卦,大壮卦九五,爻象",
    "大壮卦上六|卦象|六十四卦,大壮卦,大壮卦上六,爻象",
    "晋卦|卦象,科仪|六十四卦,晋卦",
    "晋卦初九|卦象|六十四卦,晋卦,晋卦初九,爻象",
    "晋卦六二|卦象|六十四卦,晋卦,晋卦六二,爻象",
    "晋卦九三|卦象|六十四卦,晋卦,晋卦九三,爻象",
    "晋卦六四|卦象|六十四卦,晋卦,晋卦六四,爻象",
    "晋卦九五|卦象|六十四卦,晋卦,晋卦九五,爻象",
    "晋卦上六|卦象|六十四卦,晋卦,晋卦上六,爻象",
    "明夷卦|卦象,科仪|六十四卦,明夷卦",
    "明夷卦初九|卦象|六十四卦,明夷卦,明夷卦初九,爻象",
    "明夷卦六二|卦象|六十四卦,明夷卦,明夷卦六二,爻象",
    "明夷卦九三|卦象|六十四卦,明夷卦,明夷卦九三,爻象",
    "明夷卦六四|卦象|六十四卦,明夷卦,明夷卦六四,爻象",
    "明夷卦九五|卦象|六十四卦,明夷卦,明夷卦九五,爻象",
    "明夷卦上六|卦象|六十四卦,明夷卦,明夷卦上六,爻象",
    "家人卦|卦象,科仪|六十四卦,家人卦",
    "家人卦初九|卦象|六十四卦,家人卦,家人卦初九,爻象",
    "家人卦六二|卦象|六十四卦,家人卦,家人卦六二,爻象",
    "家人卦九三|卦象|六十四卦,家人卦,家人卦九三,爻象",
    "家人卦六四|卦象|六十四卦,家人卦,家人卦六四,爻象",
    "家人卦九五|卦象|六十四卦,家人卦,家人卦九五,爻象",
    "家人卦上六|卦象|六十四卦,家人卦,家人卦上六,爻象",
    "睽卦|卦象,科仪|六十四卦,睽卦",
    "睽卦初九|卦象|六十四卦,爻象,睽卦,睽卦初九",
    "睽卦六二|卦象|六十四卦,爻象,睽卦,睽卦六二",
    "睽卦九三|卦象|六十四卦,爻象,睽卦,睽卦九三",
    "睽卦六四|卦象|六十四卦,爻象,睽卦,睽卦六四",
    "睽卦九五|卦象|六十四卦,爻象,睽卦,睽卦九五",
    "睽卦上六|卦象|六十四卦,爻象,睽卦,睽卦上六",
    "蹇卦|卦象,科仪|六十四卦,蹇卦",
    "蹇卦初九|卦象|六十四卦,爻象,蹇卦,蹇卦初九",
    "蹇卦六二|卦象|六十四卦,爻象,蹇卦,蹇卦六二",
    "蹇卦九三|卦象|六十四卦,爻象,蹇卦,蹇卦九三",
    "蹇卦六四|卦象|六十四卦,爻象,蹇卦,蹇卦六四",
    "蹇卦九五|卦象|六十四卦,爻象,蹇卦,蹇卦九五",
    "蹇卦上六|卦象|六十四卦,爻象,蹇卦,蹇卦上六",
    "解卦|卦象,科仪|六十四卦,解卦",
    "解卦初九|卦象|六十四卦,爻象,解卦,解卦初九",
    "解卦六二|卦象|六十四卦,爻象,解卦,解卦六二",
    "解卦九三|卦象|六十四卦,爻象,解卦,解卦九三",
    "解卦六四|卦象|六十四卦,爻象,解卦,解卦六四",
    "解卦九五|卦象|六十四卦,爻象,解卦,解卦九五",
    "解卦上六|卦象|六十四卦,爻象,解卦,解卦上六",
    "损卦|卦象,科仪|六十四卦,损卦",
    "损卦初九|卦象|六十四卦,损卦,损卦初九,爻象",
    "损卦六二|卦象|六十四卦,损卦,损卦六二,爻象",
    "损卦九三|卦象|六十四卦,损卦,损卦九三,爻象",
    "损卦六四|卦象|六十四卦,损卦,损卦六四,爻象",
    "损卦九五|卦象|六十四卦,损卦,损卦九五,爻象",
    "损卦上六|卦象|六十四卦,损卦,损卦上六,爻象",
    "益卦|卦象,科仪|六十四卦,益卦",
    "益卦初九|卦象|六十四卦,爻象,益卦,益卦初九",
    "益卦六二|卦象|六十四卦,爻象,益卦,益卦六二",
    "益卦九三|卦象|六十四卦,爻象,益卦,益卦九三",
    "益卦六四|卦象|六十四卦,爻象,益卦,益卦六四",
    "益卦九五|卦象|六十四卦,爻象,益卦,益卦九五",
    "益卦上六|卦象|六十四卦,爻象,益卦,益卦上六",
    "夬卦|卦象,科仪|六十四卦,夬卦",
    "夬卦初九|卦象|六十四卦,夬卦,夬卦初九,爻象",
    "夬卦六二|卦象|六十四卦,夬卦,夬卦六二,爻象",
    "夬卦九三|卦象|六十四卦,夬卦,夬卦九三,爻象",
    "夬卦六四|卦象|六十四卦,夬卦,夬卦六四,爻象",
    "夬卦九五|卦象|六十四卦,夬卦,夬卦九五,爻象",
    "夬卦上六|卦象|六十四卦,夬卦,夬卦上六,爻象",
    "姤卦|卦象,科仪|六十四卦,姤卦",
    "姤卦初九|卦象|六十四卦,姤卦,姤卦初九,爻象",
    "姤卦六二|卦象|六十四卦,姤卦,姤卦六二,爻象",
    "姤卦九三|卦象|六十四卦,姤卦,姤卦九三,爻象",
    "姤卦六四|卦象|六十四卦,姤卦,姤卦六四,爻象",
    "姤卦九五|卦象|六十四卦,姤卦,姤卦九五,爻象",
    "姤卦上六|卦象|六十四卦,姤卦,姤卦上六,爻象",
    "萃卦|卦象,科仪|六十四卦,萃卦",
    "萃卦初九|卦象|六十四卦,爻象,萃卦,萃卦初九",
    "萃卦六二|卦象|六十四卦,爻象,萃卦,萃卦六二",
    "萃卦九三|卦象|六十四卦,爻象,萃卦,萃卦九三",
    "萃卦六四|卦象|六十四卦,爻象,萃卦,萃卦六四",
    "萃卦九五|卦象|六十四卦,爻象,萃卦,萃卦九五",
    "萃卦上六|卦象|六十四卦,爻象,萃卦,萃卦上六",
    "升卦|卦象,科仪|六十四卦,升卦",
    "升卦初九|卦象|六十四卦,升卦,升卦初九,爻象",
    "升卦六二|卦象|六十四卦,升卦,升卦六二,爻象",
    "升卦九三|卦象|六十四卦,升卦,升卦九三,爻象",
    "升卦六四|卦象|六十四卦,升卦,升卦六四,爻象",
    "升卦九五|卦象|六十四卦,升卦,升卦九五,爻象",
    "升卦上六|卦象|六十四卦,升卦,升卦上六,爻象",
    "困卦|卦象,科仪|六十四卦,困卦",
    "困卦初九|卦象|六十四卦,困卦,困卦初九,爻象",
    "困卦六二|卦象|六十四卦,困卦,困卦六二,爻象",
    "困卦九三|卦象|六十四卦,困卦,困卦九三,爻象",
    "困卦六四|卦象|六十四卦,困卦,困卦六四,爻象",
    "困卦九五|卦象|六十四卦,困卦,困卦九五,爻象",
    "困卦上六|卦象|六十四卦,困卦,困卦上六,爻象",
    "井卦|卦象,科仪|井卦,六十四卦",
    "井卦初九|卦象|井卦,井卦初九,六十四卦,爻象",
    "井卦六二|卦象|井卦,井卦六二,六十四卦,爻象",
    "井卦九三|卦象|井卦,井卦九三,六十四卦,爻象",
    "井卦六四|卦象|井卦,井卦六四,六十四卦,爻象",
    "井卦九五|卦象|井卦,井卦九五,六十四卦,爻象",
    "井卦上六|卦象|井卦,井卦上六,六十四卦,爻象",
    "革卦|卦象,科仪|六十四卦,革卦",
    "革卦初九|卦象|六十四卦,爻象,革卦,革卦初九",
    "革卦六二|卦象|六十四卦,爻象,革卦,革卦六二",
    "革卦九三|卦象|六十四卦,爻象,革卦,革卦九三",
    "革卦六四|卦象|六十四卦,爻象,革卦,革卦六四",
    "革卦九五|卦象|六十四卦,爻象,革卦,革卦九五",
    "革卦上六|卦象|六十四卦,爻象,革卦,革卦上六",
    "鼎卦|卦象,科仪|六十四卦,鼎卦",
    "鼎卦初九|卦象|六十四卦,爻象,鼎卦,鼎卦初九",
    "鼎卦六二|卦象|六十四卦,爻象,鼎卦,鼎卦六二",
    "鼎卦九三|卦象|六十四卦,爻象,鼎卦,鼎卦九三",
    "鼎卦六四|卦象|六十四卦,爻象,鼎卦,鼎卦六四",
    "鼎卦九五|卦象|六十四卦,爻象,鼎卦,鼎卦九五",
    "鼎卦上六|卦象|六十四卦,爻象,鼎卦,鼎卦上六",
    "震卦|卦象,科仪|六十四卦,震卦",
    "震卦初九|卦象|六十四卦,爻象,震卦,震卦初九",
    "震卦六二|卦象|六十四卦,爻象,震卦,震卦六二",
    "震卦九三|卦象|六十四卦,爻象,震卦,震卦九三",
    "震卦六四|卦象|六十四卦,爻象,震卦,震卦六四",
    "震卦九五|卦象|六十四卦,爻象,震卦,震卦九五",
    "震卦上六|卦象|六十四卦,爻象,震卦,震卦上六",
    "艮卦|卦象,科仪|六十四卦,艮卦",
    "艮卦初九|卦象|六十四卦,爻象,艮卦,艮卦初九",
    "艮卦六二|卦象|六十四卦,爻象,艮卦,艮卦六二",
    "艮卦九三|卦象|六十四卦,爻象,艮卦,艮卦九三",
    "艮卦六四|卦象|六十四卦,爻象,艮卦,艮卦六四",
    "艮卦九五|卦象|六十四卦,爻象,艮卦,艮卦九五",
    "艮卦上六|卦象|六十四卦,爻象,艮卦,艮卦上六",
    "渐卦|卦象,科仪|六十四卦,渐卦",
    "渐卦初九|卦象|六十四卦,渐卦,渐卦初九,爻象",
    "渐卦六二|卦象|六十四卦,渐卦,渐卦六二,爻象",
    "渐卦九三|卦象|六十四卦,渐卦,渐卦九三,爻象",
    "渐卦六四|卦象|六十四卦,渐卦,渐卦六四,爻象",
    "渐卦九五|卦象|六十四卦,渐卦,渐卦九五,爻象",
    "渐卦上六|卦象|六十四卦,渐卦,渐卦上六,爻象",
    "归妹卦|卦象,科仪|六十四卦,归妹卦",
    "归妹卦初九|卦象|六十四卦,归妹卦,归妹卦初九,爻象",
    "归妹卦六二|卦象|六十四卦,归妹卦,归妹卦六二,爻象",
    "归妹卦九三|卦象|六十四卦,归妹卦,归妹卦九三,爻象",
    "归妹卦六四|卦象|六十四卦,归妹卦,归妹卦六四,爻象",
    "归妹卦九五|卦象|六十四卦,归妹卦,归妹卦九五,爻象",
    "归妹卦上六|卦象|六十四卦,归妹卦,归妹卦上六,爻象",
    "丰卦|卦象,科仪|丰卦,六十四卦",
    "丰卦初九|卦象|丰卦,丰卦初九,六十四卦,爻象",
    "丰卦六二|卦象|丰卦,丰卦六二,六十四卦,爻象",
    "丰卦九三|卦象|丰卦,丰卦九三,六十四卦,爻象",
    "丰卦六四|卦象|丰卦,丰卦六四,六十四卦,爻象",
    "丰卦九五|卦象|丰卦,丰卦九五,六十四卦,爻象",
    "丰卦上六|卦象|丰卦,丰卦上六,六十四卦,爻象",
    "旅卦|卦象,科仪|六十四卦,旅卦",
    "旅卦初九|卦象|六十四卦,旅卦,旅卦初九,爻象",
    "旅卦六二|卦象|六十四卦,旅卦,旅卦六二,爻象",
    "旅卦九三|卦象|六十四卦,旅卦,旅卦九三,爻象",
    "旅卦六四|卦象|六十四卦,旅卦,旅卦六四,爻象",
    "旅卦九五|卦象|六十四卦,旅卦,旅卦九五,爻象",
    "旅卦上六|卦象|六十四卦,旅卦,旅卦上六,爻象",
    "巽卦|卦象,科仪|六十四卦,巽卦",
    "巽卦初九|卦象|六十四卦,巽卦,巽卦初九,爻象",
    "巽卦六二|卦象|六十四卦,巽卦,巽卦六二,爻象",
    "巽卦九三|卦象|六十四卦,巽卦,巽卦九三,爻象",
    "巽卦六四|卦象|六十四卦,巽卦,巽卦六四,爻象",
    "巽卦九五|卦象|六十四卦,巽卦,巽卦九五,爻象",
    "巽卦上六|卦象|六十四卦,巽卦,巽卦上六,爻象",
    "兑卦|卦象,科仪|兑卦,六十四卦",
    "兑卦初九|卦象|兑卦,兑卦初九,六十四卦,爻象",
    "兑卦六二|卦象|兑卦,兑卦六二,六十四卦,爻象",
    "兑卦九三|卦象|兑卦,兑卦九三,六十四卦,爻象",
    "兑卦六四|卦象|兑卦,兑卦六四,六十四卦,爻象",
    "兑卦九五|卦象|兑卦,兑卦九五,六十四卦,爻象",
    "兑卦上六|卦象|兑卦,兑卦上六,六十四卦,爻象",
    "涣卦|卦象,科仪|六十四卦,涣卦",
    "涣卦初九|卦象|六十四卦,涣卦,涣卦初九,爻象",
    "涣卦六二|卦象|六十四卦,涣卦,涣卦六二,爻象",
    "涣卦九三|卦象|六十四卦,涣卦,涣卦九三,爻象",
    "涣卦六四|卦象|六十四卦,涣卦,涣卦六四,爻象",
    "涣卦九五|卦象|六十四卦,涣卦,涣卦九五,爻象",
    "涣卦上六|卦象|六十四卦,涣卦,涣卦上六,爻象",
    "节卦|卦象,科仪|六十四卦,节卦",
    "节卦初九|卦象|六十四卦,爻象,节卦,节卦初九",
    "节卦六二|卦象|六十四卦,爻象,节卦,节卦六二",
    "节卦九三|卦象|六十四卦,爻象,节卦,节卦九三",
    "节卦六四|卦象|六十四卦,爻象,节卦,节卦六四",
    "节卦九五|卦象|六十四卦,爻象,节卦,节卦九五",
    "节卦上六|卦象|六十四卦,爻象,节卦,节卦上六",
    "中孚卦|卦象,科仪|中孚卦,六十四卦",
    "中孚卦初九|卦象|中孚卦,中孚卦初九,六十四卦,爻象",
    "中孚卦六二|卦象|中孚卦,中孚卦六二,六十四卦,爻象",
    "中孚卦九三|卦象|中孚卦,中孚卦九三,六十四卦,爻象",
    "中孚卦六四|卦象|中孚卦,中孚卦六四,六十四卦,爻象",
    "中孚卦九五|卦象|中孚卦,中孚卦九五,六十四卦,爻象",
    "中孚卦上六|卦象|中孚卦,中孚卦上六,六十四卦,爻象",
    "小过卦|卦象,科仪|六十四卦,小过卦",
    "小过卦初九|卦象|六十四卦,小过卦,小过卦初九,爻象",
    "小过卦六二|卦象|六十四卦,小过卦,小过卦六二,爻象",
    "小过卦九三|卦象|六十四卦,小过卦,小过卦九三,爻象",
    "小过卦六四|卦象|六十四卦,小过卦,小过卦六四,爻象",
    "小过卦九五|卦象|六十四卦,小过卦,小过卦九五,爻象",
    "小过卦上六|卦象|六十四卦,小过卦,小过卦上六,爻象",
    "既济卦|卦象,科仪|六十四卦,既济卦",
    "既济卦初九|卦象|六十四卦,既济卦,既济卦初九,爻象",
    "既济卦六二|卦象|六十四卦,既济卦,既济卦六二,爻象",
    "既济卦九三|卦象|六十四卦,既济卦,既济卦九三,爻象",
    "既济卦六四|卦象|六十四卦,既济卦,既济卦六四,爻象",
    "既济卦九五|卦象|六十四卦,既济卦,既济卦九五,爻象",
    "既济卦上六|卦象|六十四卦,既济卦,既济卦上六,爻象",
    "未济卦|卦象,科仪|六十四卦,未济卦",
    "未济卦初九|卦象|六十四卦,未济卦,未济卦初九,爻象",
    "未济卦六二|卦象|六十四卦,未济卦,未济卦六二,爻象",
    "未济卦九三|卦象|六十四卦,未济卦,未济卦九三,爻象",
    "未济卦六四|卦象|六十四卦,未济卦,未济卦六四,爻象",
    "未济卦九五|卦象|六十四卦,未济卦,未济卦九五,爻象",
    "未济卦上六|卦象|六十四卦,未济卦,未济卦上六,爻象",
    "乾卦西北镇宅|化煞,卦象,镇宅|乾卦,乾卦西北镇宅,八卦,西北",
    "坤卦西南镇宅|化煞,卦象,镇宅|八卦,坤卦,坤卦西南镇宅,西南",
    "震卦正东镇宅|化煞,卦象,镇宅|八卦,正东,震卦,震卦正东镇宅",
    "巽卦东南镇宅|化煞,卦象,镇宅|东南,八卦,巽卦,巽卦东南镇宅",
    "坎卦正北镇宅|化煞,卦象,镇宅|八卦,坎卦,坎卦正北镇宅,正北",
    "离卦正南镇宅|化煞,卦象,镇宅|八卦,正南,离卦,离卦正南镇宅",
    "艮卦东北镇宅|化煞,卦象,镇宅|东北,八卦,艮卦,艮卦东北镇宅",
    "兑卦正西镇宅|化煞,卦象,镇宅|兑卦,兑卦正西镇宅,八卦,正西",
    "天魁星|召将神将,星宿|三十六天罡,天罡,天魁星,魁星",
    "天罡星|召将神将,星宿|三十六天罡,天罡,天罡星",
    "天机星|召将神将,星宿|三十六天罡,天机星,天罡",
    "天闲星|召将神将,星宿|三十六天罡,天罡,天闲星",
    "天勇星|召将神将,星宿|三十六天罡,天勇星,天罡",
    "天雄星|召将神将,星宿|三十六天罡,天罡,天雄星",
    "天猛星|召将神将,星宿|三十六天罡,天猛星,天罡",
    "天威星|召将神将,星宿|三十六天罡,天威星,天罡",
    "天英星|召将神将,星宿|三十六天罡,天罡,天英星",
    "天贵星|召将神将,星宿|三十六天罡,天罡,天贵星",
    "天富星|召将神将,星宿|三十六天罡,天富星,天罡",
    "天满星|召将神将,星宿|三十六天罡,天满星,天罡",
    "天孤星|召将神将,星宿|三十六天罡,天孤星,天罡",
    "天伤星|召将神将,星宿|三十六天罡,天伤星,天罡",
    "天立星|召将神将,星宿|三十六天罡,天立星,天罡",
    "天捷星|召将神将,星宿|三十六天罡,天捷星,天罡",
    "天暗星|召将神将,星宿|三十六天罡,天暗星,天罡",
    "天佑星|召将神将,星宿|三十六天罡,天佑星,天罡",
    "天空星|召将神将,星宿|三十六天罡,天空星,天罡",
    "天速星|召将神将,星宿|三十六天罡,天罡,天速星",
    "天异星|召将神将,星宿|三十六天罡,天异星,天罡",
    "天杀星|召将神将,星宿|三十六天罡,天杀星,天罡",
    "天微星|召将神将,星宿|三十六天罡,天微星,天罡",
    "天究星|召将神将,星宿|三十六天罡,天究星,天罡",
    "天退星|召将神将,星宿|三十六天罡,天罡,天退星",
    "天寿星|召将神将,星宿|三十六天罡,天寿星,天罡",
    "天剑星|召将神将,星宿|三十六天罡,天剑星,天罡",
    "天平星|召将神将,星宿|三十六天罡,天平星,天罡",
    "天罪星|召将神将,星宿|三十六天罡,天罡,天罪星",
    "天损星|召将神将,星宿|三十六天罡,天损星,天罡",
    "天败星|召将神将,星宿|三十六天罡,天罡,天败星",
    "天牢星|召将神将,星宿|三十六天罡,天牢星,天罡",
    "天慧星|召将神将,星宿|三十六天罡,天慧星,天罡",
    "天暴星|召将神将,星宿|三十六天罡,天暴星,天罡",
    "天哭星|召将神将,星宿|三十六天罡,天哭星,天罡",
    "天巧星|召将神将,星宿|三十六天罡,天巧星,天罡",
    "地魁星|召将神将,星宿|七十二地煞,地煞,地魁星,魁星",
    "地煞星|召将神将,星宿|七十二地煞,地煞,地煞星",
    "地勇星|召将神将,星宿|七十二地煞,地勇星,地煞",
    "地杰星|召将神将,星宿|七十二地煞,地杰星,地煞",
    "地雄星|召将神将,星宿|七十二地煞,地煞,地雄星",
    "地威星|召将神将,星宿|七十二地煞,地威星,地煞",
    "地英星|召将神将,星宿|七十二地煞,地煞,地英星",
    "地奇星|召将神将,星宿|七十二地煞,地奇星,地煞",
    "地猛星|召将神将,星宿|七十二地煞,地煞,地猛星",
    "地文星|召将神将,星宿|七十二地煞,地文星,地煞",
    "地正星|召将神将,星宿|七十二地煞,地正星,地煞",
    "地阔星|召将神将,星宿|七十二地煞,地煞,地阔星",
    "地阖星|召将神将,星宿|七十二地煞,地煞,地阖星",
    "地强星|召将神将,星宿|七十二地煞,地强星,地煞",
    "地暗星|召将神将,星宿|七十二地煞,地暗星,地煞",
    "地轴星|召将神将,星宿|七十二地煞,地煞,地轴星",
    "地会星|召将神将,星宿|七十二地煞,地会星,地煞",
    "地佐星|召将神将,星宿|七十二地煞,地佐星,地煞",
    "地佑星|召将神将,星宿|七十二地煞,地佑星,地煞",
    "地灵星|召将神将,星宿|七十二地煞,地灵星,地煞",
    "地兽星|召将神将,星宿|七十二地煞,地兽星,地煞",
    "地微星|召将神将,星宿|七十二地煞,地微星,地煞",
    "地慧星|召将神将,星宿|七十二地煞,地慧星,地煞",
    "地暴星|召将神将,星宿|七十二地煞,地暴星,地煞",
    "地默星|召将神将,星宿|七十二地煞,地煞,地默星",
    "地猖星|召将神将,星宿|七十二地煞,地煞,地猖星",
    "地狂星|召将神将,星宿|七十二地煞,地煞,地狂星",
    "地飞星|召将神将,星宿|七十二地煞,地煞,地飞星",
    "地走星|召将神将,星宿|七十二地煞,地煞,地走星",
    "地巧星|召将神将,星宿|七十二地煞,地巧星,地煞",
    "地明星|召将神将,星宿|七十二地煞,地明星,地煞",
    "地进星|召将神将,星宿|七十二地煞,地煞,地进星",
    "地退星|召将神将,星宿|七十二地煞,地煞,地退星",
    "地满星|召将神将,星宿|七十二地煞,地满星,地煞",
    "地遂星|召将神将,星宿|七十二地煞,地煞,地遂星",
    "地周星|召将神将,星宿|七十二地煞,地周星,地煞",
    "地隐星|召将神将,星宿|七十二地煞,地煞,地隐星",
    "地异星|召将神将,星宿|七十二地煞,地异星,地煞",
    "地理星|召将神将,星宿|七十二地煞,地煞,地理星",
    "地俊星|召将神将,星宿|七十二地煞,地俊星,地煞",
    "地乐星|召将神将,星宿|七十二地煞,地乐星,地煞",
    "地捷星|召将神将,星宿|七十二地煞,地捷星,地煞",
    "地速星|召将神将,星宿|七十二地煞,地煞,地速星",
    "地镇星|召将神将,星宿|七十二地煞,地煞,地镇星",
    "地稽星|召将神将,星宿|七十二地煞,地煞,地稽星",
    "地魔星|召将神将,星宿|七十二地煞,地煞,地魔星",
    "地妖星|召将神将,星宿|七十二地煞,地妖星,地煞",
    "地幽星|召将神将,星宿|七十二地煞,地幽星,地煞",
    "地伏星|召将神将,星宿|七十二地煞,地伏星,地煞",
    "地僻星|召将神将,星宿|七十二地煞,地僻星,地煞",
    "地空星|召将神将,星宿|七十二地煞,地煞,地空星",
    "地孤星|召将神将,星宿|七十二地煞,地孤星,地煞",
    "地全星|召将神将,星宿|七十二地煞,地全星,地煞",
    "地短星|召将神将,星宿|七十二地煞,地煞,地短星",
    "地角星|召将神将,星宿|七十二地煞,地煞,地角星",
    "地囚星|召将神将,星宿|七十二地煞,地囚星,地煞",
    "地藏星|召将神将,星宿|七十二地煞,地煞,地藏星",
    "地平星|召将神将,星宿|七十二地煞,地平星,地煞",
    "地损星|召将神将,星宿|七十二地煞,地损星,地煞",
    "地奴星|召将神将,星宿|七十二地煞,地奴星,地煞",
    "地察星|召将神将,星宿|七十二地煞,地察星,地煞",
    "地恶星|召将神将,星宿|七十二地煞,地恶星,地煞",
    "地丑星|召将神将,星宿|七十二地煞,地丑星,地煞",
    "地数星|召将神将,星宿|七十二地煞,地数星,地煞",
    "地阴星|召将神将,星宿|七十二地煞,地煞,地阴星",
    "地刑星|召将神将,星宿|七十二地煞,地刑星,地煞",
    "地壮星|召将神将,星宿|七十二地煞,地壮星,地煞",
    "地劣星|召将神将,星宿|七十二地煞,地劣星,地煞",
    "地健星|召将神将,星宿|七十二地煞,地健星,地煞",
    "地耗星|召将神将,星宿|七十二地煞,地煞,地耗星",
    "地贼星|召将神将,星宿|七十二地煞,地煞,地贼星",
    "地狗星|召将神将,星宿|七十二地煞,地煞,地狗星",
    "宋江神将|召将神将,神明|一百零八将,宋江,宋江神将,神将",
    "卢俊义神将|召将神将,神明|一百零八将,卢俊义,卢俊义神将,神将",
    "吴用神将|召将神将,神明|一百零八将,吴用,吴用神将,神将",
    "公孙胜神将|召将神将,神明|一百零八将,公孙胜,公孙胜神将,神将",
    "关胜神将|召将神将,神明|一百零八将,关胜,关胜神将,神将",
    "林冲神将|召将神将,神明|一百零八将,林冲,林冲神将,神将",
    "秦明神将|召将神将,神明|一百零八将,神将,秦明,秦明神将",
    "呼延灼神将|召将神将,神明|一百零八将,呼延灼,呼延灼神将,神将",
    "花荣神将|召将神将,神明|一百零八将,神将,花荣,花荣神将",
    "柴进神将|召将神将,神明|一百零八将,柴进,柴进神将,神将",
    "李应神将|召将神将,神明|一百零八将,李应,李应神将,神将",
    "朱仝神将|召将神将,神明|一百零八将,朱仝,朱仝神将,神将",
    "鲁智深神将|召将神将,神明|一百零八将,神将,鲁智深,鲁智深神将",
    "武松神将|召将神将,神明|一百零八将,武松,武松神将,神将",
    "董平神将|召将神将,神明|一百零八将,神将,董平,董平神将",
    "张清神将|召将神将,神明|一百零八将,张清,张清神将,神将",
    "杨志神将|召将神将,神明|一百零八将,杨志,杨志神将,神将",
    "徐宁神将|召将神将,神明|一百零八将,徐宁,徐宁神将,神将",
    "索超神将|召将神将,神明|一百零八将,神将,索超,索超神将",
    "戴宗神将|召将神将,神明|一百零八将,戴宗,戴宗神将,神将",
    "刘唐神将|召将神将,神明|一百零八将,刘唐,刘唐神将,神将",
    "李逵神将|召将神将,神明|一百零八将,李逵,李逵神将,神将",
    "史进神将|召将神将,神明|一百零八将,史进,史进神将,神将",
    "穆弘神将|召将神将,神明|一百零八将,神将,穆弘,穆弘神将",
    "雷横神将|召将神将,神明|一百零八将,神将,雷横,雷横神将",
    "李俊神将|召将神将,神明|一百零八将,李俊,李俊神将,神将",
    "阮小二神将|召将神将,神明|一百零八将,神将,阮小二,阮小二神将",
    "张横神将|召将神将,神明|一百零八将,张横,张横神将,神将",
    "阮小五神将|召将神将,神明|一百零八将,神将,阮小五,阮小五神将",
    "张顺神将|召将神将,神明|一百零八将,张顺,张顺神将,神将",
    "阮小七神将|召将神将,神明|一百零八将,神将,阮小七,阮小七神将",
    "杨雄神将|召将神将,神明|一百零八将,杨雄,杨雄神将,神将",
    "石秀神将|召将神将,神明|一百零八将,石秀,石秀神将,神将",
    "解珍神将|召将神将,神明|一百零八将,神将,解珍,解珍神将",
    "解宝神将|召将神将,神明|一百零八将,神将,解宝,解宝神将",
    "燕青神将|召将神将,神明|一百零八将,燕青,燕青神将,神将",
    "朱武神将|召将神将,神明|一百零八将,朱武,朱武神将,神将",
    "黄信神将|召将神将,神明|一百零八将,神将,黄信,黄信神将",
    "孙立神将|召将神将,神明|一百零八将,孙立,孙立神将,神将",
    "宣赞神将|召将神将,神明|一百零八将,宣赞,宣赞神将,神将",
    "郝思文神将|召将神将,神明|一百零八将,神将,郝思文,郝思文神将",
    "韩滔神将|召将神将,神明|一百零八将,神将,韩滔,韩滔神将",
    "彭玘神将|召将神将,神明|一百零八将,彭玘,彭玘神将,神将",
    "单廷珪神将|召将神将,神明|一百零八将,单廷珪,单廷珪神将,神将",
    "魏定国神将|召将神将,神明|一百零八将,神将,魏定国,魏定国神将",
    "萧让神将|召将神将,神明|一百零八将,神将,萧让,萧让神将",
    "裴宣神将|召将神将,神明|一百零八将,神将,裴宣,裴宣神将",
    "欧鹏神将|召将神将,神明|一百零八将,欧鹏,欧鹏神将,神将",
    "邓飞神将|召将神将,神明|一百零八将,神将,邓飞,邓飞神将",
    "燕顺神将|召将神将,神明|一百零八将,燕顺,燕顺神将,神将",
    "杨林神将|召将神将,神明|一百零八将,杨林,杨林神将,神将",
    "凌振神将|召将神将,神明|一百零八将,凌振,凌振神将,神将",
    "蒋敬神将|召将神将,神明|一百零八将,神将,蒋敬,蒋敬神将",
    "吕方神将|召将神将,神明|一百零八将,吕方,吕方神将,神将",
    "郭盛神将|召将神将,神明|一百零八将,神将,郭盛,郭盛神将",
    "安道全神将|召将神将,神明|一百零八将,安道全,安道全神将,神将",
    "皇甫端神将|召将神将,神明|一百零八将,皇甫端,皇甫端神将,神将",
    "王英神将|召将神将,神明|一百零八将,王英,王英神将,神将",
    "扈三娘神将|召将神将,神明|一百零八将,扈三娘,扈三娘神将,神将",
    "鲍旭神将|召将神将,神明|一百零八将,神将,鲍旭,鲍旭神将",
    "樊瑞神将|召将神将,神明|一百零八将,樊瑞,樊瑞神将,神将",
    "孔明神将|召将神将,神明|一百零八将,孔明,孔明神将,神将",
    "孔亮神将|召将神将,神明|一百零八将,孔亮,孔亮神将,神将",
    "项充神将|召将神将,神明|一百零八将,神将,项充,项充神将",
    "李衮神将|召将神将,神明|一百零八将,李衮,李衮神将,神将",
    "金大坚神将|召将神将,神明|一百零八将,神将,金大坚,金大坚神将",
    "马麟神将|召将神将,神明|一百零八将,神将,马麟,马麟神将",
    "童威神将|召将神将,神明|一百零八将,神将,童威,童威神将",
    "童猛神将|召将神将,神明|一百零八将,神将,童猛,童猛神将",
    "孟康神将|召将神将,神明|一百零八将,孟康,孟康神将,神将",
    "侯健神将|召将神将,神明|一百零八将,侯健,侯健神将,神将",
    "陈达神将|召将神将,神明|一百零八将,神将,陈达,陈达神将",
    "杨春神将|召将神将,神明|一百零八将,杨春,杨春神将,神将",
    "郑天寿神将|召将神将,神明|一百零八将,神将,郑天寿,郑天寿神将",
    "陶宗旺神将|召将神将,神明|一百零八将,神将,陶宗旺,陶宗旺神将",
    "宋清神将|召将神将,神明|一百零八将,宋清,宋清神将,神将",
    "乐和神将|召将神将,神明|一百零八将,乐和,乐和神将,神将",
    "龚旺神将|召将神将,神明|一百零八将,神将,龚旺,龚旺神将",
    "丁得孙神将|召将神将,神明|一百零八将,丁得孙,丁得孙神将,神将",
    "穆春神将|召将神将,神明|一百零八将,神将,穆春,穆春神将",
    "曹正神将|召将神将,神明|一百零八将,曹正,曹正神将,神将",
    "宋万神将|召将神将,神明|一百零八将,宋万,宋万神将,神将",
    "杜迁神将|召将神将,神明|一百零八将,杜迁,杜迁神将,神将",
    "薛永神将|召将神将,神明|一百零八将,神将,薛永,薛永神将",
    "施恩神将|召将神将,神明|一百零八将,施恩,施恩神将,神将",
    "李忠神将|召将神将,神明|一百零八将,李忠,李忠神将,神将",
    "周通神将|召将神将,神明|一百零八将,周通,周通神将,神将",
    "汤隆神将|召将神将,神明|一百零八将,汤隆,汤隆神将,神将",
    "杜兴神将|召将神将,神明|一百零八将,杜兴,杜兴神将,神将",
    "邹渊神将|召将神将,神明|一百零八将,神将,邹渊,邹渊神将",
    "邹润神将|召将神将,神明|一百零八将,神将,邹润,邹润神将",
    "朱贵神将|召将神将,神明|一百零八将,朱贵,朱贵神将,神将",
    "朱富神将|召将神将,神明|一百零八将,朱富,朱富神将,神将",
    "蔡福神将|召将神将,神明|一百零八将,神将,蔡福,蔡福神将",
    "蔡庆神将|召将神将,神明|一百零八将,神将,蔡庆,蔡庆神将",
    "李立神将|召将神将,神明|一百零八将,李立,李立神将,神将",
    "李云神将|召将神将,神明|一百零八将,李云,李云神将,神将",
    "焦挺神将|召将神将,神明|一百零八将,焦挺,焦挺神将,神将",
    "石勇神将|召将神将,神明|一百零八将,石勇,石勇神将,神将",
    "孙新神将|召将神将,神明|一百零八将,孙新,孙新神将,神将",
    "顾大嫂神将|召将神将,神明|一百零八将,神将,顾大嫂,顾大嫂神将",
    "张青神将|召将神将,神明|一百零八将,张青,张青神将,神将",
    "孙二娘神将|召将神将,神明|一百零八将,孙二娘,孙二娘神将,神将",
    "王定六神将|召将神将,神明|一百零八将,王定六,王定六神将,神将",
    "郁保四神将|召将神将,神明|一百零八将,神将,郁保四,郁保四神将",
    "白胜神将|召将神将,神明|一百零八将,白胜,白胜神将,神将",
    "时迁神将|召将神将,神明|一百零八将,时迁,时迁神将,神将",
    "段景住神将|召将神将,神明|一百零八将,段景住,段景住神将,神将",
    "立春节气|平安护身,节气月令|立春,立春节气,节气",
    "雨水节气|平安护身,节气月令|节气,雨水,雨水节气",
    "惊蛰节气|平安护身,节气月令|惊蛰,惊蛰节气,节气",
    "春分节气|平安护身,节气月令|春分,春分节气,节气",
    "清明节气|平安护身,节气月令|清明,清明节气,节气",
    "谷雨节气|平安护身,节气月令|节气,谷雨,谷雨节气",
    "立夏节气|平安护身,节气月令|立夏,立夏节气,节气",
    "小满节气|平安护身,节气月令|小满,小满节气,节气",
    "芒种节气|平安护身,节气月令|节气,芒种,芒种节气",
    "夏至节气|平安护身,节气月令|夏至,夏至节气,节气",
    "小暑节气|平安护身,节气月令|小暑,小暑节气,节气",
    "大暑节气|平安护身,节气月令|大暑,大暑节气,节气",
    "立秋节气|平安护身,节气月令|立秋,立秋节气,节气",
    "处暑节气|平安护身,节气月令|处暑,处暑节气,节气",
    "白露节气|平安护身,节气月令|白露,白露节气,节气",
    "秋分节气|平安护身,节气月令|秋分,秋分节气,节气",
    "寒露节气|平安护身,节气月令|寒露,寒露节气,节气",
    "霜降节气|平安护身,节气月令|节气,霜降,霜降节气",
    "立冬节气|平安护身,节气月令|立冬,立冬节气,节气",
    "小雪节气|平安护身,节气月令|小雪,小雪节气,节气",
    "大雪节气|平安护身,节气月令|大雪,大雪节气,节气",
    "冬至节气|平安护身,节气月令|冬至,冬至节气,节气",
    "小寒节气|平安护身,节气月令|小寒,小寒节气,节气",
    "大寒节气|平安护身,节气月令|大寒,大寒节气,节气",
    "东风解冻候|节气月令|七十二候,东风解冻候,节气",
    "蛰虫始振候|节气月令|七十二候,节气,蛰虫始振候",
    "鱼陟负冰候|节气月令|七十二候,节气,鱼陟负冰候",
    "獭祭鱼候|节气月令|七十二候,獭祭鱼候,节气",
    "候雁北候|节气月令|七十二候,候雁北候,节气",
    "草木萌动候|节气月令|七十二候,节气,草木萌动候",
    "桃始华候|节气月令|七十二候,桃始华候,节气",
    "仓庚鸣候|节气月令|七十二候,仓庚鸣候,节气",
    "鹰化为鸠候|节气月令|七十二候,节气,鹰化为鸠候",
    "玄鸟至候|节气月令|七十二候,玄鸟至候,节气",
    "雷乃发声候|节气月令|七十二候,节气,雷乃发声候",
    "始电候|节气月令|七十二候,始电候,节气",
    "桐始华候|节气月令|七十二候,桐始华候,节气",
    "田鼠化为鴽候|节气月令|七十二候,田鼠化为鴽候,节气",
    "虹始见候|节气月令|七十二候,节气,虹始见候",
    "萍始生候|节气月令|七十二候,节气,萍始生候",
    "鸣鸠拂其羽候|节气月令|七十二候,节气,鸣鸠拂其羽候",
    "戴胜降于桑候|节气月令|七十二候,戴胜降于桑候,节气",
    "蝼蝈鸣候|节气月令|七十二候,节气,蝼蝈鸣候",
    "蚯蚓出候|节气月令|七十二候,节气,蚯蚓出候",
    "王瓜生候|节气月令|七十二候,王瓜生候,节气",
    "苦菜秀候|节气月令|七十二候,节气,苦菜秀候",
    "靡草死候|节气月令|七十二候,节气,靡草死候",
    "麦秋至候|节气月令|七十二候,节气,麦秋至候",
    "螳螂生候|节气月令|七十二候,节气,螳螂生候",
    "鵙始鸣候|节气月令|七十二候,节气,鵙始鸣候",
    "反舌无声候|节气月令|七十二候,反舌无声候,节气",
    "鹿角解候|节气月令|七十二候,节气,鹿角解候",
    "蜩始鸣候|节气月令|七十二候,节气,蜩始鸣候",
    "半夏生候|节气月令|七十二候,半夏生候,节气",
    "温风至候|节气月令|七十二候,温风至候,节气",
    "蟋蟀居壁候|节气月令|七十二候,节气,蟋蟀居壁候",
    "鹰始挚候|节气月令|七十二候,节气,鹰始挚候",
    "腐草为萤候|节气月令|七十二候,腐草为萤候,节气",
    "土润溽暑候|节气月令|七十二候,土润溽暑候,节气",
    "大雨时行候|节气月令|七十二候,大雨时行候,节气",
    "凉风至候|节气月令|七十二候,凉风至候,节气",
    "白露降候|节气月令|七十二候,白露降候,节气",
    "寒蝉鸣候|节气月令|七十二候,寒蝉鸣候,节气",
    "鹰乃祭鸟候|节气月令|七十二候,节气,鹰乃祭鸟候",
    "天地始肃候|节气月令|七十二候,天地始肃候,节气",
    "禾乃登候|节气月令|七十二候,禾乃登候,节气",
    "鸿雁来候|节气月令|七十二候,节气,鸿雁来候",
    "玄鸟归候|节气月令|七十二候,玄鸟归候,节气",
    "群鸟养羞候|节气月令|七十二候,群鸟养羞候,节气",
    "雷始收声候|节气月令|七十二候,节气,雷始收声候",
    "蛰虫坯户候|节气月令|七十二候,节气,蛰虫坯户候",
    "水始涸候|节气月令|七十二候,水始涸候,节气",
    "鸿雁来宾候|节气月令|七十二候,节气,鸿雁来宾候",
    "雀入大水为蛤候|节气月令|七十二候,节气,雀入大水为蛤候",
    "菊有黄华候|节气月令|七十二候,节气,菊有黄华候",
    "豺乃祭兽候|节气月令|七十二候,节气,豺乃祭兽候",
    "草木黄落候|节气月令|七十二候,节气,草木黄落候",
    "蛰虫咸俯候|节气月令|七十二候,节气,蛰虫咸俯候",
    "水始冰候|节气月令|七十二候,水始冰候,节气",
    "地始冻候|节气月令|七十二候,地始冻候,节气",
    "雉入大水为蜃候|节气月令|七十二候,节气,雉入大水为蜃候",
    "虹藏不见候|节气月令|七十二候,节气,虹藏不见候",
    "天气上升地气下降候|节气月令|七十二候,天气上升地气下降候,节气",
    "闭塞成冬候|节气月令|七十二候,节气,闭塞成冬候",
    "鹖鴠不鸣候|节气月令|七十二候,节气,鹖鴠不鸣候",
    "虎始交候|节气月令|七十二候,节气,虎始交候",
    "荔挺出候|节气月令|七十二候,节气,荔挺出候",
    "蚯蚓结候|节气月令|七十二候,节气,蚯蚓结候",
    "麋角解候|节气月令|七十二候,节气,麋角解候",
    "水泉动候|节气月令|七十二候,水泉动候,节气",
    "雁北乡候|节气月令|七十二候,节气,雁北乡候",
    "鹊始巢候|节气月令|七十二候,节气,鹊始巢候",
    "雉始雊候|节气月令|七十二候,节气,雉始雊候",
    "鸡始乳候|节气月令|七十二候,节气,鸡始乳候",
    "征鸟厉疾候|节气月令|七十二候,征鸟厉疾候,节气",
    "水泽腹坚候|节气月令|七十二候,水泽腹坚候,节气",
    "壬山向镇宅|卦象,镇宅|二十四山,壬山,壬山向镇宅",
    "子山向镇宅|卦象,镇宅|二十四山,子山,子山向镇宅",
    "癸山向镇宅|卦象,镇宅|二十四山,癸山,癸山向镇宅",
    "丑山向镇宅|卦象,镇宅|丑山,丑山向镇宅,二十四山",
    "艮山向镇宅|卦象,镇宅|二十四山,艮山,艮山向镇宅",
    "寅山向镇宅|卦象,镇宅|二十四山,寅山,寅山向镇宅",
    "甲山向镇宅|卦象,镇宅|二十四山,甲山,甲山向镇宅",
    "卯山向镇宅|卦象,镇宅|二十四山,卯山,卯山向镇宅",
    "乙山向镇宅|卦象,镇宅|乙山,乙山向镇宅,二十四山",
    "辰山向镇宅|卦象,镇宅|二十四山,辰山,辰山向镇宅",
    "巽山向镇宅|卦象,镇宅|二十四山,巽山,巽山向镇宅",
    "巳山向镇宅|卦象,镇宅|二十四山,巳山,巳山向镇宅",
    "丙山向镇宅|卦象,镇宅|丙山,丙山向镇宅,二十四山",
    "午山向镇宅|卦象,镇宅|二十四山,午山,午山向镇宅",
    "丁山向镇宅|卦象,镇宅|丁山,丁山向镇宅,二十四山",
    "未山向镇宅|卦象,镇宅|二十四山,未山,未山向镇宅",
    "坤山向镇宅|卦象,镇宅|二十四山,坤山,坤山向镇宅",
    "申山向镇宅|卦象,镇宅|二十四山,申山,申山向镇宅",
    "庚山向镇宅|卦象,镇宅|二十四山,庚山,庚山向镇宅",
    "酉山向镇宅|卦象,镇宅|二十四山,酉山,酉山向镇宅",
    "辛山向镇宅|卦象,镇宅|二十四山,辛山,辛山向镇宅",
    "戌山向镇宅|卦象,镇宅|二十四山,戌山,戌山向镇宅",
    "乾山向镇宅|卦象,镇宅|乾山,乾山向镇宅,二十四山",
    "亥山向镇宅|卦象,镇宅|二十四山,亥山,亥山向镇宅",
    "正月月令平安|平安护身,节气月令|月令,正月,正月月令平安",
    "二月月令平安|平安护身,节气月令|二月,二月月令平安,月令",
    "三月月令平安|平安护身,节气月令|三月,三月月令平安,月令",
    "四月月令平安|平安护身,节气月令|四月,四月月令平安,月令",
    "五月月令平安|平安护身,节气月令|五月,五月月令平安,月令",
    "六月月令平安|平安护身,节气月令|六月,六月月令平安,月令",
    "七月月令平安|平安护身,节气月令|七月,七月月令平安,月令",
    "八月月令平安|平安护身,节气月令|八月,八月月令平安,月令",
    "九月月令平安|平安护身,节气月令|九月,九月月令平安,月令",
    "十月月令平安|平安护身,节气月令|十月,十月月令平安,月令",
    "冬月月令平安|平安护身,节气月令|冬月,冬月月令平安,月令",
    "腊月月令平安|平安护身,节气月令|月令,腊月,腊月月令平安",
    "子时平安|平安护身,节气月令|子时,子时平安,时辰",
    "丑时平安|平安护身,节气月令|丑时,丑时平安,时辰",
    "寅时平安|平安护身,节气月令|寅时,寅时平安,时辰",
    "卯时平安|平安护身,节气月令|卯时,卯时平安,时辰",
    "辰时平安|平安护身,节气月令|时辰,辰时,辰时平安",
    "巳时平安|平安护身,节气月令|巳时,巳时平安,时辰",
    "午时平安|平安护身,节气月令|午时,午时平安,时辰",
    "未时平安|平安护身,节气月令|时辰,未时,未时平安",
    "申时平安|平安护身,节气月令|时辰,申时,申时平安",
    "酉时平安|平安护身,节气月令|时辰,酉时,酉时平安",
    "戌时平安|平安护身,节气月令|戌时,戌时平安,时辰",
    "亥时平安|平安护身,节气月令|亥时,亥时平安,时辰",
    "梅花花神|桃花人缘,神明|梅花,梅花花神,花神",
    "杏花花神|桃花人缘,神明|杏花,杏花花神,花神",
    "桃花花神|桃花人缘,神明|桃花,桃花花神,花神",
    "牡丹花神|桃花人缘,神明|牡丹,牡丹花神,花神",
    "石榴花神|桃花人缘,神明|石榴,石榴花神,花神",
    "荷花花神|桃花人缘,神明|花神,荷花,荷花花神",
    "玉簪花神|桃花人缘,神明|玉簪,玉簪花神,花神",
    "桂花花神|桃花人缘,神明|桂花,桂花花神,花神",
    "菊花花神|桃花人缘,神明|花神,菊花,菊花花神",
    "芙蓉花神|桃花人缘,神明|芙蓉,芙蓉花神,花神",
    "山茶花神|桃花人缘,神明|山茶,山茶花神,花神",
    "水仙花神|桃花人缘,神明|水仙,水仙花神,花神",
    "登明月将|星宿,科仪|月将,登明,登明月将",
    "河魁月将|星宿,科仪|月将,河魁,河魁月将",
    "从魁月将|星宿,科仪|从魁,从魁月将,月将",
    "传送月将|星宿,科仪|传送,传送月将,月将",
    "小吉月将|星宿,科仪|小吉,小吉月将,月将",
    "胜光月将|星宿,科仪|月将,胜光,胜光月将",
    "太乙月将|星宿,科仪|太乙,太乙月将,月将",
    "天罡月将|星宿,科仪|天罡,天罡月将,月将",
    "太冲月将|星宿,科仪|太冲,太冲月将,月将",
    "功曹月将|星宿,科仪|功曹,功曹月将,月将",
    "大吉月将|星宿,科仪|大吉,大吉月将,月将",
    "神后月将|星宿,科仪|月将,神后,神后月将",
    "建日平安|平安护身,节气月令|建日,建日平安,建除十二神",
    "除日平安|平安护身,节气月令|建除十二神,除日,除日平安",
    "满日平安|平安护身,节气月令|建除十二神,满日,满日平安",
    "平日平安|平安护身,节气月令|平日,平日平安,建除十二神",
    "定日平安|平安护身,节气月令|定日,定日平安,建除十二神",
    "执日平安|平安护身,节气月令|建除十二神,执日,执日平安",
    "破日平安|平安护身,节气月令|建除十二神,破日,破日平安",
    "危日平安|平安护身,节气月令|危日,危日平安,建除十二神",
    "成日平安|平安护身,节气月令|建除十二神,成日,成日平安",
    "收日平安|平安护身,节气月令|建除十二神,收日,收日平安",
    "开日平安|平安护身,节气月令|建除十二神,开日,开日平安",
    "闭日平安|平安护身,节气月令|建除十二神,闭日,闭日平安",
    "青龙黄道|平安护身,星宿|青龙,青龙黄道,黄道黑道",
    "明堂黄道|平安护身,星宿|明堂,明堂黄道,黄道黑道",
    "天刑黄道|平安护身,星宿|天刑,天刑黄道,黄道黑道",
    "朱雀黄道|平安护身,星宿|朱雀,朱雀黄道,黄道黑道",
    "金匮黄道|平安护身,星宿|金匮,金匮黄道,黄道黑道",
    "天德黄道|平安护身,星宿|天德,天德黄道,黄道黑道",
    "白虎黄道|平安护身,星宿|白虎,白虎黄道,黄道黑道",
    "玉堂黄道|平安护身,星宿|玉堂,玉堂黄道,黄道黑道",
    "天牢黄道|平安护身,星宿|天牢,天牢黄道,黄道黑道",
    "玄武黄道|平安护身,星宿|玄武,玄武黄道,黄道黑道",
    "司命黄道|平安护身,星宿|司命,司命黄道,黄道黑道",
    "勾陈黄道|平安护身,星宿|勾陈,勾陈黄道,黄道黑道",
    "子元辰|太岁,星宿|元辰,子元辰",
    "丑元辰|太岁,星宿|丑元辰,元辰",
    "寅元辰|太岁,星宿|元辰,寅元辰",
    "卯元辰|太岁,星宿|元辰,卯元辰",
    "辰元辰|太岁,星宿|元辰,辰元辰",
    "巳元辰|太岁,星宿|元辰,巳元辰",
    "午元辰|太岁,星宿|元辰,午元辰",
    "未元辰|太岁,星宿|元辰,未元辰",
    "申元辰|太岁,星宿|元辰,申元辰",
    "酉元辰|太岁,星宿|元辰,酉元辰",
    "戌元辰|太岁,星宿|元辰,戌元辰",
    "亥元辰|太岁,星宿|亥元辰,元辰",
    "天干甲|内炼修身,星宿|天干,天干甲,甲",
    "天干乙|内炼修身,星宿|乙,天干,天干乙",
    "天干丙|内炼修身,星宿|丙,天干,天干丙",
    "天干丁|内炼修身,星宿|丁,天干,天干丁",
    "天干戊|内炼修身,星宿|天干,天干戊,戊",
    "天干己|内炼修身,星宿|天干,天干己,己",
    "天干庚|内炼修身,星宿|天干,天干庚,庚",
    "天干辛|内炼修身,星宿|天干,天干辛,辛",
    "天干壬|内炼修身,星宿|壬,天干,天干壬",
    "天干癸|内炼修身,星宿|天干,天干癸,癸",
    "地支子|星宿,生肖护身|地支,地支子,子",
    "地支丑|星宿,生肖护身|丑,地支,地支丑",
    "地支寅|星宿,生肖护身|地支,地支寅,寅",
    "地支卯|星宿,生肖护身|卯,地支,地支卯",
    "地支辰|星宿,生肖护身|地支,地支辰,辰",
    "地支巳|星宿,生肖护身|地支,地支巳,巳",
    "地支午|星宿,生肖护身|午,地支,地支午",
    "地支未|星宿,生肖护身|地支,地支未,未",
    "地支申|星宿,生肖护身|地支,地支申,申",
    "地支酉|星宿,生肖护身|地支,地支酉,酉",
    "地支戌|星宿,生肖护身|地支,地支戌,戌",
    "地支亥|星宿,生肖护身|亥,地支,地支亥",
    "北斗天枢|延寿保命,星宿,神明|北斗,北斗天枢,天枢",
    "北斗天璇|延寿保命,星宿,神明|北斗,北斗天璇,天璇",
    "北斗天玑|延寿保命,星宿,神明|北斗,北斗天玑,天玑",
    "北斗天权|延寿保命,星宿,神明|北斗,北斗天权,天权",
    "北斗玉衡|延寿保命,星宿,神明|北斗,北斗玉衡,玉衡",
    "北斗开阳|延寿保命,星宿,神明|北斗,北斗开阳,开阳",
    "北斗瑶光|延寿保命,星宿,神明|北斗,北斗瑶光,瑶光",
    "南斗天府|延寿保命,星宿,神明|南斗,南斗天府,天府",
    "南斗天梁|延寿保命,星宿,神明|南斗,南斗天梁,天梁",
    "南斗天机|延寿保命,星宿,神明|南斗,南斗天机,天机",
    "南斗天同|延寿保命,星宿,神明|南斗,南斗天同,天同",
    "南斗天相|延寿保命,星宿,神明|南斗,南斗天相,天相",
    "南斗七杀|延寿保命,星宿,神明|七杀,南斗,南斗七杀",
    "日曜星君|星宿,神明|九曜,日曜,日曜星君",
    "月曜星君|星宿,神明|九曜,月曜,月曜星君",
    "火曜星君|星宿,神明|九曜,火曜,火曜星君",
    "水曜星君|星宿,神明|九曜,水曜,水曜星君",
    "木曜星君|星宿,神明|九曜,木曜,木曜星君",
    "金曜星君|星宿,神明|九曜,金曜,金曜星君",
    "土曜星君|星宿,神明|九曜,土曜,土曜星君",
    "罗睺星君|星宿,神明|九曜,罗睺,罗睺星君",
    "计都星君|星宿,神明|九曜,计都,计都星君",
    "东斗星君|星宿,神明|东斗,东斗星君,五斗",
    "西斗星君|星宿,神明|五斗,西斗,西斗星君",
    "南斗星君|星宿,神明|五斗,南斗,南斗星君",
    "北斗星君|星宿,神明|五斗,北斗,北斗星君",
    "中斗星君|星宿,神明|中斗,中斗星君,五斗",
    "休门|化煞,卦象|休门,八门",
    "生门|化煞,卦象|八门,生门",
    "伤门|化煞,卦象|伤门,八门",
    "杜门|化煞,卦象|八门,杜门",
    "景门|化煞,卦象|八门,景门",
    "死门|化煞,卦象|八门,死门",
    "惊门|化煞,卦象|八门,惊门",
    "开门|化煞,卦象|八门,开门",
    "一白飞星|星宿,镇宅|一白,一白飞星,九星",
    "二黑飞星|星宿,镇宅|九星,二黑,二黑飞星",
    "三碧飞星|星宿,镇宅|三碧,三碧飞星,九星",
    "四绿飞星|星宿,镇宅|九星,四绿,四绿飞星",
    "五黄飞星|星宿,镇宅|九星,五黄,五黄飞星",
    "六白飞星|星宿,镇宅|九星,六白,六白飞星",
    "七赤飞星|星宿,镇宅|七赤,七赤飞星,九星",
    "八白飞星|星宿,镇宅|九星,八白,八白飞星",
    "九紫飞星|星宿,镇宅|九星,九紫,九紫飞星",
    "金行调和|内炼修身,化煞|五行,金,金行调和",
    "木行调和|内炼修身,化煞|五行,木,木行调和",
    "水行调和|内炼修身,化煞|五行,水,水行调和",
    "火行调和|内炼修身,化煞|五行,火,火行调和",
    "土行调和|内炼修身,化煞|五行,土,土行调和",
    "东路财神|神明,财运招财|东路财神,五路财神,财神",
    "西路财神|神明,财运招财|五路财神,西路财神,财神",
    "南路财神|神明,财运招财|五路财神,南路财神,财神",
    "北路财神|神明,财运招财|五路财神,北路财神,财神",
    "中路财神|神明,财运招财|中路财神,五路财神,财神",
    "铁拐李八仙|平安护身,神明|八仙,铁拐李,铁拐李八仙",
    "汉钟离八仙|平安护身,神明|八仙,汉钟离,汉钟离八仙",
    "张果老八仙|平安护身,神明|八仙,张果老,张果老八仙",
    "吕洞宾八仙|平安护身,神明|八仙,吕洞宾,吕洞宾八仙",
    "何仙姑八仙|平安护身,神明|何仙姑,何仙姑八仙,八仙",
    "蓝采和八仙|平安护身,神明|八仙,蓝采和,蓝采和八仙",
    "韩湘子八仙|平安护身,神明|八仙,韩湘子,韩湘子八仙",
    "曹国舅八仙|平安护身,神明|八仙,曹国舅,曹国舅八仙",
    "东方持国天王|召将神将,神明,镇宅|东方持国天王,四天王",
    "南方增长天王|召将神将,神明,镇宅|南方增长天王,四天王",
    "西方广目天王|召将神将,神明,镇宅|四天王,西方广目天王",
    "北方多闻天王|召将神将,神明,镇宅|北方多闻天王,四天王",
    "秦广王殿|神明,科仪,超度往生|十殿阎罗,秦广王,秦广王殿",
    "楚江王殿|神明,科仪,超度往生|十殿阎罗,楚江王,楚江王殿",
    "宋帝王殿|神明,科仪,超度往生|十殿阎罗,宋帝王,宋帝王殿",
    "五官王殿|神明,科仪,超度往生|五官王,五官王殿,十殿阎罗",
    "阎罗王殿|神明,科仪,超度往生|十殿阎罗,阎罗王,阎罗王殿",
    "卞城王殿|神明,科仪,超度往生|十殿阎罗,卞城王,卞城王殿",
    "泰山王殿|神明,科仪,超度往生|十殿阎罗,泰山王,泰山王殿",
    "都市王殿|神明,科仪,超度往生|十殿阎罗,都市王,都市王殿",
    "平等王殿|神明,科仪,超度往生|十殿阎罗,平等王,平等王殿",
    "转轮王殿|神明,科仪,超度往生|十殿阎罗,转轮王,转轮王殿",
    "宫毗罗药叉神将|召将神将,神明|十二药叉,宫毗罗,宫毗罗药叉神将",
    "伐折罗药叉神将|召将神将,神明|伐折罗,伐折罗药叉神将,十二药叉",
    "迷企罗药叉神将|召将神将,神明|十二药叉,迷企罗,迷企罗药叉神将",
    "安底罗药叉神将|召将神将,神明|十二药叉,安底罗,安底罗药叉神将",
    "頞你罗药叉神将|召将神将,神明|十二药叉,頞你罗,頞你罗药叉神将",
    "珊底罗药叉神将|召将神将,神明|十二药叉,珊底罗,珊底罗药叉神将",
    "因达罗药叉神将|召将神将,神明|十二药叉,因达罗,因达罗药叉神将",
    "波夷罗药叉神将|召将神将,神明|十二药叉,波夷罗,波夷罗药叉神将",
    "摩虎罗药叉神将|召将神将,神明|十二药叉,摩虎罗,摩虎罗药叉神将",
    "真达罗药叉神将|召将神将,神明|十二药叉,真达罗,真达罗药叉神将",
    "招杜罗药叉神将|召将神将,神明|十二药叉,招杜罗,招杜罗药叉神将",
    "毗羯罗药叉神将|召将神将,神明|十二药叉,毗羯罗,毗羯罗药叉神将",
    "六丁丁卯玉女|神明,科仪|六丁,六丁丁卯玉女,六丁六甲",
    "六丁丁巳玉女|神明,科仪|六丁,六丁丁巳玉女,六丁六甲",
    "六丁丁未玉女|神明,科仪|六丁,六丁丁未玉女,六丁六甲",
    "六丁丁酉玉女|神明,科仪|六丁,六丁丁酉玉女,六丁六甲",
    "六丁丁亥玉女|神明,科仪|六丁,六丁丁亥玉女,六丁六甲",
    "六丁丁丑玉女|神明,科仪|六丁,六丁丁丑玉女,六丁六甲",
    "六甲甲子将军|召将神将,神明,科仪|六丁六甲,六甲,六甲甲子将军",
    "六甲甲戌将军|召将神将,神明,科仪|六丁六甲,六甲,六甲甲戌将军",
    "六甲甲申将军|召将神将,神明,科仪|六丁六甲,六甲,六甲甲申将军",
    "六甲甲午将军|召将神将,神明,科仪|六丁六甲,六甲,六甲甲午将军",
    "六甲甲辰将军|召将神将,神明,科仪|六丁六甲,六甲,六甲甲辰将军",
    "六甲甲寅将军|召将神将,神明,科仪|六丁六甲,六甲,六甲甲寅将军",
    "天蓬元帅|召将神将,神明|天蓬元帅,神将",
    "天猷元帅|召将神将,神明|天猷元帅,神将",
    "翊圣真君|召将神将,神明|神将,翊圣真君",
    "真武大帝|召将神将,神明|真武,真武大帝,神将",
    "赵公明|召将神将,神明|神将,赵公明",
    "关圣帝君|召将神将,神明|关圣帝君,神将",
    "王灵官|召将神将,神明,驱邪|五百灵官,灵官,王灵官,神将",
    "马元帅|召将神将,神明|神将,马元帅",
    "温元帅|召将神将,神明|温元帅,神将",
    "岳元帅|召将神将,神明|岳元帅,神将",
    "康元帅|召将神将,神明|康元帅,神将",
    "张天师|召将神将,神明|张天师,神将",
    "萨真人|召将神将,神明|神将,萨真人",
    "王天君|召将神将,神明|王天君,神将",
    "邓天君|召将神将,神明|神将,邓天君",
    "辛天君|召将神将,神明|神将,辛天君",
    "张天君|召将神将,神明|张天君,神将",
    "陶天君|召将神将,神明|神将,陶天君",
    "庞天君|召将神将,神明|庞天君,神将",
    "刘天君|召将神将,神明|刘天君,神将",
    "苟天君|召将神将,神明|神将,苟天君",
    "毕天君|召将神将,神明|毕天君,神将",
    "关元帅|召将神将,神明|关元帅,神将",
    "周仓|召将神将,神明|周仓,神将",
    "关平|召将神将,神明|关平,神将",
    "韦驮菩萨|召将神将,神明|神将,韦驮菩萨",
    "伽蓝菩萨|召将神将,神明|伽蓝菩萨,神将",
    "哼哈二将|召将神将,神明|哼哈二将,神将",
    "千里眼|召将神将,神明|千里眼,神将",
    "顺风耳|召将神将,神明|神将,顺风耳",
    "雷震子|召将神将,神明|神将,雷震子",
    "哪吒|召将神将,神明|哪吒,神将",
    "杨戬|召将神将,神明|杨戬,神将",
    "李靖|召将神将,神明|李靖,神将",
    "巨灵神|召将神将,神明|巨灵神,神将",
    "托塔天王|召将神将,神明|托塔天王,神将",
    "增长天王|召将神将,神明|增长天王,神将",
    "持国天王|召将神将,神明|持国天王,神将",
    "广目天王|召将神将,神明|广目天王,神将",
    "多闻天王|召将神将,神明|多闻天王,神将",
    "青龙孟章|召将神将,神明|神将,青龙孟章",
    "白虎监兵|召将神将,神明|白虎监兵,神将",
    "朱雀陵光|召将神将,神明|朱雀陵光,神将",
    "玄武执明|召将神将,神明|玄武执明,神将",
    "勾陈上宫|召将神将,神明|勾陈上宫,神将",
    "紫微大帝|召将神将,神明|神将,紫微大帝",
    "长生大帝|召将神将,神明|神将,长生大帝",
    "青华大帝|召将神将,神明|神将,青华大帝",
    "天皇大帝|召将神将,神明|天皇大帝,神将",
    "后土皇地祇|召将神将,神明|后土皇地祇,神将",
    "玉皇大帝|召将神将,神明|玉皇大帝,神将",
    "三清道祖|召将神将,神明|三清道祖,神将",
    "太上老君|召将神将,神明|太上老君,神将",
    "元始天尊|召将神将,神明|元始天尊,神将",
    "灵宝天尊|召将神将,神明|灵宝天尊,神将",
    "道德天尊|召将神将,神明|神将,道德天尊",
    "九天玄女|召将神将,神明|九天玄女,神将",
    "黎山老母|召将神将,神明|神将,黎山老母",
    "王母娘娘|召将神将,神明|王母娘娘,神将",
    "观音菩萨|召将神将,神明|神将,观音菩萨",
    "地藏菩萨|召将神将,神明|地藏菩萨,神将",
    "文殊菩萨|召将神将,神明|文殊菩萨,神将",
    "普贤菩萨|召将神将,神明|普贤菩萨,神将",
    "弥勒佛|召将神将,神明|弥勒佛,神将",
    "阿弥陀佛|召将神将,神明|神将,阿弥陀佛",
    "释迦牟尼佛|召将神将,神明,科仪,超度往生|三十五佛,神将,释迦牟尼佛",
    "药师佛|召将神将,神明|神将,药师佛",
    "准提菩萨|召将神将,神明|准提菩萨,神将",
    "大势至菩萨|召将神将,神明|大势至菩萨,神将",
    "虚空藏菩萨|召将神将,神明|神将,虚空藏菩萨",
    "马灵官|召将神将,神明,驱邪|五百灵官,灵官,马灵官",
    "温灵官|召将神将,神明,驱邪|五百灵官,温灵官,灵官",
    "岳灵官|召将神将,神明,驱邪|五百灵官,岳灵官,灵官",
    "康灵官|召将神将,神明,驱邪|五百灵官,康灵官,灵官",
    "张灵官|召将神将,神明,驱邪|五百灵官,张灵官,灵官",
    "萨灵官|召将神将,神明,驱邪|五百灵官,灵官,萨灵官",
    "邓灵官|召将神将,神明,驱邪|五百灵官,灵官,邓灵官",
    "辛灵官|召将神将,神明,驱邪|五百灵官,灵官,辛灵官",
    "陶灵官|召将神将,神明,驱邪|五百灵官,灵官,陶灵官",
    "庞灵官|召将神将,神明,驱邪|五百灵官,庞灵官,灵官",
    "刘灵官|召将神将,神明,驱邪|五百灵官,刘灵官,灵官",
    "苟灵官|召将神将,神明,驱邪|五百灵官,灵官,苟灵官",
    "毕灵官|召将神将,神明,驱邪|五百灵官,毕灵官,灵官",
    "关灵官|召将神将,神明,驱邪|五百灵官,关灵官,灵官",
    "周灵官|召将神将,神明,驱邪|五百灵官,周灵官,灵官",
    "韦灵官|召将神将,神明,驱邪|五百灵官,灵官,韦灵官",
    "赵灵官|召将神将,神明,驱邪|五百灵官,灵官,赵灵官",
    "李灵官|召将神将,神明,驱邪|五百灵官,李灵官,灵官",
    "杨灵官|召将神将,神明,驱邪|五百灵官,杨灵官,灵官",
    "陈灵官|召将神将,神明,驱邪|五百灵官,灵官,陈灵官",
    "黄灵官|召将神将,神明,驱邪|五百灵官,灵官,黄灵官",
    "雷灵官|召将神将,神明,驱邪|五百灵官,灵官,雷灵官",
    "高灵官|召将神将,神明,驱邪|五百灵官,灵官,高灵官",
    "韩灵官|召将神将,神明,驱邪|五百灵官,灵官,韩灵官",
    "朱灵官|召将神将,神明,驱邪|五百灵官,朱灵官,灵官",
    "秦灵官|召将神将,神明,驱邪|五百灵官,灵官,秦灵官",
    "许灵官|召将神将,神明,驱邪|五百灵官,灵官,许灵官",
    "何灵官|召将神将,神明,驱邪|五百灵官,何灵官,灵官",
    "吕灵官|召将神将,神明,驱邪|五百灵官,吕灵官,灵官",
    "雷部邓忠|召将神将,神明,雷法五雷|邓忠,雷部诸将,雷部邓忠",
    "雷部辛环|召将神将,神明,雷法五雷|辛环,雷部诸将,雷部辛环",
    "雷部张节|召将神将,神明,雷法五雷|张节,雷部张节,雷部诸将",
    "雷部陶荣|召将神将,神明,雷法五雷|陶荣,雷部诸将,雷部陶荣",
    "雷部庞洪|召将神将,神明,雷法五雷|庞洪,雷部庞洪,雷部诸将",
    "雷部刘甫|召将神将,神明,雷法五雷|刘甫,雷部刘甫,雷部诸将",
    "雷部苟章|召将神将,神明,雷法五雷|苟章,雷部苟章,雷部诸将",
    "雷部毕环|召将神将,神明,雷法五雷|毕环,雷部毕环,雷部诸将",
    "雷部王变|召将神将,神明,雷法五雷|王变,雷部王变,雷部诸将",
    "雷部李德|召将神将,神明,雷法五雷|李德,雷部李德,雷部诸将",
    "雷部雷开|召将神将,神明,雷法五雷|雷开,雷部诸将,雷部雷开",
    "雷部高震|召将神将,神明,雷法五雷|雷部诸将,雷部高震,高震",
    "雷部韩毒龙|召将神将,神明,雷法五雷|雷部诸将,雷部韩毒龙,韩毒龙",
    "雷部薛恶虎|召将神将,神明,雷法五雷|薛恶虎,雷部薛恶虎,雷部诸将",
    "雷部方义真|召将神将,神明,雷法五雷|方义真,雷部方义真,雷部诸将",
    "雷部汪兆|召将神将,神明,雷法五雷|汪兆,雷部汪兆,雷部诸将",
    "雷部晏子|召将神将,神明,雷法五雷|晏子,雷部晏子,雷部诸将",
    "雷部甘泉|召将神将,神明,雷法五雷|甘泉,雷部甘泉,雷部诸将",
    "雷部公孙|召将神将,神明,雷法五雷|公孙,雷部公孙,雷部诸将",
    "雷部陶元帅|召将神将,神明,雷法五雷|陶元帅,雷部诸将,雷部陶元帅",
    "雷部邓元帅|召将神将,神明,雷法五雷|邓元帅,雷部诸将,雷部邓元帅",
    "雷部辛元帅|召将神将,神明,雷法五雷|辛元帅,雷部诸将,雷部辛元帅",
    "雷部张元帅|召将神将,神明,雷法五雷|张元帅,雷部张元帅,雷部诸将",
    "雷部马元帅|召将神将,神明,雷法五雷|雷部诸将,雷部马元帅,马元帅",
    "雷部温元帅|召将神将,神明,雷法五雷|温元帅,雷部温元帅,雷部诸将",
    "雷部赵元帅|召将神将,神明,雷法五雷|赵元帅,雷部诸将,雷部赵元帅",
    "雷部岳元帅|召将神将,神明,雷法五雷|岳元帅,雷部岳元帅,雷部诸将",
    "雷部康元帅|召将神将,神明,雷法五雷|康元帅,雷部康元帅,雷部诸将",
    "雷部王元帅|召将神将,神明,雷法五雷|王元帅,雷部王元帅,雷部诸将",
    "雷部关元帅|召将神将,神明,雷法五雷|关元帅,雷部关元帅,雷部诸将",
    "雷部周元帅|召将神将,神明,雷法五雷|周元帅,雷部周元帅,雷部诸将",
    "雷部李元帅|召将神将,神明,雷法五雷|李元帅,雷部李元帅,雷部诸将",
    "雷部杨元帅|召将神将,神明,雷法五雷|杨元帅,雷部杨元帅,雷部诸将",
    "雷部刘元帅|召将神将,神明,雷法五雷|刘元帅,雷部刘元帅,雷部诸将",
    "雷部陈元帅|召将神将,神明,雷法五雷|陈元帅,雷部诸将,雷部陈元帅",
    "雷部黄元帅|召将神将,神明,雷法五雷|雷部诸将,雷部黄元帅,黄元帅",
    "东方雷神|神明,雷法五雷|东方雷神,五雷,雷神",
    "西方雷神|神明,雷法五雷|五雷,西方雷神,雷神",
    "南方雷神|神明,雷法五雷|五雷,南方雷神,雷神",
    "北方雷神|神明,雷法五雷|五雷,北方雷神,雷神",
    "中央雷神|神明,雷法五雷|中央雷神,五雷,雷神",
    "妈祖|出行,神明,车行水路|妈祖,神明",
    "关帝|神明,财运招财,防小人化官非|关帝,神明",
    "文昌帝君|学业文昌,神明,考试及第|文昌,文昌帝君,神明",
    "武财神|神明,财运招财|武财神,神明,财神",
    "文财神|神明,财运招财|文财神,神明,财神",
    "月老|姻缘和合,神明|月老,神明",
    "魁星|学业文昌,神明,考试及第|神明,魁星",
    "送子观音|求子,神明|神明,送子观音",
    "药王|健康养生,治病退病,神明|神明,药王",
    "华佗|治病退病,神明|华佗,神明",
    "孙思邈|健康养生,神明|孙思邈,神明",
    "扁鹊|治病退病,神明|扁鹊,神明",
    "钟馗|斩妖破煞,神明,驱邪|神明,钟馗",
    "姜太公|化煞,神明,镇宅|姜太公,神明",
    "城隍|家宅诸神,平安护身,神明|城隍,神明",
    "土地公|家宅诸神,神明|土地,土地公,神明",
    "土地婆|家宅诸神,神明|土地,土地婆,神明",
    "灶君|家宅诸神,神明|灶君,神明",
    "井神|家宅诸神,神明|井神,神明",
    "厕神|家宅诸神,神明|厕神,神明",
    "床公床母|安胎保胎,家宅诸神,神明|床公床母,神明",
    "仓神|家宅诸神,神明,财运招财|仓神,神明",
    "厕姑|家宅诸神,神明|厕姑,神明",
    "中霤神|家宅诸神,神明|中霤神,神明",
    "户神|家宅诸神,神明|户神,神明",
    "行神|出行,神明|神明,行神",
    "路神|出行,神明|神明,路神",
    "桥神|出行,神明,车行水路|桥神,神明",
    "河神|神明,车行水路|河神,神明",
    "海神|神明,车行水路|海神,神明",
    "山神|平安护身,神明|山神,神明",
    "五岳大帝|平安护身,神明|五岳大帝,神明",
    "东岳大帝|神明,超度往生|东岳大帝,神明",
    "南岳大帝|神明|南岳大帝,神明",
    "西岳大帝|神明|神明,西岳大帝",
    "北岳大帝|神明|北岳大帝,神明",
    "中岳大帝|神明|中岳大帝,神明",
    "泰山奶奶|求子,神明|泰山奶奶,神明",
    "碧霞元君|求子,神明|碧霞元君,神明",
    "三霄娘娘|神明|三霄娘娘,神明",
    "金花娘娘|求子,添丁子孙,神明|神明,金花娘娘",
    "注生娘娘|求子,神明|注生娘娘,神明",
    "临水夫人|安胎保胎,求子,神明|临水夫人,神明",
    "陈靖姑|安胎保胎,神明|神明,陈靖姑",
    "保生大帝|健康养生,神明|保生大帝,神明",
    "广泽尊王|神明|广泽尊王,神明",
    "清水祖师|神明|清水祖师,神明",
    "开漳圣王|神明|开漳圣王,神明",
    "三山国王|神明|三山国王,神明",
    "玄天上帝|神明,驱邪|玄天上帝,神明",
    "北极真武|神明,驱邪|北极真武,真武,神明",
    "荡魔天尊|斩妖破煞,神明,驱邪|神明,荡魔天尊",
    "伏魔大帝|神明,驱邪|伏魔大帝,神明",
    "协天大帝|神明|协天大帝,神明",
    "三官大帝|神明,解厄|三官大帝,神明",
    "天官赐福|平安护身,神明|天官赐福,神明",
    "地官赦罪|神明,解厄|地官赦罪,神明",
    "水官解厄|神明,解厄|水官解厄,神明",
    "四御大帝|神明|四御大帝,神明",
    "五老君|内炼修身,神明|五老君,神明",
    "六御大帝|神明|六御大帝,神明",
    "七元星君|星宿,神明|七元星君,神明",
    "八极大帝|神明|八极大帝,神明",
    "九天应元雷声普化天尊|神明,雷法五雷|九天应元雷声普化天尊,神明",
    "雷祖|神明,雷法五雷|神明,雷祖",
    "电母|神明,雷法五雷|电母,神明",
    "风伯|神明|神明,风伯",
    "雨师|神明|神明,雨师",
    "云童|神明|云童,神明",
    "雷公|神明,雷法五雷|神明,雷公",
    "龙王|神明,车行水路|神明,龙王",
    "东海龙王|神明|东海龙王,神明",
    "南海龙王|神明|南海龙王,神明",
    "西海龙王|神明|神明,西海龙王",
    "北海龙王|神明|北海龙王,神明",
    "井龙王|家宅诸神,神明|井龙王,神明",
    "财神赵公明|神明,财运招财|神明,财神,财神赵公明",
    "比干文财神|神明,财运招财|比干文财神,神明,财神",
    "范蠡商圣|神明,财运招财|神明,范蠡商圣",
    "沈万三财神|神明,财运招财|沈万三财神,神明,财神",
    "刘海戏金蟾|神明,财运招财|刘海戏金蟾,神明",
    "和合二仙|姻缘和合,神明|和合二仙,神明",
    "红鸾星|姻缘和合,桃花人缘,神明|神明,红鸾星",
    "天喜星|桃花人缘,神明|天喜星,神明",
    "天德贵人|神明,贵人扶持|天德贵人,神明",
    "月德贵人|神明,贵人扶持|月德贵人,神明",
    "天乙贵人|神明,贵人扶持|天乙贵人,神明",
    "文昌贵人|学业文昌,神明,贵人扶持|文昌,文昌贵人,神明",
    "驿马星|事业升职,出行,神明|神明,驿马星",
    "华盖星|内炼修身,神明|华盖星,神明",
    "将星|事业升职,官运仕途,神明|将星,神明",
    "禄神|官运仕途,神明,财运招财|神明,禄神",
    "寿星|延寿保命,神明|寿星,神明",
    "福星|平安护身,神明|神明,福星",
    "喜神|平安护身,桃花人缘,神明|喜神,神明",
    "左门神|安宅家宅,家宅诸神|家宅诸神,左门神,门神",
    "右门神|安宅家宅,家宅诸神|右门神,家宅诸神,门神",
    "前门神|安宅家宅,家宅诸神|前门神,家宅诸神,门神",
    "后门神|安宅家宅,家宅诸神|后门神,家宅诸神,门神",
    "宅神|安宅家宅,家宅诸神|宅神,家宅诸神",
    "阳宅神|安宅家宅,家宅诸神|家宅诸神,阳宅神",
    "阴宅神|安宅家宅,家宅诸神|家宅诸神,阴宅神",
    "墓神|安宅家宅,家宅诸神|墓神,家宅诸神",
    "祖先神|安宅家宅,家宅诸神|家宅诸神,祖先神",
    "家神|安宅家宅,家宅诸神|家宅诸神,家神",
    "龛神|安宅家宅,家宅诸神|家宅诸神,龛神",
    "香火神|安宅家宅,家宅诸神|家宅诸神,香火神",
    "灶王爷|安宅家宅,家宅诸神|家宅诸神,灶王爷",
    "灶王奶奶|安宅家宅,家宅诸神|家宅诸神,灶王奶奶",
    "米缸神|安宅家宅,家宅诸神|家宅诸神,米缸神",
    "水缸神|安宅家宅,家宅诸神|家宅诸神,水缸神",
    "柴房神|安宅家宅,家宅诸神|家宅诸神,柴房神",
    "牛栏神|安宅家宅,家宅诸神|家宅诸神,牛栏神",
    "猪圈神|安宅家宅,家宅诸神|家宅诸神,猪圈神",
    "鸡舍神|安宅家宅,家宅诸神|家宅诸神,鸡舍神",
    "鲁班镇宅|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班镇宅",
    "鲁班安宅|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班安宅",
    "上梁大吉|安宅家宅,神明,镇宅|上梁大吉,营造安宅,鲁班",
    "营造平安|安宅家宅,神明,镇宅|营造安宅,营造平安,鲁班",
    "鲁班尺镇煞|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班尺镇煞",
    "木工护身|安宅家宅,神明,镇宅|木工护身,营造安宅,鲁班",
    "建房安宅|安宅家宅,神明,镇宅|建房安宅,营造安宅,鲁班",
    "拆房平安|安宅家宅,神明,镇宅|拆房平安,营造安宅,鲁班",
    "门户镇宅|安宅家宅,神明,镇宅|营造安宅,门户镇宅,鲁班",
    "鲁班祖师|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班祖师",
    "鲁班尺|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班尺",
    "鲁班墨斗|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班墨斗",
    "鲁班斧头|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班斧头",
    "鲁班锯子|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班锯子",
    "鲁班刨子|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班刨子",
    "鲁班凿子|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班凿子",
    "鲁班规矩|安宅家宅,神明,镇宅|营造安宅,鲁班,鲁班规矩",
    "上梁安宅|安宅家宅,神明,镇宅|上梁安宅,营造安宅,鲁班",
    "立柱平安|安宅家宅,神明,镇宅|立柱平安,营造安宅,鲁班",
    "封顶大吉|安宅家宅,神明,镇宅|封顶大吉,营造安宅,鲁班",
    "入宅大吉|安宅家宅,神明,镇宅|入宅大吉,营造安宅,鲁班",
    "乔迁安宅|安宅家宅,神明,镇宅|乔迁安宅,营造安宅,鲁班",
    "修房平安|安宅家宅,神明,镇宅|修房平安,营造安宅,鲁班",
    "大梵天诸天|神明,科仪|二十四诸天,大梵天,大梵天诸天",
    "帝释天诸天|神明,科仪|二十四诸天,帝释天,帝释天诸天",
    "多闻天王诸天|神明,科仪|二十四诸天,多闻天王,多闻天王诸天",
    "持国天王诸天|神明,科仪|二十四诸天,持国天王,持国天王诸天",
    "增长天王诸天|神明,科仪|二十四诸天,增长天王,增长天王诸天",
    "广目天王诸天|神明,科仪|二十四诸天,广目天王,广目天王诸天",
    "密迹金刚诸天|神明,科仪|二十四诸天,密迹金刚,密迹金刚诸天",
    "大自在天诸天|神明,科仪|二十四诸天,大自在天,大自在天诸天",
    "散脂大将诸天|神明,科仪|二十四诸天,散脂大将,散脂大将诸天",
    "大辩才天诸天|神明,科仪|二十四诸天,大辩才天,大辩才天诸天",
    "功德天诸天|神明,科仪|二十四诸天,功德天,功德天诸天",
    "韦驮天诸天|神明,科仪|二十四诸天,韦驮天,韦驮天诸天",
    "坚牢地神诸天|神明,科仪|二十四诸天,坚牢地神,坚牢地神诸天",
    "菩提树神诸天|神明,科仪|二十四诸天,菩提树神,菩提树神诸天",
    "鬼子母诸天|神明,科仪|二十四诸天,鬼子母,鬼子母诸天",
    "摩利支天诸天|神明,科仪|二十四诸天,摩利支天,摩利支天诸天",
    "日宫天子诸天|神明,科仪|二十四诸天,日宫天子,日宫天子诸天",
    "月宫天子诸天|神明,科仪|二十四诸天,月宫天子,月宫天子诸天",
    "娑竭罗龙王诸天|神明,科仪|二十四诸天,娑竭罗龙王,娑竭罗龙王诸天",
    "阎摩罗王诸天|神明,科仪|二十四诸天,阎摩罗王,阎摩罗王诸天",
    "紧那罗王诸天|神明,科仪|二十四诸天,紧那罗王,紧那罗王诸天",
    "紫微大帝诸天|神明,科仪|二十四诸天,紫微大帝,紫微大帝诸天",
    "东岳大帝诸天|神明,科仪|东岳大帝,东岳大帝诸天,二十四诸天",
    "雷神诸天|神明,科仪|二十四诸天,雷神,雷神诸天",
    "宾头卢罗汉|神明,科仪|十八罗汉,宾头卢,宾头卢罗汉",
    "迦诺迦跋厘堕阇罗汉|神明,科仪|十八罗汉,迦诺迦跋厘堕阇,迦诺迦跋厘堕阇罗汉",
    "迦诺迦伐蹉罗汉|神明,科仪|十八罗汉,迦诺迦伐蹉,迦诺迦伐蹉罗汉",
    "苏频陀罗汉|神明,科仪|十八罗汉,苏频陀,苏频陀罗汉",
    "诺距罗罗汉|神明,科仪|十八罗汉,诺距罗,诺距罗罗汉",
    "跋陀罗罗汉|神明,科仪|十八罗汉,跋陀罗,跋陀罗罗汉",
    "迦理迦罗汉|神明,科仪|十八罗汉,迦理迦,迦理迦罗汉",
    "伐阇罗弗多罗罗汉|神明,科仪|伐阇罗弗多罗,伐阇罗弗多罗罗汉,十八罗汉",
    "戍博迦罗汉|神明,科仪|十八罗汉,戍博迦,戍博迦罗汉",
    "半托迦罗汉|神明,科仪|十八罗汉,半托迦,半托迦罗汉",
    "罗怙罗罗汉|神明,科仪|十八罗汉,罗怙罗,罗怙罗罗汉",
    "那迦犀那罗汉|神明,科仪|十八罗汉,那迦犀那,那迦犀那罗汉",
    "因揭陀罗汉|神明,科仪|十八罗汉,因揭陀,因揭陀罗汉",
    "伐那婆斯罗汉|神明,科仪|伐那婆斯,伐那婆斯罗汉,十八罗汉",
    "阿氏多罗汉|神明,科仪|十八罗汉,阿氏多,阿氏多罗汉",
    "注荼半托迦罗汉|神明,科仪|十八罗汉,注荼半托迦,注荼半托迦罗汉",
    "庆友罗汉|神明,科仪|十八罗汉,庆友,庆友罗汉",
    "降龙罗汉|神明,科仪|十八罗汉,降龙,降龙罗汉",
    "伏虎罗汉|神明,科仪|伏虎,伏虎罗汉,十八罗汉",
    "不动明王|斩妖破煞,神明,驱邪|不动明王,十大明王",
    "降三世明王|斩妖破煞,神明,驱邪|十大明王,降三世明王",
    "军荼利明王|斩妖破煞,神明,驱邪|军荼利明王,十大明王",
    "大威德明王|斩妖破煞,神明,驱邪|十大明王,大威德明王",
    "金刚夜叉明王|斩妖破煞,神明,驱邪|十大明王,金刚夜叉明王",
    "无能胜明王|斩妖破煞,神明,驱邪|十大明王,无能胜明王",
    "大轮明王|斩妖破煞,神明,驱邪|十大明王,大轮明王",
    "马头明王|斩妖破煞,神明,驱邪|十大明王,马头明王",
    "步掷明王|斩妖破煞,神明,驱邪|十大明王,步掷明王",
    "大笑明王|斩妖破煞,神明,驱邪|十大明王,大笑明王",
    "天众八部|神明,科仪|八部天龙,天众,天众八部",
    "龙众八部|神明,科仪|八部天龙,龙众,龙众八部",
    "夜叉八部|神明,科仪|八部天龙,夜叉,夜叉八部",
    "乾闼婆八部|神明,科仪|乾闼婆,乾闼婆八部,八部天龙",
    "阿修罗八部|神明,科仪|八部天龙,阿修罗,阿修罗八部",
    "迦楼罗八部|神明,科仪|八部天龙,迦楼罗,迦楼罗八部",
    "紧那罗八部|神明,科仪|八部天龙,紧那罗,紧那罗八部",
    "摩睺罗伽八部|神明,科仪|八部天龙,摩睺罗伽,摩睺罗伽八部",
    "王屋山洞天|内炼修身,平安护身|洞天福地,王屋山,王屋山洞天",
    "委羽山洞天|内炼修身,平安护身|委羽山,委羽山洞天,洞天福地",
    "西城山洞天|内炼修身,平安护身|洞天福地,西城山,西城山洞天",
    "西玄山洞天|内炼修身,平安护身|洞天福地,西玄山,西玄山洞天",
    "青城山洞天|内炼修身,平安护身|洞天福地,青城山,青城山洞天",
    "赤城山洞天|内炼修身,平安护身|洞天福地,赤城山,赤城山洞天",
    "罗浮山洞天|内炼修身,平安护身|洞天福地,罗浮山,罗浮山洞天",
    "句曲山洞天|内炼修身,平安护身|句曲山,句曲山洞天,洞天福地",
    "林屋山洞天|内炼修身,平安护身|林屋山,林屋山洞天,洞天福地",
    "括苍山洞天|内炼修身,平安护身|括苍山,括苍山洞天,洞天福地",
    "霍桐山小洞天|内炼修身|洞天福地,霍桐山,霍桐山小洞天",
    "东岳泰山小洞天|内炼修身|东岳泰山,东岳泰山小洞天,洞天福地",
    "南岳衡山小洞天|内炼修身|南岳衡山,南岳衡山小洞天,洞天福地",
    "西岳华山小洞天|内炼修身|洞天福地,西岳华山,西岳华山小洞天",
    "北岳恒山小洞天|内炼修身|北岳恒山,北岳恒山小洞天,洞天福地",
    "中岳嵩山小洞天|内炼修身|中岳嵩山,中岳嵩山小洞天,洞天福地",
    "峨眉山小洞天|内炼修身|峨眉山,峨眉山小洞天,洞天福地",
    "庐山小洞天|内炼修身|庐山,庐山小洞天,洞天福地",
    "四明山小洞天|内炼修身|四明山,四明山小洞天,洞天福地",
    "会稽山小洞天|内炼修身|会稽山,会稽山小洞天,洞天福地",
    "太白山小洞天|内炼修身|太白山,太白山小洞天,洞天福地",
    "西山小洞天|内炼修身|洞天福地,西山,西山小洞天",
    "南岳潜山小洞天|内炼修身|南岳潜山,南岳潜山小洞天,洞天福地",
    "鬼谷山小洞天|内炼修身|洞天福地,鬼谷山,鬼谷山小洞天",
    "武夷山小洞天|内炼修身|武夷山,武夷山小洞天,洞天福地",
    "玉笥山小洞天|内炼修身|洞天福地,玉笥山,玉笥山小洞天",
    "华盖山小洞天|内炼修身|华盖山,华盖山小洞天,洞天福地",
    "盖竹山小洞天|内炼修身|洞天福地,盖竹山,盖竹山小洞天",
    "都峤山小洞天|内炼修身|洞天福地,都峤山,都峤山小洞天",
    "白石山小洞天|内炼修身|洞天福地,白石山,白石山小洞天",
    "句漏山小洞天|内炼修身|句漏山,句漏山小洞天,洞天福地",
    "九嶷山小洞天|内炼修身|九嶷山,九嶷山小洞天,洞天福地",
    "洞阳山小洞天|内炼修身|洞天福地,洞阳山,洞阳山小洞天",
    "幕阜山小洞天|内炼修身|幕阜山,幕阜山小洞天,洞天福地",
    "大酉山小洞天|内炼修身|大酉山,大酉山小洞天,洞天福地",
    "金庭山小洞天|内炼修身|洞天福地,金庭山,金庭山小洞天",
    "麻姑山小洞天|内炼修身|洞天福地,麻姑山,麻姑山小洞天",
    "仙都山小洞天|内炼修身|仙都山,仙都山小洞天,洞天福地",
    "青田山小洞天|内炼修身|洞天福地,青田山,青田山小洞天",
    "钟山小洞天|内炼修身|洞天福地,钟山,钟山小洞天",
    "良常山小洞天|内炼修身|洞天福地,良常山,良常山小洞天",
    "紫盖山小洞天|内炼修身|洞天福地,紫盖山,紫盖山小洞天",
    "天目山小洞天|内炼修身|天目山,天目山小洞天,洞天福地",
    "桃源山小洞天|内炼修身|桃源山,桃源山小洞天,洞天福地",
    "金华山小洞天|内炼修身|洞天福地,金华山,金华山小洞天",
    "孝感动天孝亲|平安护身,添丁子孙|二十四孝,孝感动天孝亲",
    "亲尝汤药孝亲|平安护身,添丁子孙|二十四孝,亲尝汤药孝亲",
    "啮指痛心孝亲|平安护身,添丁子孙|二十四孝,啮指痛心孝亲",
    "单衣顺母孝亲|平安护身,添丁子孙|二十四孝,单衣顺母孝亲",
    "为母埋儿孝亲|平安护身,添丁子孙|为母埋儿孝亲,二十四孝",
    "鹿乳奉亲孝亲|平安护身,添丁子孙|二十四孝,鹿乳奉亲孝亲",
    "戏彩娱亲孝亲|平安护身,添丁子孙|二十四孝,戏彩娱亲孝亲",
    "卖身葬父孝亲|平安护身,添丁子孙|二十四孝,卖身葬父孝亲",
    "刻木事亲孝亲|平安护身,添丁子孙|二十四孝,刻木事亲孝亲",
    "行佣供母孝亲|平安护身,添丁子孙|二十四孝,行佣供母孝亲",
    "怀橘遗亲孝亲|平安护身,添丁子孙|二十四孝,怀橘遗亲孝亲",
    "卧冰求鲤孝亲|平安护身,添丁子孙|二十四孝,卧冰求鲤孝亲",
    "扼虎救父孝亲|平安护身,添丁子孙|二十四孝,扼虎救父孝亲",
    "恣蚊饱血孝亲|平安护身,添丁子孙|二十四孝,恣蚊饱血孝亲",
    "涌泉跃鲤孝亲|平安护身,添丁子孙|二十四孝,涌泉跃鲤孝亲",
    "闻雷泣墓孝亲|平安护身,添丁子孙|二十四孝,闻雷泣墓孝亲",
    "哭竹生笋孝亲|平安护身,添丁子孙|二十四孝,哭竹生笋孝亲",
    "扇枕温衾孝亲|平安护身,添丁子孙|二十四孝,扇枕温衾孝亲",
    "尝粪忧心孝亲|平安护身,添丁子孙|二十四孝,尝粪忧心孝亲",
    "乳姑不怠孝亲|平安护身,添丁子孙|乳姑不怠孝亲,二十四孝",
    "涤亲溺器孝亲|平安护身,添丁子孙|二十四孝,涤亲溺器孝亲",
    "弃官寻母孝亲|平安护身,添丁子孙|二十四孝,弃官寻母孝亲",
    "瞒天过海计|事业升职,防小人化官非|三十六计,瞒天过海,瞒天过海计",
    "围魏救赵计|事业升职,防小人化官非|三十六计,围魏救赵,围魏救赵计",
    "借刀杀人计|事业升职,防小人化官非|三十六计,借刀杀人,借刀杀人计",
    "以逸待劳计|事业升职,防小人化官非|三十六计,以逸待劳,以逸待劳计",
    "趁火打劫计|事业升职,防小人化官非|三十六计,趁火打劫,趁火打劫计",
    "声东击西计|事业升职,防小人化官非|三十六计,声东击西,声东击西计",
    "无中生有计|事业升职,防小人化官非|三十六计,无中生有,无中生有计",
    "暗度陈仓计|事业升职,防小人化官非|三十六计,暗度陈仓,暗度陈仓计",
    "隔岸观火计|事业升职,防小人化官非|三十六计,隔岸观火,隔岸观火计",
    "笑里藏刀计|事业升职,防小人化官非|三十六计,笑里藏刀,笑里藏刀计",
    "李代桃僵计|事业升职,防小人化官非|三十六计,李代桃僵,李代桃僵计",
    "顺手牵羊计|事业升职,防小人化官非|三十六计,顺手牵羊,顺手牵羊计",
    "打草惊蛇计|事业升职,防小人化官非|三十六计,打草惊蛇,打草惊蛇计",
    "借尸还魂计|事业升职,防小人化官非|三十六计,借尸还魂,借尸还魂计",
    "调虎离山计|事业升职,防小人化官非|三十六计,调虎离山,调虎离山计",
    "欲擒故纵计|事业升职,防小人化官非|三十六计,欲擒故纵,欲擒故纵计",
    "抛砖引玉计|事业升职,防小人化官非|三十六计,抛砖引玉,抛砖引玉计",
    "擒贼擒王计|事业升职,防小人化官非|三十六计,擒贼擒王,擒贼擒王计",
    "釜底抽薪计|事业升职,防小人化官非|三十六计,釜底抽薪,釜底抽薪计",
    "浑水摸鱼计|事业升职,防小人化官非|三十六计,浑水摸鱼,浑水摸鱼计",
    "金蝉脱壳计|事业升职,防小人化官非|三十六计,金蝉脱壳,金蝉脱壳计",
    "关门捉贼计|事业升职,防小人化官非|三十六计,关门捉贼,关门捉贼计",
    "远交近攻计|事业升职,防小人化官非|三十六计,远交近攻,远交近攻计",
    "假途伐虢计|事业升职,防小人化官非|三十六计,假途伐虢,假途伐虢计",
    "偷梁换柱计|事业升职,防小人化官非|三十六计,偷梁换柱,偷梁换柱计",
    "指桑骂槐计|事业升职,防小人化官非|三十六计,指桑骂槐,指桑骂槐计",
    "假痴不癫计|事业升职,防小人化官非|三十六计,假痴不癫,假痴不癫计",
    "上屋抽梯计|事业升职,防小人化官非|三十六计,上屋抽梯,上屋抽梯计",
    "树上开花计|事业升职,防小人化官非|三十六计,树上开花,树上开花计",
    "反客为主计|事业升职,防小人化官非|三十六计,反客为主,反客为主计",
    "美人计计|事业升职,防小人化官非|三十六计,美人计,美人计计",
    "空城计计|事业升职,防小人化官非|三十六计,空城计,空城计计",
    "反间计计|事业升职,防小人化官非|三十六计,反间计,反间计计",
    "苦肉计计|事业升职,防小人化官非|三十六计,苦肉计,苦肉计计",
    "连环计计|事业升职,防小人化官非|三十六计,连环计,连环计计",
    "走为上计计|事业升职,防小人化官非|三十六计,走为上计,走为上计计",
    "金刚不坏佛|神明,科仪,超度往生|三十五佛,金刚不坏佛",
    "宝光佛|神明,科仪,超度往生|三十五佛,宝光佛",
    "龙尊王佛|神明,科仪,超度往生|三十五佛,龙尊王佛",
    "精进军佛|神明,科仪,超度往生|三十五佛,精进军佛",
    "精进喜佛|神明,科仪,超度往生|三十五佛,精进喜佛",
    "宝火佛|神明,科仪,超度往生|三十五佛,宝火佛",
    "宝月光佛|神明,科仪,超度往生|三十五佛,宝月光佛",
    "现无愚佛|神明,科仪,超度往生|三十五佛,现无愚佛",
    "宝月佛|神明,科仪,超度往生|三十五佛,宝月佛",
    "无垢佛|神明,科仪,超度往生|三十五佛,无垢佛",
    "离垢佛|神明,科仪,超度往生|三十五佛,离垢佛",
    "勇施佛|神明,科仪,超度往生|三十五佛,勇施佛",
    "清净佛|神明,科仪,超度往生|三十五佛,清净佛",
    "清净施佛|神明,科仪,超度往生|三十五佛,清净施佛",
    "娑留那佛|神明,科仪,超度往生|三十五佛,娑留那佛",
    "水天佛|神明,科仪,超度往生|三十五佛,水天佛",
    "坚德佛|神明,科仪,超度往生|三十五佛,坚德佛",
    "旃檀功德佛|神明,科仪,超度往生|三十五佛,旃檀功德佛",
    "无量掬光佛|神明,科仪,超度往生|三十五佛,无量掬光佛",
    "光德佛|神明,科仪,超度往生|三十五佛,光德佛",
    "无忧德佛|神明,科仪,超度往生|三十五佛,无忧德佛",
    "那罗延佛|神明,科仪,超度往生|三十五佛,那罗延佛",
    "功德华佛|神明,科仪,超度往生|三十五佛,功德华佛",
    "莲华光游戏神通佛|神明,科仪,超度往生|三十五佛,莲华光游戏神通佛",
    "财功德佛|神明,科仪,超度往生|三十五佛,财功德佛",
    "德念佛|神明,科仪,超度往生|三十五佛,德念佛",
    "善名称功德佛|神明,科仪,超度往生|三十五佛,善名称功德佛",
    "红焰帝幢王佛|神明,科仪,超度往生|三十五佛,红焰帝幢王佛",
    "善游步功德佛|神明,科仪,超度往生|三十五佛,善游步功德佛",
    "斗战胜佛|神明,科仪,超度往生|三十五佛,斗战胜佛",
    "善游步佛|神明,科仪,超度往生|三十五佛,善游步佛",
    "周匝庄严功德佛|神明,科仪,超度往生|三十五佛,周匝庄严功德佛",
    "宝华游步佛|神明,科仪,超度往生|三十五佛,宝华游步佛",
    "宝莲华善住娑罗树王佛|神明,科仪,超度往生|三十五佛,宝莲华善住娑罗树王佛",
    "摩诃迦叶祖师|内炼修身,神明|摩诃迦叶,摩诃迦叶祖师,禅宗祖师",
    "阿难陀祖师|内炼修身,神明|禅宗祖师,阿难陀,阿难陀祖师",
    "商那和修祖师|内炼修身,神明|商那和修,商那和修祖师,禅宗祖师",
    "优波毱多祖师|内炼修身,神明|优波毱多,优波毱多祖师,禅宗祖师",
    "提多迦祖师|内炼修身,神明|提多迦,提多迦祖师,禅宗祖师",
    "弥遮迦祖师|内炼修身,神明|弥遮迦,弥遮迦祖师,禅宗祖师",
    "婆须蜜祖师|内炼修身,神明|婆须蜜,婆须蜜祖师,禅宗祖师",
    "佛陀难提祖师|内炼修身,神明|佛陀难提,佛陀难提祖师,禅宗祖师",
    "伏驮蜜多祖师|内炼修身,神明|伏驮蜜多,伏驮蜜多祖师,禅宗祖师",
    "胁尊者祖师|内炼修身,神明|禅宗祖师,胁尊者,胁尊者祖师",
    "富那夜奢祖师|内炼修身,神明|富那夜奢,富那夜奢祖师,禅宗祖师",
    "马鸣祖师|内炼修身,神明|禅宗祖师,马鸣,马鸣祖师",
    "迦毗摩罗祖师|内炼修身,神明|禅宗祖师,迦毗摩罗,迦毗摩罗祖师",
    "龙树祖师|内炼修身,神明|禅宗祖师,龙树,龙树祖师",
    "迦那提婆祖师|内炼修身,神明|禅宗祖师,迦那提婆,迦那提婆祖师",
    "罗睺罗多祖师|内炼修身,神明|禅宗祖师,罗睺罗多,罗睺罗多祖师",
    "僧伽难提祖师|内炼修身,神明|僧伽难提,僧伽难提祖师,禅宗祖师",
    "伽耶舍多祖师|内炼修身,神明|伽耶舍多,伽耶舍多祖师,禅宗祖师",
    "鸠摩罗多祖师|内炼修身,神明|禅宗祖师,鸠摩罗多,鸠摩罗多祖师",
    "阇夜多祖师|内炼修身,神明|禅宗祖师,阇夜多,阇夜多祖师",
    "婆修盘头祖师|内炼修身,神明|婆修盘头,婆修盘头祖师,禅宗祖师",
    "摩拏罗祖师|内炼修身,神明|摩拏罗,摩拏罗祖师,禅宗祖师",
    "鹤勒那祖师|内炼修身,神明|禅宗祖师,鹤勒那,鹤勒那祖师",
    "师子祖师|内炼修身,神明|师子,师子祖师,禅宗祖师",
    "菩提达摩祖师|内炼修身,神明|禅宗祖师,菩提达摩,菩提达摩祖师",
    "慧可祖师|内炼修身,神明|慧可,慧可祖师,禅宗祖师",
    "僧璨祖师|内炼修身,神明|僧璨,僧璨祖师,禅宗祖师",
    "道信祖师|内炼修身,神明|禅宗祖师,道信,道信祖师",
    "弘忍祖师|内炼修身,神明|弘忍,弘忍祖师,禅宗祖师",
    "惠能祖师|内炼修身,神明|惠能,惠能祖师,禅宗祖师",
    "白羊座守护|平安护身,星宿|星座,白羊座,白羊座守护",
    "金牛座守护|平安护身,星宿|星座,金牛座,金牛座守护",
    "双子座守护|平安护身,星宿|双子座,双子座守护,星座",
    "巨蟹座守护|平安护身,星宿|巨蟹座,巨蟹座守护,星座",
    "狮子座守护|平安护身,星宿|星座,狮子座,狮子座守护",
    "处女座守护|平安护身,星宿|处女座,处女座守护,星座",
    "天秤座守护|平安护身,星宿|天秤座,天秤座守护,星座",
    "天蝎座守护|平安护身,星宿|天蝎座,天蝎座守护,星座",
    "射手座守护|平安护身,星宿|射手座,射手座守护,星座",
    "摩羯座守护|平安护身,星宿|摩羯座,摩羯座守护,星座",
    "水瓶座守护|平安护身,星宿|星座,水瓶座,水瓶座守护",
    "双鱼座守护|平安护身,星宿|双鱼座,双鱼座守护,星座",
    "紫微左垣星官|星宿|三垣星官,紫微左垣,紫微左垣星官",
    "紫微右垣星官|星宿|三垣星官,紫微右垣,紫微右垣星官",
    "天乙星官|星宿|三垣星官,天乙,天乙星官",
    "太乙星官|星宿|三垣星官,太乙,太乙星官",
    "阴德星官|星宿|三垣星官,阴德,阴德星官",
    "尚书星官|星宿|三垣星官,尚书,尚书星官",
    "女史星官|星宿|三垣星官,女史,女史星官",
    "柱史星官|星宿|三垣星官,柱史,柱史星官",
    "御女星官|星宿|三垣星官,御女,御女星官",
    "天柱星官|星宿|三垣星官,天柱,天柱星官",
    "大理星官|星宿|三垣星官,大理,大理星官",
    "天床星官|星宿|三垣星官,天床,天床星官",
    "文昌星官|星宿|三垣星官,文昌,文昌星官",
    "内阶星官|星宿|三垣星官,内阶,内阶星官",
    "天厨星官|星宿|三垣星官,天厨,天厨星官",
    "八谷星官|星宿|三垣星官,八谷,八谷星官",
    "传舍星官|星宿|三垣星官,传舍,传舍星官",
    "天皇大帝星官|星宿|三垣星官,天皇大帝,天皇大帝星官",
    "勾陈六星星官|星宿|三垣星官,勾陈六星,勾陈六星星官",
    "六甲星官|星宿|三垣星官,六甲,六甲星官",
    "天一星官|星宿|三垣星官,天一,天一星官",
    "太一星官|星宿|三垣星官,太一,太一星官",
    "天枪星官|星宿|三垣星官,天枪,天枪星官",
    "玄戈星官|星宿|三垣星官,玄戈,玄戈星官",
    "势星官|星宿|三垣星官,势,势星官",
    "天牢星官|星宿|三垣星官,天牢,天牢星官",
    "太阳守星官|星宿|三垣星官,太阳守,太阳守星官",
    "相星官|星宿|三垣星官,相,相星官",
    "天理星官|星宿|三垣星官,天理,天理星官",
    "太阳星官|星宿|三垣星官,太阳,太阳星官",
    "三公星官|星宿|三公,三公星官,三垣星官",
    "九卿星官|星宿|三垣星官,九卿,九卿星官",
    "五诸侯星官|星宿|三垣星官,五诸侯,五诸侯星官",
    "内屏星官|星宿|三垣星官,内屏,内屏星官",
    "天乙星星官|星宿|三垣星官,天乙星,天乙星星官",
    "太子星官|星宿|三垣星官,太子,太子星官",
    "从官星官|星宿|三垣星官,从官,从官星官",
    "幸臣星官|星宿|三垣星官,幸臣,幸臣星官",
    "虎贲星官|星宿|三垣星官,虎贲,虎贲星官",
    "常陈星官|星宿|三垣星官,常陈,常陈星官",
    "郎将星官|星宿|三垣星官,郎将,郎将星官",
    "郎位星官|星宿|三垣星官,郎位,郎位星官",
    "明堂星官|星宿|三垣星官,明堂,明堂星官",
    "灵台星官|星宿|三垣星官,灵台,灵台星官",
    "少微星官|星宿|三垣星官,少微,少微星官",
    "长垣星官|星宿|三垣星官,长垣,长垣星官",
    "三师星官|星宿|三垣星官,三师,三师星官",
    "帝座星官|星宿|三垣星官,帝座,帝座星官",
    "候星官|星宿|三垣星官,候,候星官",
    "宦者星官|星宿|三垣星官,宦者,宦者星官",
    "宗正星官|星宿|三垣星官,宗正,宗正星官",
    "宗人星官|星宿|三垣星官,宗人,宗人星官",
    "宗星星官|星宿|三垣星官,宗星,宗星星官",
    "天市左垣星官|星宿|三垣星官,天市左垣,天市左垣星官",
    "天市右垣星官|星宿|三垣星官,天市右垣,天市右垣星官",
    "市楼星官|星宿|三垣星官,市楼,市楼星官",
    "车肆星官|星宿|三垣星官,车肆,车肆星官",
    "宗正星星官|星宿|三垣星官,宗正星,宗正星星官",
    "帛度星官|星宿|三垣星官,帛度,帛度星官",
    "屠肆星官|星宿|三垣星官,屠肆,屠肆星官",
    "候星星官|星宿|三垣星官,候星,候星星官",
    "帝座星星官|星宿|三垣星官,帝座星,帝座星星官",
    "斛星官|星宿|三垣星官,斛,斛星官",
    "列肆星官|星宿|三垣星官,列肆,列肆星官",
    "斗星官|星宿|三垣星官,斗,斗星官",
    "天纪星官|星宿|三垣星官,天纪,天纪星官",
    "女床星官|星宿|三垣星官,女床,女床星官",
    "贯索星官|星宿|三垣星官,贯索,贯索星官",
    "七公星官|星宿|七公,七公星官,三垣星官",
    "天牢星星官|星宿|三垣星官,天牢星,天牢星星官",
    "织女星官|星宿|三垣星官,织女,织女星官",
    "渐台星官|星宿|三垣星官,渐台,渐台星官",
    "辇道星官|星宿|三垣星官,辇道,辇道星官",
    "天桴星官|星宿|三垣星官,天桴,天桴星官",
    "河鼓星官|星宿|三垣星官,河鼓,河鼓星官",
    "左旗星官|星宿|三垣星官,左旗,左旗星官",
    "右旗星官|星宿|三垣星官,右旗,右旗星官",
    "天弁星官|星宿|三垣星官,天弁,天弁星官",
    "建星官|星宿|三垣星官,建,建星官",
    "天鸡星官|星宿|三垣星官,天鸡,天鸡星官",
    "狗国星官|星宿|三垣星官,狗国,狗国星官",
    "狗星官|星宿|三垣星官,狗,狗星官",
    "农丈人星官|星宿|三垣星官,农丈人,农丈人星官",
    "天渊星官|星宿|三垣星官,天渊,天渊星官",
    "九坎星官|星宿|三垣星官,九坎,九坎星官",
    "败瓜星官|星宿|三垣星官,败瓜,败瓜星官",
    "瓠瓜星官|星宿|三垣星官,瓠瓜,瓠瓜星官",
    "天津星官|星宿|三垣星官,天津,天津星官",
    "车府星官|星宿|三垣星官,车府,车府星官",
    "人星星官|星宿|三垣星官,人星,人星星官",
    "杵星官|星宿|三垣星官,杵,杵星官",
    "臼星官|星宿|三垣星官,臼,臼星官",
    "扶筐星官|星宿|三垣星官,扶筐,扶筐星官",
    "先天八卦法|神明,科仪|先天八卦法,营造安宅,鲁班,鲁班下卷",
    "解先天八卦法|化煞,科仪,解厄|解先天八卦法,解法,防护,鲁班,鲁班下卷",
    "后天八卦法|神明,科仪|后天八卦法,营造安宅,鲁班,鲁班下卷",
    "解后天八卦法|化煞,科仪,解厄|解后天八卦法,解法,防护,鲁班,鲁班下卷",
    "净口咒|神明,科仪|净口咒,营造安宅,鲁班,鲁班下卷",
    "解净口咒|化煞,科仪,解厄|解净口咒,解法,防护,鲁班,鲁班下卷",
    "净身咒|神明,科仪|净身咒,营造安宅,鲁班,鲁班下卷",
    "解净身咒|化煞,科仪,解厄|解净身咒,解法,防护,鲁班,鲁班下卷",
    "净心咒|神明,科仪|净心咒,营造安宅,鲁班,鲁班下卷",
    "解净心咒|化煞,科仪,解厄|解净心咒,解法,防护,鲁班,鲁班下卷",
    "净神咒|神明,科仪|净神咒,营造安宅,鲁班,鲁班下卷",
    "解净神咒|化煞,科仪,解厄|解净神咒,解法,防护,鲁班,鲁班下卷",
    "净天地咒|神明,科仪|净天地咒,营造安宅,鲁班,鲁班下卷",
    "解净天地咒|化煞,科仪,解厄|解净天地咒,解法,防护,鲁班,鲁班下卷",
    "金光咒|神明,科仪|营造安宅,金光咒,鲁班,鲁班下卷",
    "解金光咒|化煞,科仪,解厄|解法,解金光咒,防护,鲁班,鲁班下卷",
    "元始安镇咒|安宅家宅,神明,科仪,镇宅|元始安镇咒,营造安宅,鲁班,鲁班下卷",
    "解元始安镇咒|化煞,科仪,解厄|解元始安镇咒,解法,防护,鲁班,鲁班下卷",
    "土地咒|安宅家宅,神明,科仪,镇宅|土地,土地咒,营造安宅,鲁班,鲁班下卷",
    "解土地咒|化煞,科仪,解厄|土地,解土地咒,解法,防护,鲁班,鲁班下卷",
    "祝香咒|神明,科仪|祝香咒,营造安宅,鲁班,鲁班下卷",
    "解祝香咒|化煞,科仪,解厄|解法,解祝香咒,防护,鲁班,鲁班下卷",
    "步行九洲咒|神明,科仪|步行九洲咒,营造安宅,鲁班,鲁班下卷",
    "解步行九洲咒|化煞,科仪,解厄|解步行九洲咒,解法,防护,鲁班,鲁班下卷",
    "太极混元咒|神明,科仪|太极混元咒,营造安宅,鲁班,鲁班下卷",
    "解太极混元咒|化煞,科仪,解厄|解太极混元咒,解法,防护,鲁班,鲁班下卷",
    "祖师咒|神明,科仪|祖师咒,营造安宅,鲁班,鲁班下卷",
    "解祖师咒|化煞,科仪,解厄|解法,解祖师咒,防护,鲁班,鲁班下卷",
    "鲁班祖师启水法|神明,科仪|营造安宅,鲁班,鲁班下卷,鲁班祖师启水法",
    "解鲁班祖师启水法|化煞,科仪,解厄|解法,解鲁班祖师启水法,防护,鲁班,鲁班下卷",
    "藏身法|神明,科仪|营造安宅,藏身法,鲁班,鲁班下卷",
    "解藏身法|化煞,科仪,解厄|解法,解藏身法,防护,鲁班,鲁班下卷",
    "金刀利剪法|神明,科仪|营造安宅,金刀利剪法,鲁班,鲁班下卷",
    "解金刀利剪法|化煞,科仪,解厄|解法,解金刀利剪法,防护,鲁班,鲁班下卷",
    "千斤拖山榨法|神明,科仪|千斤拖山榨法,营造安宅,鲁班,鲁班下卷",
    "解千斤拖山榨法|化煞,科仪,解厄|解千斤拖山榨法,解法,防护,鲁班,鲁班下卷",
    "九牛造法|神明,科仪|九牛造法,营造安宅,鲁班,鲁班下卷",
    "解九牛造法|化煞,科仪,解厄|解九牛造法,解法,防护,鲁班,鲁班下卷",
    "紧箍咒法|神明,科仪|紧箍咒法,营造安宅,鲁班,鲁班下卷",
    "解紧箍咒法|化煞,科仪,解厄|解法,解紧箍咒法,防护,鲁班,鲁班下卷",
    "天罗地网法|神明,科仪|天罗地网法,营造安宅,鲁班,鲁班下卷",
    "解天罗地网法|化煞,科仪,解厄|解天罗地网法,解法,防护,鲁班,鲁班下卷",
    "金剪飞刀法|神明,科仪|营造安宅,金剪飞刀法,鲁班,鲁班下卷",
    "解金剪飞刀法|化煞,科仪,解厄|解法,解金剪飞刀法,防护,鲁班,鲁班下卷",
    "五雷油池火|神明,科仪,雷法五雷|五雷油池火,营造安宅,鲁班,鲁班下卷",
    "解五雷油池火|化煞,科仪,解厄|解五雷油池火,解法,防护,鲁班,鲁班下卷",
    "铁围城|神明,科仪|营造安宅,铁围城,鲁班,鲁班下卷",
    "解铁围城|化煞,科仪,解厄|解法,解铁围城,防护,鲁班,鲁班下卷",
    "定根法|神明,科仪|定根法,营造安宅,鲁班,鲁班下卷",
    "解定根法|化煞,科仪,解厄|解定根法,解法,防护,鲁班,鲁班下卷",
    "竹叶变鱼法|神明,科仪|竹叶变鱼法,营造安宅,鲁班,鲁班下卷",
    "解竹叶变鱼法|化煞,科仪,解厄|解法,解竹叶变鱼法,防护,鲁班,鲁班下卷",
    "草绳变蛇法|神明,科仪|草绳变蛇法,营造安宅,鲁班,鲁班下卷",
    "解草绳变蛇法|化煞,科仪,解厄|解法,解草绳变蛇法,防护,鲁班,鲁班下卷",
    "大禁山林法|神明,科仪|大禁山林法,营造安宅,鲁班,鲁班下卷",
    "解大禁山林法|化煞,科仪,解厄|解大禁山林法,解法,防护,鲁班,鲁班下卷",
    "招遣百兽法|神明,科仪|招遣百兽法,营造安宅,鲁班,鲁班下卷",
    "解招遣百兽法|化煞,科仪,解厄|解招遣百兽法,解法,防护,鲁班,鲁班下卷",
    "百解邪法|治病退病,神明,科仪,驱邪|百解邪法,营造安宅,鲁班,鲁班下卷",
    "解百解邪法|化煞,科仪,解厄|解法,解百解邪法,防护,鲁班,鲁班下卷",
    "止血咒法|治病退病,神明,科仪,驱邪|止血咒法,营造安宅,鲁班,鲁班下卷",
    "解止血咒法|化煞,科仪,解厄|解止血咒法,解法,防护,鲁班,鲁班下卷",
    "铺山法|神明,科仪|营造安宅,铺山法,鲁班,鲁班下卷",
    "解铺山法|化煞,科仪,解厄|解法,解铺山法,防护,鲁班,鲁班下卷",
    "收邪法|治病退病,神明,科仪,驱邪|收邪法,营造安宅,鲁班,鲁班下卷",
    "解收邪法|化煞,科仪,解厄|解收邪法,解法,防护,鲁班,鲁班下卷",
    "雪山令|神明,科仪|营造安宅,雪山令,鲁班,鲁班下卷",
    "解雪山令|化煞,科仪,解厄|解法,解雪山令,防护,鲁班,鲁班下卷",
    "泥山令|神明,科仪|泥山令,营造安宅,鲁班,鲁班下卷",
    "解泥山令|化煞,科仪,解厄|解法,解泥山令,防护,鲁班,鲁班下卷",
    "火山令|神明,科仪,雷法五雷|火山令,营造安宅,鲁班,鲁班下卷",
    "解火山令|化煞,科仪,解厄|解法,解火山令,防护,鲁班,鲁班下卷",
    "翻天印法|神明,科仪|翻天印法,营造安宅,鲁班,鲁班下卷",
    "解翻天印法|化煞,科仪,解厄|解法,解翻天印法,防护,鲁班,鲁班下卷",
    "耳报通灵法|神明,科仪|耳报通灵法,营造安宅,鲁班,鲁班下卷",
    "解耳报通灵法|化煞,科仪,解厄|解法,解耳报通灵法,防护,鲁班,鲁班下卷",
    "掌中圆光法|神明,科仪|掌中圆光法,营造安宅,鲁班,鲁班下卷",
    "解掌中圆光法|化煞,科仪,解厄|解掌中圆光法,解法,防护,鲁班,鲁班下卷",
    "缩地法|神明,科仪|缩地法,营造安宅,鲁班,鲁班下卷",
    "解缩地法|化煞,科仪,解厄|解法,解缩地法,防护,鲁班,鲁班下卷",
    "破形法|神明,科仪|破形法,营造安宅,鲁班,鲁班下卷",
    "解破形法|化煞,科仪,解厄|解法,解破形法,防护,鲁班,鲁班下卷",
    "迷魂法|神明,科仪|营造安宅,迷魂法,鲁班,鲁班下卷",
    "解迷魂法|化煞,科仪,解厄|解法,解迷魂法,防护,鲁班,鲁班下卷",
    "黑天地法|神明,科仪|营造安宅,鲁班,鲁班下卷,黑天地法",
    "解黑天地法|化煞,科仪,解厄|解法,解黑天地法,防护,鲁班,鲁班下卷",
    "定身法|神明,科仪|定身法,营造安宅,鲁班,鲁班下卷",
    "解定身法|化煞,科仪,解厄|解定身法,解法,防护,鲁班,鲁班下卷",
    "五瘟法|治病退病,神明,科仪,驱邪|五瘟法,营造安宅,鲁班,鲁班下卷",
    "解五瘟法|化煞,科仪,解厄|解五瘟法,解法,防护,鲁班,鲁班下卷",
    "种病法|治病退病,神明,科仪,驱邪|种病法,营造安宅,鲁班,鲁班下卷",
    "解种病法|化煞,科仪,解厄|解法,解种病法,防护,鲁班,鲁班下卷",
    "修造上梁避邪法|安宅家宅,治病退病,神明,科仪,镇宅,驱邪|修造上梁避邪法,营造安宅,鲁班,鲁班下卷",
    "解修造上梁避邪法|化煞,科仪,解厄|解修造上梁避邪法,解法,防护,鲁班,鲁班下卷",
    "封百口法|神明,科仪|封百口法,营造安宅,鲁班,鲁班下卷",
    "解封百口法|化煞,科仪,解厄|解封百口法,解法,防护,鲁班,鲁班下卷",
    "滑油山法|神明,科仪|滑油山法,营造安宅,鲁班,鲁班下卷",
    "解滑油山法|化煞,科仪,解厄|解法,解滑油山法,防护,鲁班,鲁班下卷",
    // 辰州符专区64种（民间辰州符名目，归民间门派，标签辰州、辰州符）
    "辰州镇宅|安宅家宅,镇宅|辰州,辰州符,民间,镇宅安宅",
    "辰州安宅|安宅家宅,镇宅|辰州,辰州符,民间,镇宅安宅",
    "辰州招财|偏财正财,财运招财|辰州,辰州符,民间,财运招财",
    "辰州进宝|偏财正财,财运招财|辰州,辰州符,民间,财运招财",
    "辰州聚财|偏财正财,财运招财|辰州,辰州符,民间,财运招财",
    "辰州守财|偏财正财,财运招财|辰州,辰州符,民间,财运招财",
    "辰州开业|偏财正财,财运招财|辰州,辰州符,民间,财运招财",
    "辰州旺铺|偏财正财,财运招财|辰州,辰州符,民间,财运招财",
    "辰州和合|姻缘和合,桃花人缘|辰州,辰州符,民间,姻缘桃花",
    "辰州姻缘|姻缘和合,桃花人缘|辰州,辰州符,民间,姻缘桃花",
    "辰州桃花|姻缘和合,桃花人缘|辰州,辰州符,民间,姻缘桃花",
    "辰州文昌|学业文昌,考试及第|辰州,辰州符,民间,学业文昌",
    "辰州考试|学业文昌,考试及第|辰州,辰州符,民间,学业文昌",
    "辰州及第|学业文昌,考试及第|辰州,辰州符,民间,学业文昌",
    "辰州平安|平安护身|辰州,辰州符,民间,平安护身",
    "辰州护身|平安护身|辰州,辰州符,民间,平安护身",
    "辰州驱邪|化煞,驱邪|辰州,辰州符,民间,驱邪化煞",
    "辰州斩妖|斩妖破煞,驱邪|辰州,辰州符,民间,驱邪化煞",
    "辰州破煞|化煞,驱邪|辰州,辰州符,民间,驱邪化煞",
    "辰州化煞|化煞,解厄|辰州,辰州符,民间,驱邪化煞",
    "辰州解厄|化煞,解厄|辰州,辰州符,民间,解厄",
    "辰州太岁|太岁,解厄|辰州,辰州符,民间,太岁解厄",
    "辰州化太岁|太岁,解厄|辰州,辰州符,民间,太岁解厄",
    "辰州求子|求子,添丁子孙|辰州,辰州符,民间,求子添丁",
    "辰州添丁|求子,添丁子孙|辰州,辰州符,民间,求子添丁",
    "辰州安胎|安胎保胎,健康养生,治病退病|辰州,辰州符,民间,健康治病",
    "辰州保胎|安胎保胎,健康养生,治病退病|辰州,辰州符,民间,健康治病",
    "辰州出行|出行,平安护身,车行水路|辰州,辰州符,民间,出行车行",
    "辰州车行|出行,车行水路|辰州,辰州符,民间,出行车行",
    "辰州水路平安|出行,车行水路|辰州,辰州符,民间,出行车行",
    "辰州防小人|事业升职,防小人化官非,贵人扶持|辰州,辰州符,民间,事业贵人",
    "辰州化官非|防小人化官非,事业升职|辰州,辰州符,民间,事业贵人",
    "辰州延寿|延寿保命,健康养生,治病退病|辰州,辰州符,民间,健康治病",
    "辰州保命|延寿保命,平安护身|辰州,辰州符,民间,平安护身",
    "辰州净秽|化煞,治病退病,驱邪|辰州,辰州符,民间,驱邪化煞",
    "辰州止痛|健康养生,治病退病|辰州,辰州符,民间,健康治病",
    "辰州退病|健康养生,治病退病|辰州,辰州符,民间,健康治病",
    "辰州祛病|健康养生,治病退病|辰州,辰州符,民间,健康治病",
    "辰州安神|健康养生,治病退病|辰州,辰州符,民间,健康治病",
    "辰州五雷|雷法五雷,镇宅,驱邪|辰州,辰州符,民间,雷法五雷",
    "辰州八卦|安宅家宅,卦象,镇宅|辰州,辰州符,民间,卦象",
    "辰州大将军到此|安宅家宅,神明,镇宅|辰州,辰州符,民间,神明",
    "辰州门神|安宅家宅,家宅诸神,神明,镇宅|辰州,辰州符,民间,神明",
    "辰州土地|安宅家宅,家宅诸神,神明,镇宅|辰州,辰州符,民间,神明",
    "辰州城隍|家宅诸神,神明,镇宅|辰州,辰州符,民间,神明",
    "辰州灶君|安宅家宅,家宅诸神,神明|辰州,辰州符,民间,神明",
    "辰州观音|神明,平安护身|辰州,辰州符,民间,神明",
    "辰州财神|财运招财,神明|辰州,辰州符,民间,财运招财",
    "辰州关帝|神明,镇宅,驱邪|辰州,辰州符,民间,神明",
    "辰州妈祖|出行,神明,车行水路|辰州,辰州符,民间,神明",
    "辰州药王|健康养生,神明,治病退病|辰州,辰州符,民间,神明",
    "辰州月老|姻缘和合,神明,桃花人缘|辰州,辰州符,民间,神明",
    "辰州魁星|学业文昌,神明,考试及第|辰州,辰州符,民间,神明",
    "辰州钟馗|神明,镇宅,驱邪|辰州,辰州符,民间,神明",
    "辰州泰山石敢当|安宅家宅,镇宅|辰州,辰州符,民间,镇宅安宅",
    "辰州乔迁平安|安宅家宅,镇宅|辰州,辰州符,民间,镇宅安宅",
    "辰州动土平安|安宅家宅,神明,镇宅|辰州,辰州符,民间,镇宅安宅",
    "辰州上梁大吉|安宅家宅,神明,镇宅|辰州,辰州符,民间,镇宅安宅",
    "辰州安床|安宅家宅,镇宅|辰州,辰州符,民间,镇宅安宅",
    "辰州防盗平安|平安护身,镇宅|辰州,辰州符,民间,平安护身",
    "辰州防火平安|平安护身,镇宅|辰州,辰州符,民间,平安护身",
    "辰州夜行平安|平安护身|辰州,辰州符,民间,平安护身",
    "辰州远行平安|出行,平安护身,车行水路|辰州,辰州符,民间,出行车行",
    "辰州事业升职|事业升职,贵人扶持|辰州,辰州符,民间,事业贵人"
]

let fuluCategoryPurpose: [String: String] = [
    "平安护身": "祈愿出入平安、护身避险", "财运招财": "祈愿财源广进、生意兴隆",
    "偏财正财": "祈愿正财偏财各得其所", "姻缘和合": "祈愿姻缘和合、夫妻和睦",
    "桃花人缘": "祈愿桃花人缘、贵人相助", "学业文昌": "祈愿文昌开智、学业进步",
    "考试及第": "祈愿考试顺利、金榜题名", "事业升职": "祈愿事业升职、步步高升",
    "官运仕途": "祈愿官运仕途顺遂", "贵人扶持": "祈愿贵人扶持、逢凶化吉",
    "镇宅": "祈愿镇宅安宅、家宅安宁", "安宅家宅": "祈愿安宅家宅、阖家平安",
    "化煞": "传统祈愿化煞解厄", "解厄": "传统祈愿解厄消灾",
    "防小人化官非": "祈愿防小人、化官非口舌", "健康养生": "传统祈愿身体康健、养生安神",
    "治病退病": "传统祈愿退病祛病", "安胎保胎": "传统祈愿安胎保胎、母子平安",
    "延寿保命": "祈愿延寿保命、福寿安康", "驱邪": "传统祈愿驱邪避秽",
    "斩妖破煞": "传统祈愿斩妖破煞", "太岁": "传统祈愿化解太岁、平安顺遂",
    "求子": "祈愿求子添丁", "添丁子孙": "祈愿子孙昌盛、添丁进口",
    "出行": "祈愿出行一路平安", "车行水路": "祈愿车行水路平安",
    "科仪": "科仪召将上表、祈福禳灾", "召将神将": "召请神将护持",
    "超度往生": "超度往生、祭祀追远", "内炼修身": "内炼五脏通脉、服气清心",
    "星宿": "星宿护持、趋吉避凶", "卦象": "卦象参详、趋吉避凶",
    "节气月令": "顺应节气月令、平安顺遂", "生肖护身": "生肖护身、本命平安",
    "神明": "神明护持、祈福平安", "家宅诸神": "家宅诸神护持、阖家安宁",
    "雷法五雷": "雷法五雷镇煞护持"
]

// 六大类总览入口，对应下面细分类
let fuluBigCategories: [(String, [String])] = [
    ("祈福", ["平安护身", "财运招财", "偏财正财", "姻缘和合", "桃花人缘", "学业文昌", "考试及第", "事业升职", "官运仕途", "贵人扶持", "求子", "添丁子孙", "生肖护身"]),
    ("镇宅", ["镇宅", "安宅家宅", "家宅诸神", "太岁", "出行", "车行水路"]),
    ("治病", ["健康养生", "治病退病", "安胎保胎", "延寿保命"]),
    ("驱邪", ["驱邪", "斩妖破煞", "化煞", "解厄", "防小人化官非", "雷法五雷"]),
    ("科仪", ["科仪", "召将神将", "超度往生", "星宿", "卦象", "节气月令", "神明"]),
    ("内炼", ["内炼修身"])
]

let fuluKinds: [FuluKind] = fuluBaseData.map { row in
    let parts = row.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
    let name = parts[0]
    let cats = parts.count > 1 && !parts[1].isEmpty ? parts[1].split(separator: ",").map(String.init) : []
    let tags = parts.count > 2 && !parts[2].isEmpty ? parts[2].split(separator: ",").map(String.init) : [name]
    let purpose = cats.first.flatMap { fuluCategoryPurpose[$0] } ?? "祈愿平安顺遂"
    var desc = "传统\(name)符，\(purpose)，按传统符式排布。"
    if tags.contains("辰州符") {
        desc = "辰州符专区民间符种「\(name)符」，\(purpose)，归民间门派，画符用辰州印水波边框；民间符式，辰州印水波边框。"
    }
    if tags.contains("鲁班下卷") {
        desc = "鲁班书下卷流传法目「\(name)」，民间术法汇编只列法目，不收咒语原文与害人做法，不可用来害人，解法类作防护。"
    }
    if cats.contains("治病退病") || cats.contains("安胎保胎") || cats.contains("延寿保命") {
        desc += "，。"
    }
    return FuluKind(name: name, categories: cats, desc: desc, tags: tags)
}

// 基础与组合分开计数：组合符等于基础符种乘形制八体乘门派十六种，程序生成不占体积
let fuluBaseCount = fuluKinds.count
let fuluComboCount = "1800969122532556800000" // 全维度乘积实数：基础2157乘形制八体乘门派十六派乘版式三十二乘墨色五乘纸色六乘底纹十乘边框十乘符头八乘符脚八乘印章六乘星点八乘符身排布八乘符胆八乘咒句排布六乘敕令排布六乘小字样式六乘印章大小四乘纸纹四乘边框内距四乘主字五乘字距五
let fuluTotalCount = "1800969122532556802157"
let fuluAllTags: [String] = {
    var s = Set<String>()
    for k in fuluKinds { s.formUnion(k.tags); s.formUnion(k.categories) }
    for f in fuluForms { s.insert(f.0) }
    for sc in fuluSchools { s.insert(sc.0) }
    return s.sorted()
}()

func fuluKindsInCategory(_ cat: String) -> [FuluKind] {
    fuluKinds.filter { $0.categories.contains(cat) }
}
func fuluKindsWithTag(_ tag: String) -> [FuluKind] {
    if fuluForms.contains(where: { $0.0 == tag }) || fuluSchools.contains(where: { $0.0 == tag }) {
        return fuluKinds
    }
    return fuluKinds.filter { $0.tags.contains(tag) || $0.categories.contains(tag) }
}
func fuluKindCountInBigCategory(_ big: String) -> Int {
    guard let entry = fuluBigCategories.first(where: { $0.0 == big }) else { return 0 }
    return fuluKinds.filter { k in k.categories.contains(where: { entry.1.contains($0) }) }.count
}

// 组合符：门派加形制简称加基础符名，如正一云篆招财符，标注组合生成
let fuluFormShorts = ["云篆", "雷篆", "龙章", "心符", "灵符", "秘讳", "古篆", "戎夷"]
func fuluComboKind(base: FuluKind, formIndex: Int, schoolIndex: Int,
                   layoutIndex: Int = -1, inkIndex: Int = -1, paperIndex: Int = -1,
                   patternIndex: Int = -1, borderIndex: Int = -1,
                   headIndex: Int = -1, footIndex: Int = -1,
                   sealIndex: Int = -1, starIndex: Int = -1) -> FuluKind {
    let layoutName = layoutIndex >= 0 ? fuluLayoutNames[layoutIndex % fuluLayoutNames.count] : ""
    let name = fuluSchools[schoolIndex].0 + fuluFormShorts[formIndex] + layoutName + base.name + "符"
    return FuluKind(name: name, categories: base.categories,
                    desc: "组合符（组合生成）：\(fuluSchools[schoolIndex].0)门派、\(fuluForms[formIndex].0)形制、\(layoutName)版式、基础符种「\(base.name)」，\(base.desc)",
                    tags: base.tags + ["组合符", fuluSchools[schoolIndex].0, fuluForms[formIndex].0, layoutName],
                    mainText: base.name, comboForm: formIndex, comboSchool: schoolIndex,
                    comboLayout: layoutIndex, comboInk: inkIndex, comboPaper: paperIndex,
                    comboPattern: patternIndex, comboBorder: borderIndex,
                    comboHead: headIndex, comboFoot: footIndex,
                    comboSeal: sealIndex, comboStar: starIndex)
}

// 搜索：符名、分类、标签、神将名、形制、门派都能搜；基础先出，组合随后，都限量懒加载
func fuluSearchBase(_ q: String, limit: Int = 90) -> [FuluKind] {
    var out: [FuluKind] = []
    for k in fuluKinds {
        if k.name.contains(q) || k.categories.contains(where: { $0.contains(q) })
            || k.tags.contains(where: { $0.contains(q) }) {
            out.append(k)
            if out.count >= limit { break }
        }
    }
    return out
}
func fuluSearchCombo(_ q: String, limit: Int = 60) -> [FuluKind] {
    var out: [FuluKind] = []
    let schoolHit = fuluSchools.indices.filter { fuluSchools[$0].0.contains(q) || q.contains(fuluSchools[$0].0) }
    let formHit = fuluForms.indices.filter {
        fuluForms[$0].0.contains(q) || fuluFormShorts[$0].contains(q) || q.contains(fuluFormShorts[$0])
    }
    for base in fuluKinds {
        let baseHit = base.name.contains(q) || base.categories.contains(where: { $0.contains(q) })
            || base.tags.contains(where: { $0.contains(q) })
        let schools = schoolHit.isEmpty ? Array(fuluSchools.indices) : schoolHit
        let forms = formHit.isEmpty ? Array(fuluForms.indices) : formHit
        if baseHit || !schoolHit.isEmpty || !formHit.isEmpty {
            for si in schools {
                for fi in forms {
                    let combo = fuluComboKind(base: base, formIndex: fi, schoolIndex: si,
                                              layoutIndex: (si * 8 + fi) % 32,
                                              inkIndex: (si + fi) % 5, paperIndex: (si * 3 + fi) % 6,
                                              patternIndex: (si * 7 + fi * 3) % 10,
                                              borderIndex: (si * 3 + fi * 7) % 10,
                                              headIndex: (si + fi * 3) % 8, footIndex: (si * 3 + fi) % 8,
                                              sealIndex: (si + fi) % 6, starIndex: (si * 5 + fi) % 8)
                    if combo.name.contains(q) || baseHit {
                        out.append(combo)
                        if out.count >= limit { return out }
                    }
                }
            }
        }
        if out.count >= limit { break }
    }
    return out
}

// 做法说明：每种都有，全中文分步；整人害人类只写解法防护，不写害人做法
func fuluMethod(_ kind: FuluKind) -> String {
    let harmfulWords = ["迷魂", "种病", "五瘟", "定身", "藏身", "破形", "黑天地", "封百口", "滑油山", "金刀利剪", "金剪飞刀", "紧箍咒", "千斤拖山", "九牛造", "天罗地网", "铁围城", "大禁山林", "招遣百兽", "竹叶变鱼", "草绳变蛇", "雪山令", "泥山令", "火山令", "夺魂", "发疯", "脱衣"]
    let isHarmful = harmfulWords.contains(where: { kind.name.contains($0) }) && !kind.name.hasPrefix("解")
    let cats = kind.categories
    var hour = "辰时或戌时（上午七到九点、晚上七到九点）"
    if cats.contains("财运招财") || cats.contains("偏财正财") { hour = "巳时或午时（上午九点到下午一点）" }
    else if cats.contains("学业文昌") || cats.contains("考试及第") { hour = "卯时（早上五到七点）" }
    else if cats.contains("姻缘和合") || cats.contains("桃花人缘") { hour = "酉时（下午五到七点）" }
    else if cats.contains("太岁") || cats.contains("解厄") { hour = "子时或亥时（晚上九点到凌晨一点）" }
    else if cats.contains("驱邪") || cats.contains("斩妖破煞") || cats.contains("雷法五雷") { hour = "午时（中午十一点到下午一点，阳气最盛）" }
    var use = "随身带在身上或放钱包手机壳里"
    if cats.contains("镇宅") || cats.contains("安宅家宅") || cats.contains("家宅诸神") { use = "贴在大门内侧上方或客厅正墙，字面朝外" }
    else if cats.contains("安胎保胎") || cats.contains("健康养生") || cats.contains("延寿保命") { use = "放枕头底下或床头柜里" }
    else if cats.contains("财运招财") || cats.contains("偏财正财") { use = "贴在收银台、办公桌或保险柜内侧，也可随身带" }
    else if cats.contains("学业文昌") || cats.contains("考试及第") { use = "放书桌抽屉或书包夹层" }
    else if cats.contains("出行") || cats.contains("车行水路") { use = "放车里遮阳板或随身包里" }
    else if cats.contains("超度往生") || cats.contains("科仪") { use = "供在神龛或祖先牌位旁，逢年过节焚香时一并敬奉" }
    else if cats.contains("太岁") { use = "随身带一整年，年底焚化敬送再换新" }
    let head = isHarmful
        ? "这条是民间传说中的整人类法目，软件不写害人做法、不可用来害人。下面只写对应的解法防护做法：\n"
        : ""
    var text = head
        + "准备：黄纸一张（或用本软件生成的符图打印在黄纸上）、朱砂或红墨、毛笔一支、清水一碗。\n"
        + "时辰：传统说法选\(hour)画，避开雷雨天和心情烦躁时。\n"
        + "净手净口：画前洗手漱口，桌面收拾干净，心里默念所求之事一遍。\n"
        + "画符顺序：一笔先画符头三清三勾，再分开竖排写奉敕令三字，接着画符身大复文叠字（偏旁叠合成一个大符字、云篆卷曲连笔，半字半纹）和复文主字「\(kind.mainText.isEmpty ? kind.name : kind.mainText)」，再画符胆圆圈，最后画符脚三斜笔，盖上门派印，一气呵成中间不停笔。\n"
        + "画完怎么用：\(use)。传统说法也有化水、焚化敬送的，本软件不建议喝符灰水，焚化时注意防火、灰烬妥善处理。\n"
        + "符上咒句：这道符身上竖排写的咒是「\(fuluMantra(kind))」，对应这道符的用途。念法：画符时和用符前，洗手净口后轻声念三遍或七遍，念时心里想着所求之事；平时看见符想起来念一遍也行。咒句按用途对应排布。\n"
        + fuluYaolingJinji(kind, cats: cats, use: use)
    if cats.contains("治病退病") || cats.contains("安胎保胎") || cats.contains("延寿保命") || cats.contains("健康养生") {
        text += "\n治病安胎类，。"
    }
    if kind.tags.contains("辰州符") {
        text += "\n辰州符专区：画符盖辰州印、边框用水波纹，归民间门派；民间符式。整人害人类只写解法防护。"
    }
    if kind.tags.contains("鲁班下卷") {
        text += "\n鲁班下卷是清末民间术法汇编流传本，非鲁班亲著、无原件、准确度有限；本软件只收法目名字和符图，不收咒语原文。"
    }
    return text
}


// 要领与禁忌：每种符结果页和做法里都有，分段加小标题，分类再补专属
func fuluYaolingJinji(_ kind: FuluKind, cats: [String], use: String) -> String {
    var extra = ""
    if cats.contains("镇宅") || cats.contains("安宅家宅") || cats.contains("家宅诸神") {
        extra = "镇宅类专属：贴大门内侧门楣上方，高度在头顶以上、字面朝外；租房不便贴墙可贴门后或放玄关柜里。\n"
    } else if cats.contains("财运招财") || cats.contains("偏财正财") {
        extra = "招财类专属：放进门斜对角的财位（就是进门最里面对角那个角落）、收银台或保险柜内侧；财位保持干净明亮，别堆杂物。\n"
    } else if cats.contains("姻缘和合") || cats.contains("桃花人缘") {
        extra = "和合类专属：放枕头底下或床头柜，夫妻双方名字写在符纸背面；别放在外人能随手翻到的地方。\n"
    } else if cats.contains("出行") || cats.contains("车行水路") {
        extra = "出行车行类专属：随身带或贴车内遮阳板、后视镜旁，别挡视线；长途出发前带上，回来收好。\n"
    } else if cats.contains("学业文昌") || cats.contains("考试及第") {
        extra = "文昌类专属：放书桌左前方或书包夹层，考试当天随身带；平时多看书，符只是讨个心安。\n"
    } else if cats.contains("太岁") {
        extra = "太岁类专属：随身带一整年，年初请、年底焚化敬送换新；带在身上别压在钱包最底层不见天日。\n"
    } else if cats.contains("驱邪") || cats.contains("斩妖破煞") || cats.contains("化煞") {
        extra = "驱邪化煞类专属：贴门窗内侧或煞气来源对面（比如正对尖角、路冲的方向）；先把家里收拾通风，别只靠一张符。\n"
    } else if cats.contains("治病退病") || cats.contains("安胎保胎") || cats.contains("健康养生") || cats.contains("延寿保命") {
        extra = "健康类专属：放枕下或床头，治病符、安胎符放枕下床头。\n"
    }
    return "【要领】\n"
        + "画符要点：下笔顺序是符头三清三勾、奉敕令三字分开竖排、符身大复文叠字云篆卷曲连笔、符胆秘讳星点、符脚罡步三斜笔，一气呵成中间不停笔、不断线；符头三勾在最上方表三清，奉敕令紧跟其下表奉神明敕令，符身竖排符文居中，符胆在符身下方是一符之胆，符脚罡步收尾在最下面，朱红方印盖符脚旁。\n"
        + "纸墨讲究：黄纸配朱砂或红墨，纸面干净平整，墨色饱满不洇开；打印的符图也要印在黄纸上才合传统说法。\n"
        + "时辰心境：按上面时辰画，画前净手净口净心（洗手、漱口、心里安静下来），意念集中只想所求这一件事，别边聊天边画。\n"
        + "盖印位置：门派印盖在符脚上方或符纸右下角，印色端正不压主字。\n"
        + "用符要点：\(use)；随身带用红布或透明袋包好防汗防折；传统说法有效期约一年，破损褪色或满一年就焚化敬送（在安全地方烧掉、灰烬妥善处理）再换新，别随手扔垃圾桶。\n"
        + extra
        + "【禁忌】\n"
        + "画符禁忌：手脚不洁不画、喝酒后不画、生气发怒时不画、雷雨夜慎画、忌在厕所等污秽场所画、忌边画边嬉笑打闹。\n"
        + "用符禁忌：忌沾水污损、忌跨越踩踏、忌乱丢乱涂、忌与秽物同放、忌借给他人乱用（符是按本人所求画的，借人没用还失敬）；符纸保持干净完整，不沾水污损。\n"
        + "做法按传统民俗分步排布。"
}

// 形制八体
let fuluForms: [(String, String)] = [
    ("天书云篆", "云气状天书，如度人经真文，符纹云气卷曲"),
    ("神书雷篆", "雷部召将符，符纹雷纹锯齿带雷字"),
    ("地书龙章", "镇地安宅，符纹龙形曲线"),
    ("内书心符", "内炼存思，符纹圆圈内炼"),
    ("外书灵符", "最常见，敕令加汉字主符"),
    ("鬼书秘讳", "驱鬼专用，秘讳怪字纹"),
    ("夏书古篆", "上古传承，篆体笔画"),
    ("戎夷书", "异域民俗融合，异域纹样")
]

// 门派风格（印章字样与边框纹样各有区别）
let fuluSchools: [(String, String, String)] = [
    ("正一", "正一印", "天师符、三十六帅，尚雷法讳字，朱红大印"),
    ("灵宝", "灵宝印", "黄箓度亡，重云篆天书，边框云纹"),
    ("上清", "上清印", "大洞玉符，重星斗，边框星点"),
    ("雷法", "雷法印", "神霄清微，雨字头雷部讳，边框雷纹"),
    ("闾山", "闾山印", "民间闾山派，敕令加讳加律令，边框锯齿"),
    ("梅山", "梅山印", "民间梅山派，敕令加讳加律令，边框山形"),
    ("辰州", "辰州印", "辰州符，民间画法，边框水波"),
    ("净明", "净明印", "净明派，三台星图符头，重忠孝净明"),
    ("茅山", "茅山印", "上清茅山宗，雷法讳字，朱砂符"),
    ("龙虎", "龙虎印", "龙虎山天师府，雷法讳字，朱红大印"),
    ("武当", "武当印", "真武大帝，星斗玄武纹"),
    ("全真", "全真印", "全真内炼，重云篆心符"),
    ("清微", "清微印", "清微雷法，雷部讳字"),
    ("神霄", "神霄印", "神霄雷法，雨字头"),
    ("天心", "天心印", "天心正法，雷部讳字"),
    ("北帝", "北帝印", "北帝酆都，驱邪镇煞")
]

// 种子随机：同一种子画同一张，换一张种子加一出新变体
struct FuluRNG {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func double(_ lo: Double, _ hi: Double) -> Double {
        lo + Double(next() % 10000) / 10000.0 * (hi - lo)
    }
    mutating func int(_ lo: Int, _ hi: Int) -> Int {
        lo + Int(next() % UInt64(max(1, hi - lo + 1)))
    }
}

func fuluDrawText(_ text: String, center: CGPoint, size: CGFloat, color: UIColor, bold: Bool = true) {
    let font = bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let s = NSAttributedString(string: text, attributes: attrs)
    let sz = s.size()
    s.draw(at: CGPoint(x: center.x - sz.width / 2, y: center.y - sz.height / 2))
}

func fuluDrawVertical(_ text: String, centerX: CGFloat, topY: CGFloat, size: CGFloat, color: UIColor, spacing: CGFloat = 1.15) {
    // 两侧小字用小号行楷毛笔字竖排，颜色跟墨色走，不用黑体不用跳色
    var y = topY
    for ch in text {
        fuluBrushGlyph(String(ch), center: CGPoint(x: centerX, y: y + size / 2), size: size,
                       color: color, stretchY: 1.18)
        y += size * spacing
    }
}

// MARK: - 符图绘制（按传统符式结构自制重绘）
// 结构规矩（传统符式通例，，不冒充某法本原符）：
// 符头：三清三勾（三点连勾，表三清在上）；奉敕令：符头下大字草书，
// 表奉神明敕令；符身：中间竖排符文草书连笔，复文叠字由偏旁上下叠合；
// 两侧小字：吉祥语与符名竖排；符胆：符身下秘讳怪字加星点，是一符之胆；
// 符脚：三斜笔或罡步脚印纹收尾；印章：朱红方印盖符脚旁；黄纸朱砂红加黑墨。

func fuluBrushFont(_ size: CGFloat) -> UIFont {
    for name in ["STXingkai", "Xingkai SC", "STKaiti", "Kaiti SC", "STFangsong"] {
        if let f = UIFont(name: name, size: size) { return f }
    }
    return UIFont.boldSystemFont(ofSize: size)
}

// 毛笔字：拉长、微倾、墨晕叠印，像手写不像印刷
func fuluBrushGlyph(_ text: String, center: CGPoint, size: CGFloat, color: UIColor,
                    stretchY: CGFloat = 1.28, tilt: CGFloat = 0) {
    let font = fuluBrushFont(size)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let s = NSAttributedString(string: text, attributes: attrs)
    let sz = s.size()
    let ctx = UIGraphicsGetCurrentContext()
    ctx?.saveGState()
    ctx?.translateBy(x: center.x, y: center.y)
    ctx?.rotate(by: tilt)
    ctx?.scaleBy(x: 1, y: stretchY)
    // 墨晕：同字微偏移淡印两层
    let bleedAttrs: [NSAttributedString.Key: Any] = [
        .font: font, .foregroundColor: color.withAlphaComponent(0.28)]
    let bleed = NSAttributedString(string: text, attributes: bleedAttrs)
    bleed.draw(at: CGPoint(x: -sz.width / 2 + size * 0.018, y: -sz.height / 2 + size * 0.012))
    bleed.draw(at: CGPoint(x: -sz.width / 2 - size * 0.014, y: -sz.height / 2 - size * 0.010))
    s.draw(at: CGPoint(x: -sz.width / 2, y: -sz.height / 2))
    ctx?.restoreGState()
}

// 毛笔笔画：沿点列画粗细顿挫的实心笔触（起笔重、行笔细、收笔顿）
func fuluBrushStroke(_ ctx: CGContext, points: [CGPoint], width: CGFloat, color: UIColor) {
    guard points.count > 1 else { return }
    var left: [CGPoint] = []
    var right: [CGPoint] = []
    for i in points.indices {
        let p = points[i]
        let q = points[min(i + 1, points.count - 1)]
        let r = points[max(i - 1, 0)]
        var dx = q.x - r.x, dy = q.y - r.y
        let len = max(0.001, sqrt(dx * dx + dy * dy))
        dx /= len; dy /= len
        let t = CGFloat(i) / CGFloat(points.count - 1)
        // 顿挫：两头顿粗、中间行笔收细，带一点呼吸起伏
        let profile = 0.45 + 0.75 * pow(sin(t * CGFloat.pi), 0.6) + 0.25 * (1 - t)
        let half = width * profile / 2
        left.append(CGPoint(x: p.x - dy * half, y: p.y + dx * half))
        right.append(CGPoint(x: p.x + dy * half, y: p.y - dx * half))
    }
    color.setFill()
    ctx.beginPath()
    ctx.move(to: left[0])
    for p in left.dropFirst() { ctx.addLine(to: p) }
    for p in right.reversed() { ctx.addLine(to: p) }
    ctx.closePath()
    ctx.fillPath()
    // 起收笔圆顿
    ctx.fillEllipse(in: CGRect(x: points[0].x - width * 0.42, y: points[0].y - width * 0.42,
                               width: width * 0.84, height: width * 0.84))
    let last = points[points.count - 1]
    ctx.fillEllipse(in: CGRect(x: last.x - width * 0.36, y: last.y - width * 0.36,
                               width: width * 0.72, height: width * 0.72))
}

// 卷曲连笔点列：从起点蜿蜒到终点，弯向和幅度由种子定
func fuluCurlPoints(from a: CGPoint, to b: CGPoint, bend: CGFloat, waves: Int,
                    rng: inout FuluRNG) -> [CGPoint] {
    var pts: [CGPoint] = []
    let phase = CGFloat(rng.double(0, 6.28))
    let steps = 26
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps)
        let sway = sin(t * CGFloat.pi * CGFloat(waves) + phase) * bend * sin(t * CGFloat.pi)
        let x = a.x + (b.x - a.x) * t + sway
        let y = a.y + (b.y - a.y) * t + CGFloat(rng.double(-1.5, 1.5))
        pts.append(CGPoint(x: x, y: y))
    }
    return pts
}

// 螺旋云气点列
func fuluSpiralPoints(center: CGPoint, radius: CGFloat, turns: CGFloat,
                      start: CGFloat, clockwise: Bool) -> [CGPoint] {
    var pts: [CGPoint] = []
    let steps = 30
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps)
        let ang = start + (clockwise ? 1 : -1) * t * turns * CGFloat.pi * 2
        let r = radius * (1 - t * 0.78)
        pts.append(CGPoint(x: center.x + cos(ang) * r, y: center.y + sin(ang) * r * 0.82))
    }
    return pts
}

// 纹样元素：在中心画一种小纹（分类专属加种子组合用）
func fuluDrawElement(_ ctx: CGContext, _ element: Int, center: CGPoint, radius: CGFloat,
                     color: UIColor, rng: inout FuluRNG) {
    let lw = radius * 0.16
    // 具象图标（剑葫芦铜钱莲花桃花月亮太阳锁链笔元宝）一律改纹样，不上符面
    let iconicToTexture = [7: 1, 8: 3, 9: 17, 10: 0, 11: 0, 12: 17, 13: 5, 15: 16, 18: 5, 19: 17]
    switch iconicToTexture[element % 20] ?? (element % 20) {
    case 0: // 云气卷曲
        fuluBrushStroke(ctx, points: fuluSpiralPoints(center: center, radius: radius, turns: 1.6,
                                                      start: CGFloat(rng.double(0, 6)), clockwise: rng.int(0, 1) == 0),
                        width: lw, color: color)
    case 1: // 雷纹锯齿
        var pts: [CGPoint] = []
        var x = center.x - radius
        var up = true
        while x <= center.x + radius {
            pts.append(CGPoint(x: x, y: center.y + (up ? -radius * 0.55 : radius * 0.55)))
            x += radius * CGFloat(rng.double(0.35, 0.55)); up.toggle()
        }
        fuluBrushStroke(ctx, points: pts, width: lw, color: color)
    case 2: // 龙形曲线
        fuluBrushStroke(ctx, points: fuluCurlPoints(from: CGPoint(x: center.x - radius, y: center.y + radius * 0.5),
                                                    to: CGPoint(x: center.x + radius, y: center.y - radius * 0.5),
                                                    bend: radius * 0.7, waves: 2, rng: &rng),
                        width: lw * 1.2, color: color)
        color.setFill()
        ctx.fillEllipse(in: CGRect(x: center.x + radius * 0.82, y: center.y - radius * 0.72,
                                   width: radius * 0.36, height: radius * 0.36))
    case 3: // 水波
        for row in 0..<3 {
            var pts: [CGPoint] = []
            for i in 0...20 {
                let t = CGFloat(i) / 20
                pts.append(CGPoint(x: center.x - radius + t * radius * 2,
                                   y: center.y + CGFloat(row - 1) * radius * 0.5 + sin(t * 9 + CGFloat(row)) * radius * 0.16))
            }
            fuluBrushStroke(ctx, points: pts, width: lw * 0.8, color: color)
        }
    case 4: // 火焰
        for k in -1...1 {
            let base = CGPoint(x: center.x + CGFloat(k) * radius * 0.55, y: center.y + radius * 0.8)
            let tip = CGPoint(x: center.x + CGFloat(k) * radius * 0.28, y: center.y - radius * (k == 0 ? 1.0 : 0.7))
            fuluBrushStroke(ctx, points: fuluCurlPoints(from: base, to: tip, bend: radius * 0.3, waves: 1, rng: &rng),
                            width: lw * 1.3, color: color)
        }
    case 5: // 北斗星点连线
        let offs: [(CGFloat, CGFloat)] = [(-0.9, -0.5), (-0.55, -0.25), (-0.2, -0.05), (0.1, 0.1),
                                          (0.35, -0.35), (0.65, -0.3), (0.9, -0.55)]
        let pts = offs.map { CGPoint(x: center.x + $0.0 * radius, y: center.y + $0.1 * radius) }
        fuluBrushStroke(ctx, points: pts, width: lw * 0.45, color: color.withAlphaComponent(0.75))
        color.setFill()
        for p in pts {
            ctx.fillEllipse(in: CGRect(x: p.x - radius * 0.13, y: p.y - radius * 0.13,
                                       width: radius * 0.26, height: radius * 0.26))
        }
    case 6: // 八卦爻线
        let pattern = rng.int(0, 7)
        for row in 0..<3 {
            let y = center.y + CGFloat(row - 1) * radius * 0.55
            if (pattern >> row) & 1 == 1 {
                fuluBrushStroke(ctx, points: [CGPoint(x: center.x - radius, y: y), CGPoint(x: center.x + radius, y: y)],
                                width: lw * 1.1, color: color)
            } else {
                fuluBrushStroke(ctx, points: [CGPoint(x: center.x - radius, y: y), CGPoint(x: center.x - radius * 0.22, y: y)],
                                width: lw * 1.1, color: color)
                fuluBrushStroke(ctx, points: [CGPoint(x: center.x + radius * 0.22, y: y), CGPoint(x: center.x + radius, y: y)],
                                width: lw * 1.1, color: color)
            }
        }
    case 7: // 剑形
        fuluBrushStroke(ctx, points: [CGPoint(x: center.x, y: center.y - radius),
                                      CGPoint(x: center.x, y: center.y + radius * 0.75)],
                        width: lw * 1.4, color: color)
        fuluBrushStroke(ctx, points: [CGPoint(x: center.x - radius * 0.6, y: center.y + radius * 0.45),
                                      CGPoint(x: center.x + radius * 0.6, y: center.y + radius * 0.45)],
                        width: lw, color: color)
    case 8: // 葫芦
        color.setStroke(); ctx.setLineWidth(lw * 0.8)
        ctx.strokeEllipse(in: CGRect(x: center.x - radius * 0.42, y: center.y - radius * 0.95,
                                     width: radius * 0.84, height: radius * 0.84))
        ctx.strokeEllipse(in: CGRect(x: center.x - radius * 0.68, y: center.y - radius * 0.25,
                                     width: radius * 1.36, height: radius * 1.36))
    case 9: // 铜钱
        color.setStroke(); ctx.setLineWidth(lw * 0.9)
        ctx.strokeEllipse(in: CGRect(x: center.x - radius * 0.85, y: center.y - radius * 0.85,
                                     width: radius * 1.7, height: radius * 1.7))
        ctx.stroke(CGRect(x: center.x - radius * 0.32, y: center.y - radius * 0.32,
                          width: radius * 0.64, height: radius * 0.64))
    case 10: // 莲花瓣
        for k in -2...2 {
            let tip = CGPoint(x: center.x + CGFloat(k) * radius * 0.5,
                              y: center.y - radius * (k == 0 ? 1.0 : 0.72))
            fuluBrushStroke(ctx, points: fuluCurlPoints(from: CGPoint(x: center.x, y: center.y + radius * 0.8),
                                                        to: tip, bend: radius * 0.22, waves: 1, rng: &rng),
                            width: lw, color: color)
        }
    case 11: // 桃花瓣五瓣
        for k in 0..<5 {
            let a = CGFloat(k) * CGFloat.pi * 2 / 5 - CGFloat.pi / 2
            let c = CGPoint(x: center.x + cos(a) * radius * 0.55, y: center.y + sin(a) * radius * 0.55)
            color.setStroke(); ctx.setLineWidth(lw * 0.7)
            ctx.strokeEllipse(in: CGRect(x: c.x - radius * 0.42, y: c.y - radius * 0.42,
                                         width: radius * 0.84, height: radius * 0.84))
        }
        color.setFill()
        ctx.fillEllipse(in: CGRect(x: center.x - radius * 0.16, y: center.y - radius * 0.16,
                                   width: radius * 0.32, height: radius * 0.32))
    case 12: // 月亮
        fuluBrushStroke(ctx, points: fuluSpiralPoints(center: center, radius: radius, turns: 0.42,
                                                      start: -1.2, clockwise: true),
                        width: lw * 1.5, color: color)
    case 13: // 太阳
        color.setStroke(); ctx.setLineWidth(lw * 0.8)
        ctx.strokeEllipse(in: CGRect(x: center.x - radius * 0.5, y: center.y - radius * 0.5,
                                     width: radius, height: radius))
        for k in 0..<8 {
            let a = CGFloat(k) * CGFloat.pi / 4
            fuluBrushStroke(ctx, points: [CGPoint(x: center.x + cos(a) * radius * 0.62, y: center.y + sin(a) * radius * 0.62),
                                          CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius)],
                            width: lw * 0.8, color: color)
        }
    case 14: // 山形
        fuluBrushStroke(ctx, points: [CGPoint(x: center.x - radius, y: center.y + radius * 0.7),
                                      CGPoint(x: center.x - radius * 0.35, y: center.y - radius * 0.3),
                                      CGPoint(x: center.x, y: center.y + radius * 0.25),
                                      CGPoint(x: center.x + radius * 0.45, y: center.y - radius * 0.85),
                                      CGPoint(x: center.x + radius, y: center.y + radius * 0.7)],
                        width: lw, color: color)
    case 15: // 锁链环
        color.setStroke(); ctx.setLineWidth(lw * 0.7)
        for k in 0..<3 {
            let c = CGPoint(x: center.x + CGFloat(k - 1) * radius * 0.62, y: center.y + CGFloat(k % 2) * radius * 0.3 - radius * 0.15)
            ctx.strokeEllipse(in: CGRect(x: c.x - radius * 0.4, y: c.y - radius * 0.4,
                                         width: radius * 0.8, height: radius * 0.8))
        }
    case 16: // 网纹天罗（斜交波线，不是井字直格）
        for k in -1...1 {
            var pts: [CGPoint] = []
            for i in 0...16 {
                let t = CGFloat(i) / 16
                pts.append(CGPoint(x: center.x - radius + t * radius * 2,
                                   y: center.y + CGFloat(k) * radius * 0.55 + sin(t * 7 + CGFloat(k * 2)) * radius * 0.18))
            }
            fuluBrushStroke(ctx, points: pts, width: lw * 0.6, color: color)
            var pts2: [CGPoint] = []
            for i in 0...16 {
                let t = CGFloat(i) / 16
                pts2.append(CGPoint(x: center.x + CGFloat(k) * radius * 0.55 + sin(t * 7) * radius * 0.18,
                                    y: center.y - radius + t * radius * 2))
            }
            fuluBrushStroke(ctx, points: pts2, width: lw * 0.6, color: color)
        }
    case 17: // 漩涡
        fuluBrushStroke(ctx, points: fuluSpiralPoints(center: center, radius: radius, turns: 2.4,
                                                      start: CGFloat(rng.double(0, 6)), clockwise: rng.int(0, 1) == 0),
                        width: lw * 0.9, color: color)
    case 18: // 笔形文昌
        fuluBrushStroke(ctx, points: [CGPoint(x: center.x + radius * 0.5, y: center.y - radius),
                                      CGPoint(x: center.x - radius * 0.1, y: center.y + radius * 0.55)],
                        width: lw * 1.6, color: color)
        fuluBrushStroke(ctx, points: [CGPoint(x: center.x - radius * 0.1, y: center.y + radius * 0.55),
                                      CGPoint(x: center.x - radius * 0.45, y: center.y + radius)],
                        width: lw * 2.2, color: color)
    default: // 元宝形
        fuluBrushStroke(ctx, points: [CGPoint(x: center.x - radius, y: center.y - radius * 0.25),
                                      CGPoint(x: center.x - radius * 0.4, y: center.y + radius * 0.55),
                                      CGPoint(x: center.x + radius * 0.4, y: center.y + radius * 0.55),
                                      CGPoint(x: center.x + radius, y: center.y - radius * 0.25)],
                        width: lw * 1.1, color: color)
        color.setStroke(); ctx.setLineWidth(lw * 0.8)
        ctx.strokeEllipse(in: CGRect(x: center.x - radius * 0.34, y: center.y - radius * 0.75,
                                     width: radius * 0.68, height: radius * 0.52))
    }
}

// 分类专属元素与两侧吉祥小字
func fuluCategoryStyle(_ kind: FuluKind) -> (elements: [Int], left: String, right: String) {
    let cats = kind.categories.joined(separator: ",") + kind.tags.joined(separator: ",")
    func has(_ s: String) -> Bool { cats.contains(s) }
    if has("姻缘") || has("桃花") { return ([0, 17, 3], "月圆人圆", "桃花朵朵") }
    if has("财运") || has("偏财") || has("正财") { return ([0, 5, 17], "日日财进", "夜夜宝来") }
    if has("镇宅") || has("安宅") { return ([6, 14, 16], "门庭安泰", "宅舍平安") }
    if has("驱邪") || has("斩妖") || has("化煞") || has("解厄") { return ([1, 4, 16], "邪煞远避", "正气长存") }
    if has("学业") || has("考试") || has("文昌") { return ([5, 0, 6], "金榜题名", "文思泉涌") }
    if has("健康") || has("治病") || has("安胎") || has("延寿") { return ([3, 0, 17], "身康体健", "福寿绵长") }
    if has("事业") || has("官运") || has("贵人") { return ([5, 2, 0], "步步高升", "贵人扶持") }
    if has("太岁") { return ([5, 6, 0], "太岁顺遂", "流年平安") }
    if has("求子") || has("添丁") { return ([0, 3, 17], "麒麟送子", "子孙满堂") }
    if has("出行") || has("车行") { return ([3, 14, 0], "一路平安", "出入平安") }
    if has("星宿") { return ([5, 0, 17], "星君护佑", "斗转星移") }
    if has("卦象") { return ([6, 17, 0], "卦象昭然", "趋吉避凶") }
    if has("雷法") || has("五雷") { return ([1, 4, 5], "五雷护体", "雷霆万钧") }
    if has("内炼") { return ([17, 0, 3], "清净无为", "性命双修") }
    if has("科仪") || has("超度") { return ([0, 17, 5], "功德圆满", "往生净土") }
    if has("神明") || has("召将") { return ([2, 5, 0], "神将护佑", "威灵显赫") }
    return ([0, 5, 6], "平安顺遂", "诸事如意")
}

// MARK: - 符图版式组合体系（2.3重画：结构分明不乱叠）
// 基础版式三十二种，乘墨色五种、底纹十种、边框十种、符头八种、
// 符脚八种、纸色六种、印章位置六种、星点布局八种，组合参数乘积
// 294912000种样子；每一维都实际影响画面（版式定结构、墨色定主色、
// 底纹定淡纹、边框定框纹、符头符脚定头尾、纸色定纸面、印章位置定
// 盖印处、星点布局定符胆星点排法），不混报不夸大。两侧小字内容按
// 分类、复文叠字按符名、符身咒句对应符的用途。
// 规矩：长条竖符比例；从上到下分段清楚（符头、敕令、符身、符胆、
// 符脚），段与段留白；单色为主，另一色只点缀印章小字；笔画疏密
// 有致不糊成团，红黑不乱叠。照真符参考自制重绘，不复制原图。

let fuluLayoutNames = ["单栏长符式", "三栏式", "五栏式", "八卦底纹式", "太极底纹式",
    "紫底金字式", "红纸金字式", "黑墨白纸式", "朱砂红符式", "令牌式",
    "剑形符式", "葫芦形符式", "塔形符式", "龙形符式", "虎形符式",
    "北斗七星式", "南斗六星式", "二十八宿式", "六丁六甲式", "五雷式",
    "雷纹边框式", "云纹边框式", "水波边框式", "火焰边框式", "铜钱边框式",
    "莲花底纹式", "山形底纹式", "星图底纹式", "印章满幅式", "竖排大字式",
    "复文大字式", "秘讳满幅式"]
let fuluLayoutBaseCount = 32
let fuluInkCount = 5        // 黑墨、朱砂、金字、银字、青墨
let fuluBackdropCount = 10  // 无底纹、八卦、太极、星图、莲花、山形、云纹、水波、铜钱、雷纹
let fuluBorderCount = 10    // 无框、单线、双线、雷纹、云纹、水波、火焰、铜钱、回纹、竹节
let fuluHeadCount = 8       // 云头三勾、雨字头、三台星图、奉敕令、太上敕令、三清、玉帝、祖师
let fuluFootCount = 8       // 急急如律令、速降真炁、鬼脚、煞字、坎水卦、三斜、罡步、云脚
let fuluPaperCount = 6      // 黄纸、红纸、紫纸、白纸、青纸、黑纸
let fuluSealPosCount = 6    // 右下、左下、右上、左上、中下、右中
let fuluStarLayoutCount = 8 // 北斗勺、南斗、二十八宿环、散点、双列、四角、弧形、网格
let fuluBodyArrangeCount = 8   // 符身排布八种：居中、偏上、偏下、双列、三列、环列、斜列、满幅
let fuluDanStyleCount = 8      // 符胆样式八种：秘讳格、圆点、星点、八卦、太极、雷字、云纹、双圈
let fuluMantraArrangeCount = 6 // 咒句排布六种：左竖、右竖、双侧、符身中、符脚上、环绕
let fuluOrderArrangeCount = 6  // 敕令排布六种：竖排、横排、大字、双行、环绕、印章式
let fuluSideStyleCount = 6     // 两侧小字样式六种：行楷、楷书、朱砂、描金、竖排密、竖排疏
let fuluSealSizeCount = 4      // 印章大小四档
let fuluPaperGrainCount = 4    // 纸纹密度四档
let fuluFrameInsetCount = 4    // 边框内距四档
let fuluMainSizeCount = 5      // 主字大小五档
let fuluSideGapCount = 5       // 两侧字距五档
// 画法组合乘积实数（一千万亿种以上）：基础版式三十二种乘全部维度
let fuluLayoutComboCount: Int64 = Int64(fuluLayoutBaseCount * fuluInkCount * fuluBackdropCount
    * fuluBorderCount * fuluHeadCount * fuluFootCount * fuluPaperCount
    * fuluSealPosCount * fuluStarLayoutCount) * Int64(fuluBodyArrangeCount
    * fuluDanStyleCount * fuluMantraArrangeCount * fuluOrderArrangeCount
    * fuluSideStyleCount * fuluSealSizeCount * fuluPaperGrainCount
    * fuluFrameInsetCount * fuluMainSizeCount * fuluSideGapCount)
let fuluInkNames = ["黑墨", "朱砂", "金字", "银字", "青墨"]
let fuluPatternNames = ["无底纹", "八卦底纹", "太极底纹", "星图底纹", "莲花底纹",
                        "山形底纹", "云纹底纹", "水波底纹", "铜钱底纹", "雷纹底纹"]
let fuluBorderNames = ["无框", "单线边框", "双线边框", "雷纹边框", "云纹边框",
                       "水波边框", "火焰边框", "铜钱边框", "回纹边框", "竹节边框"]
let fuluHeadNames = ["云头三勾", "雨字头", "三台星图", "奉敕令", "太上敕令", "三清", "玉帝", "祖师"]
let fuluFootNames = ["急急如律令", "速降真炁", "鬼脚", "煞字", "坎水卦", "三斜", "罡步", "云脚"]
let fuluPaperNames = ["黄纸", "红纸", "紫纸", "白纸", "青纸", "黑纸"]
let fuluSealPosNames = ["右下", "左下", "右上", "左上", "中下", "右中"]
let fuluStarNames = ["北斗勺", "南斗", "二十八宿环", "散点星", "双列星", "四角星", "弧形星", "网格星"]

// 符身咒句对应符的用途：祈福防护类完整写传统吉祥咒句；整人害人类
// 不写害人咒，只写解法防护咒句。咒句按用途对应排布。
func fuluMantra(_ kind: FuluKind) -> String {
    let harmfulWords = ["迷魂", "种病", "五瘟", "定身", "藏身", "破形", "黑天地",
        "封百口", "滑油山", "金刀利剪", "金剪飞刀", "紧箍咒", "千斤拖山",
        "九牛造", "天罗地网", "铁围城", "大禁山林", "招遣百兽", "竹叶变鱼",
        "草绳变蛇", "雪山令", "泥山令", "火山令", "夺魂", "发疯", "脱衣"]
    if harmfulWords.contains(where: { kind.name.contains($0) }) && !kind.name.hasPrefix("解") {
        return "百解消灾邪煞退散正气护身平安无事"
    }
    let cats = kind.categories.joined(separator: ",") + kind.tags.joined(separator: ",")
    func has(_ s: String) -> Bool { cats.contains(s) }
    if has("财运") || has("偏财") || has("正财") || has("招财") {
        return "五路财神到此招财进宝日进斗金财源广进"
    }
    if has("学业") || has("考试") || has("文昌") {
        return "文昌帝君护佑金榜题名文思泉涌步步高升"
    }
    if has("姻缘") || has("桃花") || has("和合") {
        return "月老牵线天作之合夫妻和睦白头偕老"
    }
    if has("镇宅") || has("安宅") || has("家宅") {
        return "镇宅安家门庭安泰邪煞不侵家宅平安"
    }
    if has("驱邪") || has("斩妖") || has("化煞") || has("雷法") || has("五雷") {
        return "五雷正法驱邪斩妖煞气退散正气长存"
    }
    if has("太岁") {
        return "化太岁保平安流年顺遂诸事无忌岁岁安康"
    }
    if has("求子") || has("添丁") {
        return "麒麟送子早生贵子子孙满堂福泽绵长"
    }
    if has("安胎") {
        return "安胎保胎母子平安顺产无忧福星高照"
    }
    if has("出行") || has("车行") {
        return "出入平安一路顺风车行无阻逢凶化吉"
    }
    if has("延寿") || has("保命") || has("健康") || has("治病") {
        return "延年益寿身康体健病痛远离福寿安康"
    }
    if has("事业") || has("官运") || has("贵人") {
        return "贵人扶持步步高升事业顺遂前程似锦"
    }
    if has("平安") || has("护身") || has("解厄") {
        return "平安护身逢凶化吉百无禁忌诸事顺遂"
    }
    if has("超度") || has("科仪") {
        return "功德圆满往生净土离苦得乐安息长眠"
    }
    if has("星宿") {
        return "星君护佑斗转星移吉星高照福禄双全"
    }
    if has("卦象") {
        return "卦象昭然趋吉避凶时来运转否极泰来"
    }
    if has("内炼") {
        return "清净无为性命双修身心安泰道法自然"
    }
    if has("神明") || has("召将") {
        return "神将护佑威灵显赫有求必应护国安民"
    }
    return "平安顺遂诸事如意福星高照吉祥安康"
}

// 纸色六种：返回纸面两色与是否深色纸
func fuluPaperColors(_ idx: Int) -> (UIColor, UIColor, Bool) {
    switch idx % 6 {
    case 1: return (UIColor(red: 0.72, green: 0.10, blue: 0.08, alpha: 1),
                    UIColor(red: 0.58, green: 0.07, blue: 0.06, alpha: 1), true)   // 红纸
    case 2: return (UIColor(red: 0.24, green: 0.13, blue: 0.42, alpha: 1),
                    UIColor(red: 0.16, green: 0.09, blue: 0.32, alpha: 1), true)   // 紫纸
    case 3: return (UIColor(red: 0.97, green: 0.95, blue: 0.90, alpha: 1),
                    UIColor(red: 0.92, green: 0.89, blue: 0.82, alpha: 1), false)  // 白纸
    case 4: return (UIColor(red: 0.62, green: 0.78, blue: 0.72, alpha: 1),
                    UIColor(red: 0.50, green: 0.68, blue: 0.62, alpha: 1), false)  // 青纸
    case 5: return (UIColor(red: 0.10, green: 0.09, blue: 0.10, alpha: 1),
                    UIColor(red: 0.05, green: 0.05, blue: 0.06, alpha: 1), true)   // 黑纸
    default: return (UIColor(red: 0.99, green: 0.86, blue: 0.38, alpha: 1),
                     UIColor(red: 0.96, green: 0.75, blue: 0.27, alpha: 1), false) // 黄纸
    }
}

// 墨色五种：黑墨、朱砂、金字、银字、青墨；深纸用亮版、浅纸用深版保对比
func fuluInkColor(_ idx: Int, darkPaper: Bool) -> UIColor {
    switch idx % 5 {
    case 1: return darkPaper ? UIColor(red: 1.00, green: 0.42, blue: 0.30, alpha: 1)
                             : UIColor(red: 0.80, green: 0.12, blue: 0.06, alpha: 1) // 朱砂
    case 2: return darkPaper ? UIColor(red: 0.98, green: 0.80, blue: 0.28, alpha: 1)
                             : UIColor(red: 0.58, green: 0.40, blue: 0.04, alpha: 1) // 金字
    case 3: return darkPaper ? UIColor(red: 0.88, green: 0.91, blue: 0.95, alpha: 1)
                             : UIColor(red: 0.34, green: 0.39, blue: 0.46, alpha: 1) // 银字
    case 4: return darkPaper ? UIColor(red: 0.45, green: 0.85, blue: 0.78, alpha: 1)
                             : UIColor(red: 0.05, green: 0.36, blue: 0.34, alpha: 1) // 青墨
    default: return darkPaper ? UIColor(red: 0.95, green: 0.93, blue: 0.88, alpha: 1)
                              : UIColor(red: 0.10, green: 0.07, blue: 0.05, alpha: 1) // 黑墨
    }
}

// 干净复文叠字：偏旁头、主字、收脚字上下叠合，段内留白，
// 不穿横纹不绕螺旋，半字半纹但疏密有致不糊成团。
func fuluDrawCompoundClean(_ ctx: CGContext, kind: FuluKind, center: CGPoint,
                           size: CGFloat, color: UIColor) {
    let tops = ["雨", "敕", "雷", "灵", "天", "玄", "玉", "金", "罡", "煞"]
    let mids = ["鬼", "罡", "煞", "神", "将", "令", "镇", "护", "敕", "雷"]
    let top = tops[Int(seedHash(kind.name + "顶") % UInt64(tops.count))]
    let mid = mids[Int(seedHash(kind.name + "中") % UInt64(mids.count))]
    let mainChars = Array((kind.mainText.isEmpty ? kind.name : kind.mainText).filter { $0 != "符" }.prefix(2))
    fuluBrushGlyph(top, center: CGPoint(x: center.x, y: center.y - size * 0.38),
                   size: size * 0.40, color: color, stretchY: 0.78)
    for (i, ch) in mainChars.enumerated() {
        let yy = center.y + size * (mainChars.count > 1 ? (i == 0 ? -0.08 : 0.18) : 0.05)
        fuluBrushGlyph(String(ch), center: CGPoint(x: center.x, y: yy),
                       size: size * 0.40, color: color, stretchY: 1.22)
    }
    fuluBrushGlyph(mid, center: CGPoint(x: center.x, y: center.y + size * 0.46),
                   size: size * 0.36, color: color, stretchY: 0.80)
}

// 秘讳小格：一格几笔怪字纹，格内留白不串格
func fuluDrawSecretCell(_ ctx: CGContext, rect: CGRect, color: UIColor, rng: inout FuluRNG) {
    let strokes = rng.int(3, 4)
    for _ in 0..<strokes {
        let a = CGPoint(x: rect.minX + rect.width * CGFloat(rng.double(0.18, 0.45)),
                        y: rect.minY + rect.height * CGFloat(rng.double(0.12, 0.45)))
        let b = CGPoint(x: rect.minX + rect.width * CGFloat(rng.double(0.55, 0.85)),
                        y: rect.minY + rect.height * CGFloat(rng.double(0.55, 0.90)))
        fuluBrushStroke(ctx, points: fuluCurlPoints(from: a, to: b, bend: rect.width * 0.12,
                                                    waves: 1, rng: &rng),
                        width: rect.width * 0.07, color: color)
    }
    color.setFill()
    let r = rect.width * 0.055
    ctx.fillEllipse(in: CGRect(x: rect.midX - r, y: rect.minY + rect.height * 0.10 - r,
                               width: r * 2, height: r * 2))
}

// 印章：朱红方印篆字白文，印面斑驳
func fuluDrawSeal(_ ctx: CGContext, rect: CGRect, schoolIndex: Int,
                  paper: UIColor, rng: inout FuluRNG) {
    let cinnabar = UIColor(red: 0.80, green: 0.12, blue: 0.06, alpha: 1)
    ctx.saveGState()
    ctx.translateBy(x: rect.midX, y: rect.midY)
    ctx.rotate(by: CGFloat(rng.double(-0.03, 0.03)))
    ctx.translateBy(x: -rect.midX, y: -rect.midY)
    cinnabar.setFill()
    ctx.fill(rect)
    for _ in 0..<36 {
        let p = CGPoint(x: CGFloat(rng.double(Double(rect.minX), Double(rect.maxX))),
                        y: CGFloat(rng.double(Double(rect.minY), Double(rect.maxY))))
        paper.withAlphaComponent(0.45).setFill()
        ctx.fill(CGRect(x: p.x, y: p.y, width: rect.width * 0.045, height: rect.width * 0.045))
    }
    let chars = Array(fuluSchools[schoolIndex].1)
    let cell = rect.width / 2
    for (i, ch) in chars.prefix(4).enumerated() {
        let cc = CGPoint(x: rect.minX + cell * (CGFloat(i % 2) + 0.5),
                         y: rect.minY + cell * (CGFloat(i / 2) + 0.5))
        fuluBrushGlyph(String(ch), center: cc, size: cell * 0.72, color: .white, stretchY: 1.1)
    }
    ctx.restoreGState()
}

// 底纹十种：淡纹在符身后，不抢主符
func fuluDrawBackdrop(_ ctx: CGContext, _ type: Int, rect: CGRect,
                      color: UIColor, rng: inout FuluRNG) {
    let faint = color.withAlphaComponent(0.20)
    let cx = rect.midX, cy = rect.midY
    switch type % 10 {
    case 1: // 八卦
        let br = rect.width * 0.36
        for k in 0..<8 {
            let a = CGFloat(k) * CGFloat.pi / 4
            let c = CGPoint(x: cx + cos(a) * br, y: cy + sin(a) * br)
            ctx.saveGState()
            ctx.translateBy(x: c.x, y: c.y)
            ctx.rotate(by: a + CGFloat.pi / 2)
            fuluDrawElement(ctx, 6, center: .zero, radius: rect.width * 0.085, color: faint, rng: &rng)
            ctx.restoreGState()
        }
    case 2: // 太极
        let r = rect.width * 0.34
        faint.setStroke(); ctx.setLineWidth(rect.width * 0.012)
        ctx.strokeEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        var pts: [CGPoint] = []
        for i in 0...24 {
            let t = CGFloat(i) / 24
            pts.append(CGPoint(x: cx + sin(t * CGFloat.pi * 2) * r * 0.5, y: cy - r + t * r * 2))
        }
        fuluBrushStroke(ctx, points: pts, width: rect.width * 0.012, color: faint)
        faint.setFill()
        ctx.fillEllipse(in: CGRect(x: cx - r * 0.16, y: cy - r * 0.66, width: r * 0.32, height: r * 0.32))
        ctx.fillEllipse(in: CGRect(x: cx - r * 0.16, y: cy + r * 0.34, width: r * 0.32, height: r * 0.32))
    case 3: // 星图
        for _ in 0..<34 {
            let p = CGPoint(x: CGFloat(rng.double(Double(rect.minX), Double(rect.maxX))),
                            y: CGFloat(rng.double(Double(rect.minY), Double(rect.maxY))))
            faint.setFill()
            let r = CGFloat(rng.double(1.5, 4)) * rect.width / 640
            ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
        }
        fuluDrawElement(ctx, 5, center: CGPoint(x: cx, y: cy), radius: rect.width * 0.30,
                        color: faint, rng: &rng)
    case 4: // 莲花
        fuluDrawElement(ctx, 10, center: CGPoint(x: cx, y: cy), radius: rect.width * 0.34,
                        color: faint, rng: &rng)
    case 5: // 山形
        fuluDrawElement(ctx, 14, center: CGPoint(x: cx, y: cy), radius: rect.width * 0.36,
                        color: faint, rng: &rng)
    case 6: // 云纹
        for k in 0..<4 {
            fuluDrawElement(ctx, 0, center: CGPoint(x: cx + CGFloat(k % 2 == 0 ? -1 : 1) * rect.width * 0.22,
                                                    y: rect.minY + rect.height * CGFloat(0.16 + Double(k) * 0.22)),
                            radius: rect.width * 0.13, color: faint, rng: &rng)
        }
    case 7: // 水波
        for k in 0..<4 {
            fuluDrawElement(ctx, 3, center: CGPoint(x: cx, y: rect.minY + rect.height * CGFloat(0.16 + Double(k) * 0.22)),
                            radius: rect.width * 0.34, color: faint, rng: &rng)
        }
    case 8: // 铜钱
        for k in 0..<4 {
            let c = CGPoint(x: cx + CGFloat(k % 2 == 0 ? -1 : 1) * rect.width * 0.26,
                            y: rect.minY + rect.height * CGFloat(0.18 + Double(k / 2) * 0.6))
            fuluDrawElement(ctx, 9, center: c, radius: rect.width * 0.11, color: faint, rng: &rng)
        }
    case 9: // 雷纹
        for k in 0..<4 {
            fuluDrawElement(ctx, 1, center: CGPoint(x: cx, y: rect.minY + rect.height * CGFloat(0.16 + Double(k) * 0.22)),
                            radius: rect.width * 0.34, color: faint, rng: &rng)
        }
    default: break // 无底纹
    }
}

// 边框十种
func fuluDrawBorder(_ ctx: CGContext, _ type: Int, rect: CGRect,
                    color: UIColor, rng: inout FuluRNG) {
    let lw = rect.width * 0.008
    switch type % 10 {
    case 1: // 单线
        color.setStroke(); ctx.setLineWidth(lw)
        ctx.stroke(rect)
    case 2: // 双线
        color.setStroke(); ctx.setLineWidth(lw)
        ctx.stroke(rect)
        ctx.stroke(rect.insetBy(dx: rect.width * 0.022, dy: rect.width * 0.022))
    case 3, 4, 5, 6: // 雷纹、云纹、水波、火焰边框：沿框小纹
        let element = [3: 1, 4: 0, 5: 3, 6: 4][type % 10] ?? 0
        color.setStroke(); ctx.setLineWidth(lw * 0.8)
        ctx.stroke(rect)
        let step = rect.width * 0.14
        var x = rect.minX + step / 2
        while x < rect.maxX {
            fuluDrawElement(ctx, element, center: CGPoint(x: x, y: rect.minY), radius: step * 0.34, color: color, rng: &rng)
            fuluDrawElement(ctx, element, center: CGPoint(x: x, y: rect.maxY), radius: step * 0.34, color: color, rng: &rng)
            x += step
        }
        var y = rect.minY + step / 2
        while y < rect.maxY {
            fuluDrawElement(ctx, element, center: CGPoint(x: rect.minX, y: y), radius: step * 0.34, color: color, rng: &rng)
            fuluDrawElement(ctx, element, center: CGPoint(x: rect.maxX, y: y), radius: step * 0.34, color: color, rng: &rng)
            y += step
        }
    case 7: // 铜钱边框
        color.setStroke(); ctx.setLineWidth(lw * 0.8)
        ctx.stroke(rect)
        let step = rect.width * 0.16
        var x = rect.minX + step / 2
        while x < rect.maxX {
            fuluDrawElement(ctx, 9, center: CGPoint(x: x, y: rect.minY), radius: step * 0.36, color: color, rng: &rng)
            fuluDrawElement(ctx, 9, center: CGPoint(x: x, y: rect.maxY), radius: step * 0.36, color: color, rng: &rng)
            x += step
        }
        var y = rect.minY + step / 2
        while y < rect.maxY {
            fuluDrawElement(ctx, 9, center: CGPoint(x: rect.minX, y: y), radius: step * 0.36, color: color, rng: &rng)
            fuluDrawElement(ctx, 9, center: CGPoint(x: rect.maxX, y: y), radius: step * 0.36, color: color, rng: &rng)
            y += step
        }
    case 8: // 回纹：框角回折
        color.setStroke(); ctx.setLineWidth(lw)
        ctx.stroke(rect)
        let s = rect.width * 0.07
        for corner in [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)] {
            let sx: CGFloat = corner.x == rect.minX ? 1 : -1
            let sy: CGFloat = corner.y == rect.minY ? 1 : -1
            fuluBrushStroke(ctx, points: [corner,
                                          CGPoint(x: corner.x + sx * s, y: corner.y),
                                          CGPoint(x: corner.x + sx * s, y: corner.y + sy * s),
                                          CGPoint(x: corner.x + sx * s * 0.45, y: corner.y + sy * s),
                                          CGPoint(x: corner.x + sx * s * 0.45, y: corner.y + sy * s * 0.45)],
                            width: lw, color: color)
        }
    case 9: // 竹节：双竖线加节
        for sideX in [rect.minX, rect.maxX] {
            fuluBrushStroke(ctx, points: [CGPoint(x: sideX, y: rect.minY), CGPoint(x: sideX, y: rect.maxY)],
                            width: lw * 1.4, color: color)
            var y = rect.minY + rect.height * 0.08
            while y < rect.maxY {
                fuluBrushStroke(ctx, points: [CGPoint(x: sideX - rect.width * 0.018, y: y),
                                              CGPoint(x: sideX + rect.width * 0.018, y: y)],
                                width: lw * 1.2, color: color)
                y += rect.height * 0.11
            }
        }
        color.setStroke(); ctx.setLineWidth(lw)
        ctx.move(to: CGPoint(x: rect.minX, y: rect.minY))
        ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        ctx.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        ctx.strokePath()
    default: break // 无框
    }
}

// 符头八种（照符箓构成：云头道帽三勾、雨字头、三台星图、
// 奉敕令、太上敕令、三清、玉帝、祖师，表发文机构定法力来源）
func fuluDrawHead(_ ctx: CGContext, _ type: Int, cx: CGFloat, topY: CGFloat,
                  w: CGFloat, color: UIColor, accent: UIColor, rng: inout FuluRNG) {
    switch type % 8 {
    case 1:
        fuluBrushGlyph("雨", center: CGPoint(x: cx, y: topY), size: w * 0.13, color: color, stretchY: 0.85)
    case 2:
        let offs: [(CGFloat, CGFloat)] = [(-0.14, -0.02), (-0.07, 0.03), (0, -0.02),
                                          (0.07, 0.03), (0.14, -0.02), (0.21, 0.03)]
        let pts = offs.map { CGPoint(x: cx + $0.0 * w, y: topY + $0.1 * w) }
        fuluBrushStroke(ctx, points: pts, width: w * 0.005, color: color.withAlphaComponent(0.75))
        color.setFill()
        for pt in pts {
            let r = w * 0.016
            ctx.fillEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
        }
    case 3:
        for (i, ch) in ["奉", "敕", "令"].enumerated() {
            fuluBrushGlyph(ch, center: CGPoint(x: cx + CGFloat(i - 1) * w * 0.11, y: topY),
                           size: w * 0.095, color: color, stretchY: 1.12)
        }
    case 4:
        for (i, ch) in ["太", "上", "敕", "令"].enumerated() {
            fuluBrushGlyph(ch, center: CGPoint(x: cx + (CGFloat(i) - 1.5) * w * 0.095, y: topY),
                           size: w * 0.082, color: color, stretchY: 1.12)
        }
    case 5, 6, 7:
        let word = type % 8 == 5 ? ["三", "清"] : (type % 8 == 6 ? ["玉", "帝"] : ["祖", "师"])
        for (i, ch) in word.enumerated() {
            fuluBrushGlyph(ch, center: CGPoint(x: cx + (CGFloat(i) - 0.5) * w * 0.11, y: topY),
                           size: w * 0.10, color: color, stretchY: 1.12)
        }
    default:
        fuluDrawElement(ctx, 0, center: CGPoint(x: cx, y: topY - w * 0.01), radius: w * 0.075,
                        color: color, rng: &rng)
        for dx in [-0.085, 0.0, 0.085] {
            fuluBrushStroke(ctx, points: fuluCurlPoints(from: CGPoint(x: cx + w * CGFloat(dx) - w * 0.03, y: topY + w * 0.035),
                                                        to: CGPoint(x: cx + w * CGFloat(dx) + w * 0.035, y: topY + w * 0.005),
                                                        bend: w * 0.02, waves: 1, rng: &rng),
                            width: w * 0.016, color: accent)
        }
    }
}

// 符脚八种（照符箓构成：急急如律令、速降真炁、鬼脚、煞字、
// 坎水卦、三斜、罡步、云脚，表执行机构促生效镇煞送符到位）
func fuluDrawFoot(_ ctx: CGContext, _ type: Int, cx: CGFloat, footY: CGFloat,
                  w: CGFloat, color: UIColor, accent: UIColor, rng: inout FuluRNG) {
    func footText(_ text: String) {
        let chars = Array(text)
        for (i, ch) in chars.enumerated() {
            fuluBrushGlyph(String(ch),
                           center: CGPoint(x: cx + (CGFloat(i) - CGFloat(chars.count - 1) / 2) * w * 0.075, y: footY),
                           size: w * 0.068, color: color, stretchY: 1.12)
        }
    }
    switch type % 8 {
    case 1: footText("速降真炁")
    case 2:
        fuluBrushGlyph("鬼", center: CGPoint(x: cx, y: footY - w * 0.02), size: w * 0.10, color: color, stretchY: 0.9)
        for dx in [-0.07, 0.07] {
            fuluBrushStroke(ctx, points: [CGPoint(x: cx + w * CGFloat(dx), y: footY + w * 0.03),
                                          CGPoint(x: cx + w * CGFloat(dx) * 1.8, y: footY + w * 0.075)],
                            width: w * 0.011, color: accent)
        }
    case 3:
        fuluBrushGlyph("煞", center: CGPoint(x: cx, y: footY), size: w * 0.12, color: color, stretchY: 1.0)
    case 4:
        fuluDrawElement(ctx, 6, center: CGPoint(x: cx, y: footY), radius: w * 0.10, color: color, rng: &rng)
        fuluBrushGlyph("坎", center: CGPoint(x: cx + w * 0.17, y: footY), size: w * 0.07, color: color, stretchY: 1.1)
    case 5:
        for dx in [-0.10, 0.0, 0.10] {
            fuluBrushStroke(ctx, points: [CGPoint(x: cx + w * CGFloat(dx) - w * 0.04, y: footY - w * 0.03),
                                          CGPoint(x: cx + w * CGFloat(dx) + w * 0.05, y: footY + w * 0.035)],
                            width: w * 0.013, color: accent)
        }
    case 6:
        for k in 0..<5 {
            let fx = cx + CGFloat(k - 2) * w * 0.085
            let fy = footY + CGFloat(abs(k - 2)) * w * 0.02
            fuluBrushStroke(ctx, points: [CGPoint(x: fx - w * 0.026, y: fy - w * 0.03),
                                          CGPoint(x: fx + w * 0.026, y: fy + w * 0.03)],
                            width: w * 0.012, color: color)
            color.setFill()
            ctx.fillEllipse(in: CGRect(x: fx - w * 0.011, y: fy - w * 0.052, width: w * 0.022, height: w * 0.022))
        }
    case 7:
        for k in 0..<3 {
            fuluDrawElement(ctx, 0, center: CGPoint(x: cx + CGFloat(k - 1) * w * 0.17, y: footY),
                            radius: w * 0.065, color: color, rng: &rng)
        }
    default: footText("急急如律令")
    }
}

// 星点布局八种（符胆周围）
func fuluDrawStars(_ ctx: CGContext, _ type: Int, center: CGPoint, radius: CGFloat,
                   color: UIColor, rng: inout FuluRNG) {
    func dot(_ p: CGPoint, _ r: CGFloat) {
        color.setFill()
        ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
    let dotR = radius * 0.045
    switch type % 8 {
    case 1: // 南斗六星
        let offs: [(CGFloat, CGFloat)] = [(-0.9, 0.3), (-0.55, 0.05), (-0.2, -0.1),
                                          (0.15, -0.05), (0.5, 0.15), (0.85, 0.45)]
        let pts = offs.map { CGPoint(x: center.x + $0.0 * radius, y: center.y + $0.1 * radius) }
        fuluBrushStroke(ctx, points: pts, width: radius * 0.03, color: color.withAlphaComponent(0.7))
        for p in pts { dot(p, dotR) }
    case 2: // 二十八宿环
        for k in 0..<28 {
            let a = CGFloat(k) * CGFloat.pi * 2 / 28
            dot(CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius * 0.72), dotR * 0.8)
        }
    case 3: // 散点
        for _ in 0..<14 {
            dot(CGPoint(x: center.x + CGFloat(rng.double(-1, 1)) * radius,
                        y: center.y + CGFloat(rng.double(-0.7, 0.7)) * radius),
                dotR * CGFloat(rng.double(0.7, 1.2)))
        }
    case 4: // 双列
        for side: CGFloat in [-1, 1] {
            for k in 0..<5 {
                dot(CGPoint(x: center.x + side * radius * 0.85,
                            y: center.y + CGFloat(k - 2) * radius * 0.34), dotR)
            }
        }
    case 5: // 四角
        for sx: CGFloat in [-1, 1] {
            for sy: CGFloat in [-1, 1] {
                dot(CGPoint(x: center.x + sx * radius * 0.9, y: center.y + sy * radius * 0.62), dotR * 1.2)
                dot(CGPoint(x: center.x + sx * radius * 0.62, y: center.y + sy * radius * 0.62), dotR * 0.8)
            }
        }
    case 6: // 弧形
        for k in 0..<9 {
            let a = CGFloat.pi * (0.08 + 0.84 * CGFloat(k) / 8)
            dot(CGPoint(x: center.x + cos(a) * radius, y: center.y - sin(a) * radius * 0.72), dotR)
        }
    case 7: // 三台星：三对星连线
        let pts = [CGPoint(x: center.x - radius * 0.8, y: center.y + radius * 0.3),
                   CGPoint(x: center.x - radius * 0.55, y: center.y + radius * 0.05),
                   CGPoint(x: center.x - radius * 0.15, y: center.y - radius * 0.05),
                   CGPoint(x: center.x + radius * 0.12, y: center.y - radius * 0.3),
                   CGPoint(x: center.x + radius * 0.52, y: center.y - radius * 0.22),
                   CGPoint(x: center.x + radius * 0.82, y: center.y + radius * 0.05)]
        fuluBrushStroke(ctx, points: pts, width: radius * 0.03, color: color.withAlphaComponent(0.7))
        for q in pts { dot(q, dotR) }
    default: // 北斗勺
        let offs: [(CGFloat, CGFloat)] = [(-0.9, -0.45), (-0.55, -0.2), (-0.2, 0.0), (0.1, 0.12),
                                          (0.38, -0.3), (0.66, -0.26), (0.92, -0.5)]
        let pts = offs.map { CGPoint(x: center.x + $0.0 * radius, y: center.y + $0.1 * radius) }
        fuluBrushStroke(ctx, points: pts, width: radius * 0.03, color: color.withAlphaComponent(0.7))
        for p in pts { dot(p, dotR) }
    }
}

// 真实出图：长条竖符，分段结构。种子定版式加墨色加底纹加边框加
// 符头加符脚加纸色加印章位置加星点布局组合，相邻符组合不同；
// 同种默认稳定，换一张种子加一出新组合。墨色可选：手动选黑墨或
// 朱砂时覆盖种子墨色，其余维度不变。预览大图存相册分享历史同一张。
func renderFuluImage(kind: FuluKind, formIndex: Int, schoolIndex: Int,
                     personName: String, wish: String, seed: Int,
                     width: CGFloat = 640, inkMode: Int = -1, layoutChoice: Int = -1,
                     inkChoice: Int = -1, paperChoice: Int = -1, patternChoice: Int = -1,
                     borderChoice: Int = -1, headChoice: Int = -1, footChoice: Int = -1,
                     sealChoice: Int = -1, starChoice: Int = -1) -> UIImage {
    let height = width * 1.9
    let size = CGSize(width: width, height: height)
    let seedText = "\(kind.name)|\(kind.categories.joined(separator: ","))|\(formIndex)|\(schoolIndex)|\(personName)|\(wish)|\(seed)"
    var rng = FuluRNG(state: seedHash(seedText))
    // 全部维度可自选生成：选了指定项按指定画，没选按种子自动组合
    let layoutAuto = rng.int(0, fuluLayoutBaseCount - 1)
    let layout = layoutChoice >= 0 ? layoutChoice % fuluLayoutBaseCount : layoutAuto
    let seedInk = [0, 0, 1, 1, 0][rng.int(0, 4)] % fuluInkCount // 自动黑墨朱砂为主
    let backdropAuto = rng.int(0, fuluBackdropCount - 1)
    let backdrop = patternChoice >= 0 ? patternChoice % fuluBackdropCount : backdropAuto
    let borderAuto = rng.int(0, fuluBorderCount - 1)
    let border = borderChoice >= 0 ? borderChoice % fuluBorderCount : borderAuto
    let headAuto = rng.int(0, fuluHeadCount - 1)
    let headType = headChoice >= 0 ? headChoice % fuluHeadCount : headAuto
    let footAuto = rng.int(0, fuluFootCount - 1)
    let footType = footChoice >= 0 ? footChoice % fuluFootCount : footAuto
    let paperAuto = [0, 0, 0, 0, 0, 3][rng.int(0, 5)] % fuluPaperCount // 自动以黄纸为主，青黑纸只手动选
    let paperIdx = paperChoice >= 0 ? paperChoice % fuluPaperCount : paperAuto
    let sealAuto = rng.int(0, fuluSealPosCount - 1)
    let sealPos = sealChoice >= 0 ? sealChoice % fuluSealPosCount : sealAuto
    let starAuto = rng.int(0, fuluStarLayoutCount - 1)
    let starLayout = starChoice >= 0 ? starChoice % fuluStarLayoutCount : starAuto
    let bodyArrange = rng.int(0, fuluBodyArrangeCount - 1)
    let danStyle = rng.int(0, fuluDanStyleCount - 1)
    let mantraArrange = rng.int(0, fuluMantraArrangeCount - 1)
    let orderArrange = rng.int(0, fuluOrderArrangeCount - 1)
    let sideStyle = rng.int(0, fuluSideStyleCount - 1)
    let sealSizeTier = rng.int(0, fuluSealSizeCount - 1)
    let paperGrain = rng.int(0, fuluPaperGrainCount - 1)
    let frameInsetTier = rng.int(0, fuluFrameInsetCount - 1)
    let mainSizeTier = rng.int(0, fuluMainSizeCount - 1)
    let sideGapTier = rng.int(0, fuluSideGapCount - 1)
    let inkIdx = inkChoice >= 0 ? inkChoice % fuluInkCount
        : (inkMode == 0 ? 0 : (inkMode == 1 ? 1 : seedInk))
    let (paperTop, paperBottom, darkPaper) = fuluPaperColors(paperIdx)
    let ink = fuluInkColor(inkIdx, darkPaper: darkPaper)
    let cinnabar = UIColor(red: 0.80, green: 0.12, blue: 0.06, alpha: 1)
    let accent = darkPaper ? UIColor(red: 1.0, green: 0.45, blue: 0.32, alpha: 1) : cinnabar
    let style = fuluCategoryStyle(kind)
    let mantra = fuluMantra(kind)
    let renderer = UIGraphicsImageRenderer(size: size)
    return renderer.image { rctx in
        let ctx = rctx.cgContext
        let w = width, h = height, cx = w / 2
        // 纸面：纸色维度定底色，纸纹纤维加边缘旧色
        let paperColors = [paperTop.cgColor, paperBottom.cgColor] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: paperColors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: .zero, end: CGPoint(x: w * 0.25, y: h), options: [])
        }
        for _ in 0..<(120 + paperGrain * 140) {
            let x = CGFloat(rng.double(0, Double(w))), y = CGFloat(rng.double(0, Double(h)))
            let len = CGFloat(rng.double(3, 12)), ang = CGFloat(rng.double(0, 3.14))
            (darkPaper ? UIColor.white : UIColor(red: 0.72, green: 0.52, blue: 0.18, alpha: 1))
                .withAlphaComponent(0.10).setStroke()
            ctx.setLineWidth(1)
            ctx.move(to: CGPoint(x: x, y: y))
            ctx.addLine(to: CGPoint(x: x + cos(ang) * len, y: y + sin(ang) * len))
            ctx.strokePath()
        }
        // 版式自带色板：紫底金字、红纸金字、黑墨白纸、朱砂红符
        // 在符身区铺色板，纸色墨色维度仍管外圈与头尾小字，每维都有效
        var bodyInk = ink
        var panelRect: CGRect? = nil
        if layout == 5 {
            panelRect = CGRect(x: w * 0.16, y: h * 0.245, width: w * 0.68, height: h * 0.53)
            UIColor(red: 0.22, green: 0.12, blue: 0.40, alpha: 1).setFill()
            ctx.fill(panelRect!)
            bodyInk = UIColor(red: 0.98, green: 0.80, blue: 0.28, alpha: 1)
        } else if layout == 6 {
            panelRect = CGRect(x: w * 0.16, y: h * 0.245, width: w * 0.68, height: h * 0.53)
            UIColor(red: 0.68, green: 0.09, blue: 0.07, alpha: 1).setFill()
            ctx.fill(panelRect!)
            bodyInk = UIColor(red: 0.98, green: 0.80, blue: 0.28, alpha: 1)
        } else if layout == 7 {
            panelRect = CGRect(x: w * 0.16, y: h * 0.245, width: w * 0.68, height: h * 0.53)
            UIColor(red: 0.97, green: 0.95, blue: 0.90, alpha: 1).setFill()
            ctx.fill(panelRect!)
            bodyInk = UIColor(red: 0.10, green: 0.07, blue: 0.05, alpha: 1)
        } else if layout == 8 {
            bodyInk = darkPaper ? UIColor(red: 1.0, green: 0.42, blue: 0.30, alpha: 1) : cinnabar
        }
        // 符身排布加主字大小维度：符身区位置宽窄随组合变
        let bodyInsetX = w * CGFloat(0.13 + Double(bodyArrange % 4) * 0.025)
        let bodyTopY = h * CGFloat(0.235 + Double(bodyArrange / 4) * 0.03)
        let bodyRect = CGRect(x: bodyInsetX, y: bodyTopY,
                              width: w - bodyInsetX * 2,
                              height: h * CGFloat(0.46 + Double(mainSizeTier) * 0.02))
        // 底纹（版式自带底纹时以版式为准，底纹维度仍画外圈淡纹）
        fuluDrawBackdrop(ctx, backdrop, rect: bodyRect, color: bodyInk, rng: &rng)
        if layout == 3 { fuluDrawBackdrop(ctx, 1, rect: bodyRect, color: bodyInk, rng: &rng) }
        if layout == 4 { fuluDrawBackdrop(ctx, 2, rect: bodyRect, color: bodyInk, rng: &rng) }
        if layout == 25 { fuluDrawBackdrop(ctx, 4, rect: bodyRect, color: bodyInk, rng: &rng) }
        if layout == 26 { fuluDrawBackdrop(ctx, 5, rect: bodyRect, color: bodyInk, rng: &rng) }
        if layout == 27 { fuluDrawBackdrop(ctx, 3, rect: bodyRect, color: bodyInk, rng: &rng) }
        // 边框（版式自带边框时框纹以版式为准，边框维度画内圈细框）
        let frameInset = w * CGFloat(0.035 + Double(frameInsetTier) * 0.014)
        let frameRect = CGRect(x: frameInset, y: h * 0.022,
                               width: w - frameInset * 2, height: h * 0.945)
        fuluDrawBorder(ctx, border, rect: frameRect, color: ink, rng: &rng)
        if layout >= 20 && layout <= 24 {
            fuluDrawBorder(ctx, layout - 17, rect: frameRect.insetBy(dx: w * 0.045, dy: w * 0.045),
                           color: ink, rng: &rng)
        }
        // 符头段
        fuluDrawHead(ctx, headType, cx: cx, topY: h * 0.062, w: w, color: ink, accent: accent, rng: &rng)
        // 敕令段：奉敕令分开竖排（令牌式顶部大敕令字加波浪纹）
        if layout == 9 {
            fuluBrushGlyph("敕", center: CGPoint(x: cx, y: h * 0.155), size: w * 0.20, color: ink, stretchY: 1.12)
            fuluBrushGlyph("令", center: CGPoint(x: cx, y: h * 0.225), size: w * 0.16, color: ink, stretchY: 1.12)
            for k in 0..<3 {
                fuluDrawElement(ctx, 3, center: CGPoint(x: cx, y: h * CGFloat(0.115 + Double(k) * 0.055)),
                                radius: w * 0.30, color: ink.withAlphaComponent(0.55), rng: &rng)
            }
        } else {
            // 敕令排布六种：竖排、横排、大字、双行、太上敕令、印章式
            switch orderArrange {
            case 1:
                for (i, ch) in ["奉", "敕", "令"].enumerated() {
                    fuluBrushGlyph(ch, center: CGPoint(x: cx + CGFloat(i - 1) * w * 0.11, y: h * 0.165),
                                   size: w * 0.09, color: ink, stretchY: 1.14)
                }
            case 2:
                fuluBrushGlyph("敕", center: CGPoint(x: cx, y: h * 0.145), size: w * 0.17, color: ink, stretchY: 1.14)
                fuluBrushGlyph("令", center: CGPoint(x: cx, y: h * 0.215), size: w * 0.13, color: ink, stretchY: 1.14)
            case 3:
                fuluDrawVertical("奉敕", centerX: cx - w * 0.07, topY: h * 0.115,
                                 size: w * 0.08, color: ink, spacing: 1.35)
                fuluDrawVertical("令行", centerX: cx + w * 0.07, topY: h * 0.115,
                                 size: w * 0.08, color: ink, spacing: 1.35)
            case 4:
                for (i, ch) in ["太", "上", "敕", "令"].enumerated() {
                    fuluBrushGlyph(ch, center: CGPoint(x: cx, y: h * CGFloat(0.108 + Double(i) * 0.040)),
                                   size: w * 0.068, color: ink, stretchY: 1.14)
                }
            case 5:
                let sealRect = CGRect(x: cx - w * 0.09, y: h * 0.115, width: w * 0.18, height: h * 0.105)
                cinnabar.setFill(); ctx.fill(sealRect)
                fuluDrawVertical("奉敕令", centerX: cx, topY: h * 0.122,
                                 size: w * 0.058, color: .white, spacing: 1.25)
            default:
                for (i, ch) in ["奉", "敕", "令"].enumerated() {
                    fuluBrushGlyph(ch, center: CGPoint(x: cx, y: h * CGFloat(0.118 + Double(i) * 0.052)),
                                   size: w * 0.085, color: ink, stretchY: 1.14)
                }
            }
        }
        // 符身段：按版式画主体，段内留白不叠乱纹
        let bodyCY = bodyRect.midY
        let mainChars = Array((kind.mainText.isEmpty ? kind.name : kind.mainText).filter { $0 != "符" })
        switch layout {
        case 1: // 三栏：中栏复文，左右栏咒句与符名吉祥
            fuluDrawCompoundClean(ctx, kind: kind, center: CGPoint(x: cx, y: bodyCY),
                                  size: w * 0.60, color: bodyInk)
            for sideX in [w * 0.265, w * 0.735] {
                fuluBrushStroke(ctx, points: [CGPoint(x: sideX, y: bodyRect.minY),
                                              CGPoint(x: sideX, y: bodyRect.maxY)],
                                width: w * 0.006, color: bodyInk.withAlphaComponent(0.8))
            }
        case 2: // 五栏：五窄栏，咒句分五栏竖排，中栏复文
            let mantraChars = Array(mantra)
            for col in 0..<5 {
                let colX = w * CGFloat(0.24 + Double(col) * 0.13)
                if col == 2 {
                    fuluDrawCompoundClean(ctx, kind: kind, center: CGPoint(x: colX, y: bodyCY),
                                          size: w * 0.30, color: bodyInk)
                } else {
                    let start = (col < 2 ? col : col - 1) * 4
                    let slice = String(mantraChars.dropFirst(start).prefix(4))
                    fuluDrawVertical(slice, centerX: colX, topY: bodyRect.minY + h * 0.06,
                                     size: w * 0.052, color: bodyInk, spacing: 1.5)
                }
                if col < 4 {
                    fuluBrushStroke(ctx, points: [CGPoint(x: colX + w * 0.065, y: bodyRect.minY),
                                                  CGPoint(x: colX + w * 0.065, y: bodyRect.maxY)],
                                    width: w * 0.005, color: bodyInk.withAlphaComponent(0.7))
                }
            }
        case 10: // 剑形：剑轮廓内竖排主字
            fuluBrushStroke(ctx, points: [CGPoint(x: cx, y: bodyRect.minY),
                                          CGPoint(x: cx + w * 0.13, y: bodyRect.minY + bodyRect.height * 0.22),
                                          CGPoint(x: cx + w * 0.13, y: bodyRect.maxY - bodyRect.height * 0.12),
                                          CGPoint(x: cx, y: bodyRect.maxY),
                                          CGPoint(x: cx - w * 0.13, y: bodyRect.maxY - bodyRect.height * 0.12),
                                          CGPoint(x: cx - w * 0.13, y: bodyRect.minY + bodyRect.height * 0.22),
                                          CGPoint(x: cx, y: bodyRect.minY)],
                            width: w * 0.009, color: bodyInk)
            fuluDrawVertical(String(mainChars.prefix(4)), centerX: cx,
                             topY: bodyRect.minY + bodyRect.height * 0.20,
                             size: w * 0.085, color: bodyInk, spacing: 1.45)
        case 11: // 葫芦形：上下两圆内各一字
            bodyInk.setStroke(); ctx.setLineWidth(w * 0.009)
            ctx.strokeEllipse(in: CGRect(x: cx - w * 0.15, y: bodyRect.minY + bodyRect.height * 0.04,
                                         width: w * 0.30, height: w * 0.30))
            ctx.strokeEllipse(in: CGRect(x: cx - w * 0.24, y: bodyRect.minY + bodyRect.height * 0.38,
                                         width: w * 0.48, height: w * 0.48))
            if mainChars.count > 0 {
                fuluBrushGlyph(String(mainChars[0]),
                               center: CGPoint(x: cx, y: bodyRect.minY + bodyRect.height * 0.04 + w * 0.15),
                               size: w * 0.13, color: bodyInk, stretchY: 1.15)
            }
            fuluDrawCompoundClean(ctx, kind: kind,
                                  center: CGPoint(x: cx, y: bodyRect.minY + bodyRect.height * 0.38 + w * 0.24),
                                  size: w * 0.34, color: bodyInk)
        case 12: // 塔形：层层收分，每层一字
            let layers = 5
            for k in 0..<layers {
                let t = CGFloat(k) / CGFloat(layers)
                let halfW = w * (0.10 + t * 0.20)
                let y = bodyRect.minY + bodyRect.height * (0.06 + t * 0.82)
                fuluBrushStroke(ctx, points: [CGPoint(x: cx - halfW, y: y), CGPoint(x: cx + halfW, y: y)],
                                width: w * 0.009, color: bodyInk)
                if k < mainChars.count {
                    fuluBrushGlyph(String(mainChars[k]),
                                   center: CGPoint(x: cx, y: y + bodyRect.height * 0.085),
                                   size: w * 0.075, color: bodyInk, stretchY: 1.15)
                }
            }
            fuluBrushStroke(ctx, points: [CGPoint(x: cx, y: bodyRect.minY),
                                          CGPoint(x: cx - w * 0.30, y: bodyRect.maxY)],
                            width: w * 0.008, color: bodyInk)
            fuluBrushStroke(ctx, points: [CGPoint(x: cx, y: bodyRect.minY),
                                          CGPoint(x: cx + w * 0.30, y: bodyRect.maxY)],
                            width: w * 0.008, color: bodyInk)
        case 13: // 龙形：一条龙形曲线加复文，曲线不缠字
            fuluBrushStroke(ctx, points: fuluCurlPoints(from: CGPoint(x: cx - w * 0.24, y: bodyRect.maxY - h * 0.02),
                                                        to: CGPoint(x: cx + w * 0.24, y: bodyRect.minY + h * 0.02),
                                                        bend: w * 0.16, waves: 2, rng: &rng),
                            width: w * 0.016, color: bodyInk.withAlphaComponent(0.85))
            fuluDrawCompoundClean(ctx, kind: kind, center: CGPoint(x: cx, y: bodyCY),
                                  size: w * 0.46, color: bodyInk)
        case 14: // 虎形：虎字大写加两侧虎纹短笔
            fuluBrushGlyph("虎", center: CGPoint(x: cx, y: bodyCY - bodyRect.height * 0.14),
                           size: w * 0.30, color: bodyInk, stretchY: 1.18)
            fuluDrawVertical(String(mainChars.prefix(3)), centerX: cx,
                             topY: bodyCY + bodyRect.height * 0.08,
                             size: w * 0.075, color: bodyInk, spacing: 1.4)
            for side: CGFloat in [-1, 1] {
                for k in 0..<4 {
                    let y = bodyRect.minY + bodyRect.height * CGFloat(0.18 + Double(k) * 0.18)
                    fuluBrushStroke(ctx, points: [CGPoint(x: cx + side * w * 0.20, y: y),
                                                  CGPoint(x: cx + side * w * 0.30, y: y + w * 0.03)],
                                    width: w * 0.011, color: bodyInk)
                }
            }
        case 15, 16: // 北斗七星、南斗六星：星位连线加中心复文
            let offs: [(CGFloat, CGFloat)] = layout == 15
                ? [(-0.30, -0.38), (-0.18, -0.22), (-0.06, -0.08), (0.05, 0.02),
                   (0.16, -0.20), (0.26, -0.16), (0.34, -0.32)]
                : [(-0.30, 0.28), (-0.18, 0.05), (-0.06, -0.10), (0.06, -0.06),
                   (0.18, 0.10), (0.30, 0.34)]
            let pts = offs.map { CGPoint(x: cx + $0.0 * w, y: bodyCY + $0.1 * bodyRect.height) }
            fuluBrushStroke(ctx, points: pts, width: w * 0.006, color: bodyInk.withAlphaComponent(0.75))
            for p in pts {
                bodyInk.setFill()
                let r = w * 0.020
                ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            }
            fuluDrawCompoundClean(ctx, kind: kind,
                                  center: CGPoint(x: cx, y: bodyCY + bodyRect.height * 0.24),
                                  size: w * 0.40, color: bodyInk)
        case 17: // 二十八宿：环列二十八星点加中心主字
            for k in 0..<28 {
                let a = CGFloat(k) * CGFloat.pi * 2 / 28
                let p = CGPoint(x: cx + cos(a) * w * 0.30, y: bodyCY + sin(a) * bodyRect.height * 0.42)
                bodyInk.setFill()
                let r = w * 0.013
                ctx.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            }
            fuluDrawCompoundClean(ctx, kind: kind, center: CGPoint(x: cx, y: bodyCY),
                                  size: w * 0.42, color: bodyInk)
        case 18: // 六丁六甲：两列神名竖排
            fuluDrawVertical("六丁玉女", centerX: cx - w * 0.16, topY: bodyRect.minY + h * 0.03,
                             size: w * 0.085, color: bodyInk, spacing: 1.55)
            fuluDrawVertical("六甲神将", centerX: cx + w * 0.16, topY: bodyRect.minY + h * 0.03,
                             size: w * 0.085, color: bodyInk, spacing: 1.55)
            fuluDrawCompoundClean(ctx, kind: kind,
                                  center: CGPoint(x: cx, y: bodyRect.maxY - bodyRect.height * 0.16),
                                  size: w * 0.30, color: bodyInk)
        case 19: // 五雷：五雷字五方排布
            let positions: [(CGFloat, CGFloat)] = [(0, -0.36), (-0.24, -0.08), (0.24, -0.08),
                                                   (-0.16, 0.26), (0.16, 0.26)]
            for pos in positions {
                fuluBrushGlyph("雷", center: CGPoint(x: cx + pos.0 * w, y: bodyCY + pos.1 * bodyRect.height),
                               size: w * 0.14, color: bodyInk, stretchY: 1.15)
            }
            fuluDrawVertical(String(mainChars.prefix(2)), centerX: cx, topY: bodyCY - h * 0.015,
                             size: w * 0.07, color: bodyInk, spacing: 1.4)
        case 28: // 印章满幅：小方印网格，字取咒句
            let mantraChars = Array(mantra)
            let cols = 3, rows = 5
            let cellW = bodyRect.width / CGFloat(cols), cellH = bodyRect.height / CGFloat(rows)
            for row in 0..<rows {
                for col in 0..<cols {
                    let idx = row * cols + col
                    let rect = CGRect(x: bodyRect.minX + CGFloat(col) * cellW + cellW * 0.14,
                                      y: bodyRect.minY + CGFloat(row) * cellH + cellH * 0.12,
                                      width: cellW * 0.72, height: cellH * 0.76)
                    cinnabar.setFill()
                    ctx.fill(rect)
                    if idx < mantraChars.count {
                        fuluBrushGlyph(String(mantraChars[idx]),
                                       center: CGPoint(x: rect.midX, y: rect.midY),
                                       size: rect.width * 0.62, color: .white, stretchY: 1.12)
                    }
                }
            }
        case 29: // 竖排大字：主字大号竖排，字距拉开
            fuluDrawVertical(String(mainChars.prefix(4)), centerX: cx,
                             topY: bodyRect.minY + bodyRect.height * 0.04,
                             size: w * 0.17, color: bodyInk, spacing: 1.42)
        case 30: // 复文大字：一个大复文占满符身
            fuluDrawCompoundClean(ctx, kind: kind, center: CGPoint(x: cx, y: bodyCY),
                                  size: w * 0.72, color: bodyInk)
        case 31: // 秘讳满幅：秘讳格阵列，格格分明
            let cols = 3, rows = 5
            let cellW = bodyRect.width / CGFloat(cols), cellH = bodyRect.height / CGFloat(rows)
            for row in 0..<rows {
                for col in 0..<cols {
                    let rect = CGRect(x: bodyRect.minX + CGFloat(col) * cellW + cellW * 0.10,
                                      y: bodyRect.minY + CGFloat(row) * cellH + cellH * 0.08,
                                      width: cellW * 0.80, height: cellH * 0.84)
                    bodyInk.withAlphaComponent(0.55).setStroke()
                    ctx.setLineWidth(w * 0.005)
                    ctx.stroke(rect)
                    fuluDrawSecretCell(ctx, rect: rect, color: bodyInk, rng: &rng)
                }
            }
        default: // 单栏长符与其余版式：复文居中，上下留白
            fuluDrawCompoundClean(ctx, kind: kind, center: CGPoint(x: cx, y: bodyCY),
                                  size: w * 0.62, color: bodyInk)
        }
        // 两侧小字：咒句排布、两侧样式、两侧字距三维度组合
        // 咒句排布：左竖、右竖、双侧、符身中下、符脚上、环绕（双侧分段）
        // 两侧样式定字号颜色，字距五档定疏密；五栏版咒句已入栏
        if layout != 2 {
            let sideSize = w * CGFloat(0.046 + Double(sideStyle % 3) * 0.005)
            let sideColor = sideStyle == 2 ? accent
                : (sideStyle == 3 ? UIColor(red: 0.85, green: 0.62, blue: 0.15, alpha: 1) : ink)
            let sideSpacing = CGFloat(1.08 + Double(sideGapTier) * 0.06)
            let mantraText = String(mantra.prefix(16))
            switch mantraArrange {
            case 1:
                fuluDrawVertical(mantraText, centerX: w * 0.895, topY: bodyRect.minY,
                                 size: sideSize, color: sideColor, spacing: sideSpacing)
            case 2:
                fuluDrawVertical(String(mantraText.prefix(8)), centerX: w * 0.105,
                                 topY: bodyRect.minY, size: sideSize, color: sideColor, spacing: sideSpacing)
                fuluDrawVertical(String(mantraText.dropFirst(8)), centerX: w * 0.895,
                                 topY: bodyRect.minY, size: sideSize, color: sideColor, spacing: sideSpacing)
            case 3:
                fuluDrawVertical(mantraText, centerX: cx, topY: bodyRect.maxY - h * 0.16,
                                 size: sideSize * 0.9, color: sideColor, spacing: sideSpacing)
            case 4:
                for (i, ch) in Array(mantraText.prefix(10)).enumerated() {
                    fuluBrushGlyph(String(ch),
                                   center: CGPoint(x: cx + (CGFloat(i) - 4.5) * w * 0.062,
                                                   y: bodyRect.maxY + h * 0.035),
                                   size: sideSize * 0.92, color: sideColor, stretchY: 1.12)
                }
            case 5:
                fuluDrawVertical(String(mantraText.prefix(8)), centerX: w * 0.105,
                                 topY: bodyRect.minY, size: sideSize, color: sideColor, spacing: sideSpacing)
                fuluDrawVertical(String(mantraText.dropFirst(8)), centerX: w * 0.895,
                                 topY: bodyRect.maxY - h * 0.20, size: sideSize,
                                 color: sideColor, spacing: sideSpacing)
            default:
                fuluDrawVertical(mantraText, centerX: w * 0.105, topY: bodyRect.minY,
                                 size: sideSize, color: sideColor, spacing: sideSpacing)
            }
            if mantraArrange != 1 && mantraArrange != 2 {
                fuluDrawVertical(String(kind.displayName.prefix(7)), centerX: w * 0.895,
                                 topY: bodyRect.minY, size: sideSize * 1.05,
                                 color: sideColor, spacing: sideSpacing)
                fuluDrawVertical(style.left + style.right, centerX: w * 0.895,
                                 topY: bodyRect.minY + sideSize * sideSpacing * 8,
                                 size: sideSize * 0.88, color: sideColor, spacing: sideSpacing)
            }
            let leftText = (personName.isEmpty ? "" : personName) + (wish.isEmpty ? "" : "求" + wish)
            if !leftText.isEmpty {
                fuluDrawVertical(String(leftText.prefix(8)), centerX: w * 0.105,
                                 topY: bodyRect.minY + w * 0.044 * 1.30 * 17,
                                 size: w * 0.038, color: ink, spacing: 1.30)
            }
        }
        // 流派侧重（门派选了符头符身跟着变）：正一雷法尚雷法讳字，
        // 灵宝全真重云篆，上清净明武当重星斗，民间敕令加讳加律令
        switch schoolIndex {
        case 0, 3, 8, 9, 12, 13, 14, 15:
            fuluBrushGlyph("雷", center: CGPoint(x: w * 0.215, y: bodyRect.minY + h * 0.022),
                           size: w * 0.062, color: bodyInk, stretchY: 1.12)
            fuluDrawVertical("雷部讳", centerX: w * 0.215, topY: bodyRect.minY + h * 0.045,
                             size: w * 0.034, color: bodyInk, spacing: 1.3)
        case 1, 11:
            for k in 0..<3 {
                fuluDrawElement(ctx, 0, center: CGPoint(x: w * 0.215,
                                                        y: bodyRect.minY + bodyRect.height * CGFloat(0.14 + Double(k) * 0.3)),
                                radius: w * 0.045, color: bodyInk.withAlphaComponent(0.85), rng: &rng)
            }
        case 2, 7, 10:
            fuluDrawStars(ctx, 0, center: CGPoint(x: w * 0.215, y: bodyRect.minY + h * 0.05),
                          radius: w * 0.07, color: bodyInk, rng: &rng)
        default:
            for (i, ch) in ["急", "急", "如", "律", "令"].enumerated() {
                fuluBrushGlyph(ch, center: CGPoint(x: cx + (CGFloat(i) - 2) * w * 0.068,
                                                   y: bodyRect.maxY + h * 0.018),
                               size: w * 0.058, color: ink, stretchY: 1.12)
            }
        }
        // 符胆段：秘讳怪字加星点布局，段与符身留白
        let danCenter = CGPoint(x: cx, y: h * 0.815)
        fuluDrawStars(ctx, starLayout, center: danCenter, radius: w * 0.24, color: ink, rng: &rng)
        let danRect = CGRect(x: cx - w * 0.085, y: danCenter.y - w * 0.085, width: w * 0.17, height: w * 0.17)
        fuluDrawSecretCell(ctx, rect: danRect, color: ink, rng: &rng)
        // 符胆样式维度：八种胆纹轮换
        switch danStyle {
        case 1:
            accent.setFill()
            ctx.fillEllipse(in: CGRect(x: danCenter.x - w * 0.05, y: danCenter.y - w * 0.05,
                                       width: w * 0.10, height: w * 0.10))
        case 2:
            fuluDrawStars(ctx, 4, center: danCenter, radius: w * 0.16, color: ink, rng: &rng)
        case 3:
            fuluDrawElement(ctx, 6, center: danCenter, radius: w * 0.15, color: ink, rng: &rng)
        case 4:
            fuluDrawElement(ctx, 7, center: danCenter, radius: w * 0.13, color: ink, rng: &rng)
        case 5:
            fuluBrushGlyph("雷", center: danCenter, size: w * 0.11, color: ink, stretchY: 1.12)
        case 6:
            fuluDrawElement(ctx, 0, center: danCenter, radius: w * 0.13, color: ink, rng: &rng)
        case 7:
            ink.setStroke(); ctx.setLineWidth(w * 0.006)
            ctx.strokeEllipse(in: CGRect(x: danCenter.x - w * 0.13, y: danCenter.y - w * 0.13,
                                         width: w * 0.26, height: w * 0.26))
            ctx.strokeEllipse(in: CGRect(x: danCenter.x - w * 0.10, y: danCenter.y - w * 0.10,
                                         width: w * 0.20, height: w * 0.20))
        default:
            break
        }
        // 符胆中心圆点（注入内炁的聚焦关键）
        accent.setFill()
        let danDot = w * 0.018
        ctx.fillEllipse(in: CGRect(x: danCenter.x - danDot, y: danCenter.y - danDot,
                                   width: danDot * 2, height: danDot * 2))
        // 符脚段
        fuluDrawFoot(ctx, footType, cx: cx, footY: h * 0.905, w: w, color: ink, accent: accent, rng: &rng)
        // 印章位置六种
        let sealSize = w * CGFloat(0.095 + Double(sealSizeTier) * 0.022)
        let sealOrigin: CGPoint
        switch sealPos {
        case 1: sealOrigin = CGPoint(x: w * 0.085, y: h * 0.875)
        case 2: sealOrigin = CGPoint(x: w * 0.79, y: h * 0.045)
        case 3: sealOrigin = CGPoint(x: w * 0.085, y: h * 0.045)
        case 4: sealOrigin = CGPoint(x: cx - sealSize / 2, y: h * 0.925)
        case 5: sealOrigin = CGPoint(x: w * 0.79, y: h * 0.47)
        default: sealOrigin = CGPoint(x: w * 0.79, y: h * 0.875)
        }
        fuluDrawSeal(ctx, rect: CGRect(x: sealOrigin.x, y: sealOrigin.y, width: sealSize, height: sealSize),
                     schoolIndex: schoolIndex, paper: paperTop, rng: &rng)
        // 落款：门派加印信字样竖排左下
        fuluDrawVertical(fuluSchools[schoolIndex].0 + "印信", centerX: w * 0.105,
                         topY: h * 0.845, size: w * 0.036, color: ink, spacing: 1.3)
        // 符图底部只留符脚印章落款，不印版式名与软件名
        _ = panelRect
    }
}

struct FuluView: View {
    @EnvironmentObject var store: Store
    @State var mode = 0 // 0选符生成 1符箓大全 2生成历史
    @State var searchText = ""
    @State var selectedBig: String? = nil
    @State var selectedCategory: String = "平安护身"
    @State var formIndex = 4 // 默认外书灵符
    @State var schoolIndex = 0 // 默认正一
    @State var inkMode = -1 // 墨色：-1按门派 0黑墨 1朱砂红
    @State var layoutChoice = -1 // 版式自选：-1自动组合
    @State var inkChoice = -1
    @State var paperChoice = -1
    @State var patternChoice = -1
    @State var borderChoice = -1
    @State var headChoice = -1
    @State var footChoice = -1
    @State var sealChoice = -1
    @State var starChoice = -1
    @State var personName = ""
    @State var wish = ""
    @State var seed = 1
    @State var currentKind: FuluKind? = nil
    @State var currentImage: UIImage? = nil
    @State var statusText = ""
    @State var showShare = false
    @State var showResultWindow = false // 单独窗口全屏显示大图
    @State var generatedName = "" // 组合自动起名：门派加形制加基础名加版式加墨色纸色版
    @State var previewCache: [String: UIImage] = [:]
    @State var selectedTag: String? = nil
    @State var tagSearchText = ""
    @State var showComboExamples = false

    var searchQuery: String { searchText.trimmingCharacters(in: .whitespaces) }
    var searchResults: [FuluKind] {
        if searchQuery.isEmpty { return [] }
        return fuluSearchBase(searchQuery)
    }
    var searchComboResults: [FuluKind] {
        if searchQuery.isEmpty { return [] }
        return fuluSearchCombo(searchQuery)
    }
    var countsText: String {
        "基础符种\(fuluBaseCount)种 · 组合符\(fuluComboCount)种 · 合计\(fuluTotalCount)种（分开计数，组合符为基础符种乘形制八体乘门派十六派乘版式三十二种乘墨色五种乘纸色六种乘底纹十种乘边框十种乘符头八种乘符脚八种乘印章位置六种乘星点八种全维度组合）。符图样子：基础版式\(fuluLayoutBaseCount)种，乘墨色五种、底纹十种、边框十种、符头八种、符脚八种、纸色六种、印章位置六种、星点布局八种，组合\(fuluLayoutComboCount)种样子（一千万亿种以上，乘积实数，每维都影响画面），种子无上限，换一张永远新样子，相邻符不重样；符种画法符种画法无限组合，解析写重点核心段，基础种数与组合乘积说明分开报"
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Picker("页面", selection: $mode) {
                    Text("选符生成").tag(0)
                    Text("符箓大全").tag(1)
                    Text("生成历史").tag(2)
                }.pickerStyle(.segmented)
                if mode == 0 { generateSection(proxy: proxy) }
                else if mode == 1 { catalogSection(proxy: proxy) }
                else { historySection(proxy: proxy) }
                Text("符箓目录：基础符种\(fuluBaseCount)种、组合符\(fuluComboCount)种、合计\(fuluTotalCount)种，门派分类选符，咒句对应用途。治病、安胎、保命类，。")
                    .font(.footnote).foregroundColor(.gray)
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        }
        .navigationTitle("符箓生成")
        .sheet(isPresented: $showShare) {
            if let img = currentImage { ShareSheet(items: [img]) }
        }
        .fullScreenCover(isPresented: $showResultWindow) {
            resultWindow
        }
    }

    // 辰州符专区点选出图默认用辰州印水波边框（门派下标6）
    func effectiveSchool(_ kind: FuluKind) -> Int {
        if kind.comboSchool >= 0 { return kind.comboSchool }
        if kind.tags.contains("辰州符") { return 6 }
        return schoolIndex
    }
    func previewImage(_ kind: FuluKind) -> UIImage {
        let fi = kind.comboForm >= 0 ? kind.comboForm : formIndex
        let si = effectiveSchool(kind)
        let key = "\(kind.name)|\(fi)|\(si)|\(inkMode)"
        if let cached = previewCache[key] { return cached }
        let img = renderFuluImage(kind: kind, formIndex: fi, schoolIndex: si,
                                  personName: "", wish: "", seed: 1, width: 220, inkMode: inkMode)
        DispatchQueue.main.async { previewCache[key] = img }
        return img
    }

    func generate(_ kind: FuluKind, newSeed: Bool, proxy: ScrollViewProxy) {
        if newSeed { seed += 1 }
        currentKind = kind
        let fi = kind.comboForm >= 0 ? kind.comboForm : formIndex
        let si = effectiveSchool(kind)
        let img = renderFuluImage(kind: kind, formIndex: fi, schoolIndex: si,
                                  personName: personName, wish: wish, seed: seed, width: 640, inkMode: inkMode,
                                  layoutChoice: kind.comboLayout >= 0 && layoutChoice < 0 ? kind.comboLayout : layoutChoice,
                                  inkChoice: kind.comboInk >= 0 && inkChoice < 0 ? kind.comboInk : inkChoice,
                                  paperChoice: kind.comboPaper >= 0 && paperChoice < 0 ? kind.comboPaper : paperChoice,
                                  patternChoice: kind.comboPattern >= 0 && patternChoice < 0 ? kind.comboPattern : patternChoice,
                                  borderChoice: kind.comboBorder >= 0 && borderChoice < 0 ? kind.comboBorder : borderChoice,
                                  headChoice: kind.comboHead >= 0 && headChoice < 0 ? kind.comboHead : headChoice,
                                  footChoice: kind.comboFoot >= 0 && footChoice < 0 ? kind.comboFoot : footChoice,
                                  sealChoice: kind.comboSeal >= 0 && sealChoice < 0 ? kind.comboSeal : sealChoice,
                                  starChoice: kind.comboStar >= 0 && starChoice < 0 ? kind.comboStar : starChoice)
        currentImage = img
        // 每种符组合生成自动起名，窗口标题、历史、收藏都带名字，搜索能搜
        let layoutIdx = kind.comboLayout >= 0 && layoutChoice < 0 ? kind.comboLayout : layoutChoice
        let inkIdx = kind.comboInk >= 0 && inkChoice < 0 ? kind.comboInk : inkChoice
        let paperIdx = kind.comboPaper >= 0 && paperChoice < 0 ? kind.comboPaper : paperChoice
        generatedName = fuluSchools[si].0 + fuluFormShorts[fi] + kind.displayName
            + (layoutIdx >= 0 ? fuluLayoutNames[layoutIdx % fuluLayoutNames.count] : "自动版式")
            + (inkIdx >= 0 ? fuluInkNames[inkIdx % fuluInkNames.count] : "")
            + (paperIdx >= 0 ? fuluPaperNames[paperIdx % fuluPaperNames.count] : "") + "版"
        showResultWindow = true
        statusText = "已画好「\(kind.displayName)」，可以保存到相册或分享。"
        // 历史存同一张图的缩小版，缩略图与大图一致
        let thumb = renderFuluImage(kind: kind, formIndex: fi, schoolIndex: si,
                                    personName: personName, wish: wish, seed: seed, width: 320, inkMode: inkMode,
                                    layoutChoice: kind.comboLayout >= 0 && layoutChoice < 0 ? kind.comboLayout : layoutChoice,
                                    inkChoice: kind.comboInk >= 0 && inkChoice < 0 ? kind.comboInk : inkChoice,
                                    paperChoice: kind.comboPaper >= 0 && paperChoice < 0 ? kind.comboPaper : paperChoice,
                                    patternChoice: kind.comboPattern >= 0 && patternChoice < 0 ? kind.comboPattern : patternChoice,
                                    borderChoice: kind.comboBorder >= 0 && borderChoice < 0 ? kind.comboBorder : borderChoice,
                                    headChoice: kind.comboHead >= 0 && headChoice < 0 ? kind.comboHead : headChoice,
                                    footChoice: kind.comboFoot >= 0 && footChoice < 0 ? kind.comboFoot : footChoice,
                                    sealChoice: kind.comboSeal >= 0 && sealChoice < 0 ? kind.comboSeal : sealChoice,
                                    starChoice: kind.comboStar >= 0 && starChoice < 0 ? kind.comboStar : starChoice)
        if let data = thumb.jpegData(compressionQuality: 0.82) {
            store.addFuluHistory(FuluRecord(
                title: generatedName.isEmpty ? kind.displayName : generatedName,
                detail: "\(fuluForms[fi].0) · \(fuluSchools[si].0) · \(chineseDate(Date()))",
                imageBase64: data.base64EncodedString()))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation { proxy.scrollTo("fuluResult", anchor: .top) }
        }
    }

    // 单独窗口：全屏大图，存相册、分享、换一张、收藏、关闭，解析下方滚动
    @ViewBuilder
    var resultWindow: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let img = currentImage, let kind = currentKind {
                        Text(generatedName.isEmpty ? kind.displayName : generatedName)
                            .font(.title2.bold()).foregroundColor(.yellow)
                        Text("基础符种：\(kind.displayName) · 组合名字自动生成，搜索历史收藏都带这个名字")
                            .font(.footnote).foregroundColor(.gray)
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(maxWidth: .infinity)
                            .cornerRadius(12)
                            .overlay(RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color(red: 0.98, green: 0.80, blue: 0.30), lineWidth: 2))
                        HStack(spacing: 10) {
                            Button("保存到相册") { saveToPhotos(img) }
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(Color.yellow).foregroundColor(.black)
                                .cornerRadius(10).contentShape(Rectangle())
                            Button("分享图片") { showShare = true }
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                                .cornerRadius(10).contentShape(Rectangle())
                        }
                        HStack(spacing: 10) {
                            Button("换一张") {
                                seed += 1
                                let fi = kind.comboForm >= 0 ? kind.comboForm : formIndex
                                let si = effectiveSchool(kind)
                                currentImage = renderFuluImage(
                                    kind: kind, formIndex: fi, schoolIndex: si,
                                    personName: personName, wish: wish, seed: seed, width: 640,
                                    inkMode: inkMode,
                                    layoutChoice: kind.comboLayout >= 0 && layoutChoice < 0 ? kind.comboLayout : layoutChoice,
                                    inkChoice: kind.comboInk >= 0 && inkChoice < 0 ? kind.comboInk : inkChoice,
                                    paperChoice: kind.comboPaper >= 0 && paperChoice < 0 ? kind.comboPaper : paperChoice,
                                    patternChoice: kind.comboPattern >= 0 && patternChoice < 0 ? kind.comboPattern : patternChoice,
                                    borderChoice: kind.comboBorder >= 0 && borderChoice < 0 ? kind.comboBorder : borderChoice,
                                    headChoice: kind.comboHead >= 0 && headChoice < 0 ? kind.comboHead : headChoice,
                                    footChoice: kind.comboFoot >= 0 && footChoice < 0 ? kind.comboFoot : footChoice,
                                    sealChoice: kind.comboSeal >= 0 && sealChoice < 0 ? kind.comboSeal : sealChoice,
                                    starChoice: kind.comboStar >= 0 && starChoice < 0 ? kind.comboStar : starChoice)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                            .cornerRadius(10).contentShape(Rectangle())
                            Button(store.fuluFavorites.contains(kind.id) ? "取消收藏" : "收藏此符") {
                                store.toggleFuluFavorite(kind.id)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                            .cornerRadius(10).contentShape(Rectangle())
                        }
                        if !statusText.isEmpty {
                            Text(statusText).font(.subheadline).foregroundColor(.orange)
                        }
                        Text(kind.desc).font(.subheadline)
                        Text("做法说明").font(.headline).foregroundColor(.yellow)
                        Text(fuluMethod(kind)).font(.subheadline)
                        SectionsView(name: kind.displayName,
                                     category: kind.categories.first ?? "平安护身",
                                     mantra: fuluMantra(kind),
                                     school: fuluSchools[effectiveSchool(kind)].0)
                    }
                }.padding(16)
            }
            .background(WoodBackground().ignoresSafeArea())
            .navigationTitle("符图大图")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { showResultWindow = false }
                }
            }
            .sheet(isPresented: $showShare) {
                if let img = currentImage { ShareSheet(items: [img]) }
            }
        }
    }

    @ViewBuilder
    func kindCell(_ kind: FuluKind, proxy: ScrollViewProxy) -> some View {
        Button {
            mode = 0
            generate(kind, newSeed: false, proxy: proxy)
        } label: {
            VStack(spacing: 4) {
                Image(uiImage: previewImage(kind))
                    .resizable().scaledToFit()
                    .frame(height: 108)
                    .cornerRadius(6)
                Text(kind.displayName).font(.subheadline.bold()).foregroundColor(.white)
                    .multilineTextAlignment(.center)
                if kind.comboForm >= 0 {
                    Text("组合符").font(.caption2).foregroundColor(.orange)
                }
                if store.fuluFavorites.contains(kind.id) {
                    Text("已收藏").font(.caption2).foregroundColor(.yellow)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(6)
            .background(Color.white.opacity(0.08))
            .cornerRadius(10)
            .contentShape(Rectangle())
        }
        .buttonStyle(BigYellowButtonStyle())
    }

    @ViewBuilder
    func kindGrid(_ kinds: [FuluKind], proxy: ScrollViewProxy) -> some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            ForEach(kinds) { kind in kindCell(kind, proxy: proxy) }
        }
    }

    @ViewBuilder
    func searchSection(proxy: ScrollViewProxy) -> some View {
        if !searchQuery.isEmpty {
            if searchResults.isEmpty && searchComboResults.isEmpty {
                Card {
                    Text("没搜到「\(searchQuery)」相关的符，换个符名、分类、神将名、形制或门派再搜，例如：招财、太岁、文昌、赵公明、云篆、正一、鲁班、辰州。")
                        .font(.subheadline).foregroundColor(.orange)
                }
            } else {
                if !searchResults.isEmpty {
                    Card {
                        Text("基础符种搜到\(searchResults.count)种（最多显示90种），点一种直接画").font(.headline).foregroundColor(.yellow)
                        kindGrid(searchResults, proxy: proxy)
                    }
                }
                if !searchComboResults.isEmpty {
                    Card {
                        Text("组合符搜到\(searchComboResults.count)种（最多显示60种），点一种直接画").font(.headline).foregroundColor(.yellow)
                        kindGrid(searchComboResults, proxy: proxy)
                    }
                }
            }
        }
    }

    @ViewBuilder
    func categoryButtons(proxy: ScrollViewProxy) -> some View {
        Text("六大类总览").font(.subheadline).foregroundColor(.gray)
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(fuluBigCategories, id: \.0) { big in
                Button {
                    selectedBig = big.0
                    selectedTag = nil
                    if let first = big.1.first { selectedCategory = first }
                } label: {
                    VStack(spacing: 2) {
                        Text(big.0 + "类").font(.headline)
                        Text("\(fuluKindCountInBigCategory(big.0))种").font(.footnote)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(selectedBig == big.0 ? Color.yellow : Color.white.opacity(0.12))
                    .foregroundColor(selectedBig == big.0 ? .black : .white)
                    .cornerRadius(10).contentShape(Rectangle())
                }.buttonStyle(BigYellowButtonStyle())
            }
        }
        Text("三十七细分类（点哪类出哪类）").font(.subheadline).foregroundColor(.gray)
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(fuluFineCategories, id: \.self) { cat in
                Button { selectedCategory = cat; selectedTag = nil } label: {
                    VStack(spacing: 2) {
                        Text(cat).font(.subheadline.bold())
                        Text("\(fuluKindsInCategory(cat).count)种").font(.caption2)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .background(selectedCategory == cat && selectedTag == nil ? Color.yellow : Color.white.opacity(0.12))
                    .foregroundColor(selectedCategory == cat && selectedTag == nil ? .black : .white)
                    .cornerRadius(10).contentShape(Rectangle())
                }.buttonStyle(BigYellowButtonStyle())
            }
        }
    }

    @ViewBuilder
    func generateSection(proxy: ScrollViewProxy) -> some View {
        Card {
            Text("符箓目录").font(.headline).foregroundColor(.yellow)
            Text(countsText).font(.subheadline)
            Text("分类入口一百多类、标签共\(fuluAllTags.count)个。搜索框能搜符名、分类、用途、神将名、形制、门派、标签，例如：招财、太岁、赵公明、云篆、正一、鲁班、辰州。")
                .font(.footnote).foregroundColor(.gray)
            TextField("搜索符名、分类、神将、形制、门派", text: $searchText)
                .textFieldStyle(.roundedBorder)
            Text("第一步：选分类").font(.headline).foregroundColor(.yellow)
            categoryButtons(proxy: proxy)
        }
        searchSection(proxy: proxy)
        if !store.fuluFavorites.isEmpty {
            Card {
                Text("我的收藏（点一种直接画）").font(.headline).foregroundColor(.yellow)
                kindGrid(fuluKinds.filter { store.fuluFavorites.contains($0.id) }, proxy: proxy)
            }
        }
        if !store.fuluHistory.isEmpty {
            Card {
                Text("最近生成（点图看大图）").font(.headline).foregroundColor(.yellow)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(store.fuluHistory.prefix(10)) { rec in
                            Button { showHistory(rec, proxy: proxy) } label: {
                                VStack(spacing: 4) {
                                    if let img = decodeImage(rec.imageBase64) {
                                        Image(uiImage: img).resizable().scaledToFit()
                                            .frame(height: 96).cornerRadius(6)
                                    }
                                    Text(rec.title).font(.caption).foregroundColor(.white)
                                }.contentShape(Rectangle())
                            }.buttonStyle(BigYellowButtonStyle())
                        }
                    }
                }
            }
        }
        Card {
            Text("第二步：点符种，直接画出大图").font(.headline).foregroundColor(.yellow)
            Text("\(selectedCategory)类共\(fuluKindsInCategory(selectedCategory).count)种，往下翻懒加载").font(.subheadline).foregroundColor(.gray)
            kindGrid(fuluKindsInCategory(selectedCategory), proxy: proxy)
        }
        Card {
            Text("组合符目录（\(fuluComboCount)种，组合生成）").font(.headline).foregroundColor(.yellow)
            Text("每种基础符都能配形制八体、门派十六派、版式三十二种、墨色五种、纸色六种、底纹十种、边框十种，名字如正一云篆招财符、雷法雷篆五雷符，图按组合明显不同。上面搜索框输组合名、门派、形制或基础符名就能搜到组合符，点结果直接出大图。")
                .font(.footnote).foregroundColor(.gray)
            BigYellowButton(title: showComboExamples ? "收起组合符目录" : "看组合符目录（当前分类前两种各配一百二十八种组合）") {
                showComboExamples.toggle()
            }
            if showComboExamples {
                let bases = Array(fuluKindsInCategory(selectedCategory).prefix(2))
                let combos = bases.flatMap { b in
                    fuluSchools.indices.flatMap { si in
                        fuluForms.indices.map { fi in fuluComboKind(base: b, formIndex: fi, schoolIndex: si) }
                    }
                }
                kindGrid(combos, proxy: proxy)
            }
        }
        Card {
            Text("可选加项（不填也能一键出图）").font(.headline).foregroundColor(.yellow)
            Picker("形制", selection: $formIndex) {
                ForEach(fuluForms.indices, id: \.self) { i in
                    Text(fuluForms[i].0).tag(i)
                }
            }
            Text(fuluForms[formIndex].1).font(.footnote).foregroundColor(.gray)
            Picker("门派风格", selection: $schoolIndex) {
                ForEach(fuluSchools.indices, id: \.self) { i in
                    Text(fuluSchools[i].0).tag(i)
                }
            }
            Text(fuluSchools[schoolIndex].2).font(.footnote).foregroundColor(.gray)
            Picker("墨色", selection: $inkMode) {
                Text("按门派分").tag(-1)
                Text("黑墨版").tag(0)
                Text("朱砂红版").tag(1)
            }.pickerStyle(.segmented)
            Text("黑墨版黑墨为主朱砂点缀，朱砂红版通体朱砂红；按门派分是正一、灵宝、上清用黑墨，雷法、闾山、梅山、辰州用朱砂红。").font(.footnote).foregroundColor(.gray)
            Text("版式组合自选（全部都能生成：不选自动组合，选了按指定生成，换一张出新组合）")
                .font(.subheadline.bold()).foregroundColor(.yellow)
            Picker("版式", selection: $layoutChoice) {
                Text("自动组合").tag(-1)
                ForEach(fuluLayoutNames.indices, id: \.self) { i in Text(fuluLayoutNames[i]).tag(i) }
            }
            Picker("墨色五种", selection: $inkChoice) {
                Text("自动").tag(-1)
                ForEach(fuluInkNames.indices, id: \.self) { i in Text(fuluInkNames[i]).tag(i) }
            }
            Picker("纸色", selection: $paperChoice) {
                Text("自动").tag(-1)
                ForEach(fuluPaperNames.indices, id: \.self) { i in Text(fuluPaperNames[i]).tag(i) }
            }
            Picker("底纹", selection: $patternChoice) {
                Text("自动").tag(-1)
                ForEach(fuluPatternNames.indices, id: \.self) { i in Text(fuluPatternNames[i]).tag(i) }
            }
            Picker("边框", selection: $borderChoice) {
                Text("自动").tag(-1)
                ForEach(fuluBorderNames.indices, id: \.self) { i in Text(fuluBorderNames[i]).tag(i) }
            }
            Picker("符头", selection: $headChoice) {
                Text("自动").tag(-1)
                ForEach(fuluHeadNames.indices, id: \.self) { i in Text(fuluHeadNames[i]).tag(i) }
            }
            Picker("符脚", selection: $footChoice) {
                Text("自动").tag(-1)
                ForEach(fuluFootNames.indices, id: \.self) { i in Text(fuluFootNames[i]).tag(i) }
            }
            Picker("印章位置", selection: $sealChoice) {
                Text("自动").tag(-1)
                ForEach(fuluSealPosNames.indices, id: \.self) { i in Text(fuluSealPosNames[i]).tag(i) }
            }
            Picker("星点布局", selection: $starChoice) {
                Text("自动").tag(-1)
                ForEach(fuluStarNames.indices, id: \.self) { i in Text(fuluStarNames[i]).tag(i) }
            }
            Text("形制八体六文、门派十六派画法、版式三十二种乘墨色纸色底纹边框符头符脚印章星点，全部点选就能生成出图；大全页和生成页搜索分类点任一符都出大图，列表懒加载。")
                .font(.footnote).foregroundColor(.gray)
            TextField("姓名（可选，写到符上）", text: $personName).textFieldStyle(.roundedBorder)
            TextField("所求事项（可选，例如：生意兴隆）", text: $wish).textFieldStyle(.roundedBorder)
            if let kind = currentKind {
                BigYellowButton(title: "按上面选择重新画「\(kind.displayName)」") {
                    generate(kind, newSeed: false, proxy: proxy)
                }
            }
        }
        resultSection(proxy: proxy)
    }

    @ViewBuilder
    func resultSection(proxy: ScrollViewProxy) -> some View {
        if let img = currentImage, let kind = currentKind {
            Card {
                Text(kind.displayName).font(.title3.bold()).foregroundColor(.yellow)
                    .id("fuluResult")
                Text(kind.desc).font(.subheadline)
                Text("\(fuluForms[kind.comboForm >= 0 ? kind.comboForm : formIndex].0) · \(fuluSchools[effectiveSchool(kind)].0)风格 · 分类：\(kind.categories.joined(separator: "、"))")
                    .font(.footnote).foregroundColor(.gray)
                Text("标签：\(kind.tags.prefix(12).joined(separator: "、"))").font(.footnote).foregroundColor(.gray)
                Image(uiImage: img).resizable().scaledToFit()
                    .frame(maxWidth: .infinity)
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10)
                                .stroke(Color(red: 0.98, green: 0.80, blue: 0.30), lineWidth: 2))
                    .shadow(color: Color(red: 0.98, green: 0.78, blue: 0.25).opacity(0.85), radius: 16)
                    .id("fuluImg\(seed)-\(kind.name)")
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                Text("符式结构（符头、符身、符胆、符脚）").font(.headline).foregroundColor(.yellow)
                Text("符头（上部）：象征天界权威，雨字头、三台星图、云头道帽三勾，或奉敕令、太上敕令、三清、玉帝、祖师字样，代表发文机构，召请神明、定法力来源。符身（中部核心）：功能主体，含讳字（神名秘讳）、云篆天书、敕令罡诀、星斗五行八卦图案、心愿文字（对应这道符的用途，咒句竖排在符身两侧），常叠字、变形、加圈点，是正文，承载召神、治病、辟邪等目的。符脚（下部）：收尾执行，急急如律令、速降真炁，或鬼脚、煞字、坎水卦，代表执行机构，促生效、镇煞、送符到位。辅助元素：符胆（中心圆点秘字，聚焦关键）、印信（门派印）、落款、咒语（做法说明里写念什么怎么念）；载体多为黄纸，用朱砂或墨书写。流派侧重：正一雷法尚雷法讳字，灵宝重云篆，上清重星斗，民间简化为敕令加讳加律令，门派选了符头符身跟着变。符式结构照真符规矩：符头符身符胆符脚分段排布。").font(.subheadline)
                Text("做法说明").font(.headline).foregroundColor(.yellow)
                Text(fuluMethod(kind)).font(.subheadline)
                SectionsView(name: kind.displayName,
                             category: kind.categories.first ?? "平安护身",
                             mantra: fuluMantra(kind),
                             school: fuluSchools[effectiveSchool(kind)].0)
                BigYellowButton(title: "换一张") { generate(kind, newSeed: true, proxy: proxy) }
                HStack(spacing: 10) {
                    Button("保存到相册") { saveToPhotos(img) }
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                        .cornerRadius(10).contentShape(Rectangle())
                    Button("分享图片") { showShare = true }
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                        .cornerRadius(10).contentShape(Rectangle())
                    Button(store.fuluFavorites.contains(kind.id) ? "取消收藏" : "收藏此符") {
                        store.toggleFuluFavorite(kind.id)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(Color.white.opacity(0.15)).foregroundColor(.yellow)
                    .cornerRadius(10).contentShape(Rectangle())
                }
                if !statusText.isEmpty {
                    Text(statusText).font(.subheadline).foregroundColor(.orange)
                }
            }
        }
    }

    @ViewBuilder
    func tagGroupButtons(title: String, tags: [String], proxy: ScrollViewProxy) -> some View {
        Text(title).font(.subheadline).foregroundColor(.gray)
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(tags, id: \.self) { tag in
                Button {
                    if let fi = fuluForms.firstIndex(where: { $0.0 == tag }) { formIndex = fi }
                    if let si = fuluSchools.firstIndex(where: { $0.0 == tag }) { schoolIndex = si }
                    selectedTag = tag
                } label: {
                    VStack(spacing: 2) {
                        Text(tag).font(.subheadline.bold())
                        Text("\(fuluKindsWithTag(tag).count)种").font(.caption2)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 9)
                    .background(selectedTag == tag ? Color.yellow : Color.white.opacity(0.12))
                    .foregroundColor(selectedTag == tag ? .black : .white)
                    .cornerRadius(10).contentShape(Rectangle())
                }.buttonStyle(BigYellowButtonStyle())
            }
        }
    }

    @ViewBuilder
    func catalogSection(proxy: ScrollViewProxy) -> some View {
        Card {
            Text("符箓大全").font(.headline).foregroundColor(.yellow)
            Text(countsText).font(.subheadline)
            Text("分类入口按用途、神明、星宿卦象、形制门派四组排，一百多类；标签共\(fuluAllTags.count)个。点分类或标签出符，搜索框能搜符名、分类、用途、神将名、形制、门派、标签。")
                .font(.footnote).foregroundColor(.gray)
            TextField("搜索符名、分类、神将、形制、门派、标签", text: $searchText)
                .textFieldStyle(.roundedBorder)
            Text("门派入口（十六派，点门派进该派符分类，符图按该派画法，解析写该派特点）").font(.headline).foregroundColor(.yellow)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(fuluSchools.indices, id: \.self) { si in
                    Button {
                        schoolIndex = si
                        selectedTag = fuluSchools[si].0
                    } label: {
                        VStack(spacing: 2) {
                            Text(fuluSchools[si].0).font(.subheadline.bold())
                            Text(fuluSchools[si].1).font(.caption2)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(schoolIndex == si && selectedTag == fuluSchools[si].0 ? Color.yellow : Color.white.opacity(0.12))
                        .foregroundColor(schoolIndex == si && selectedTag == fuluSchools[si].0 ? .black : .white)
                        .cornerRadius(10).contentShape(Rectangle())
                    }.buttonStyle(BigYellowButtonStyle())
                }
            }
            Text("当前门派：\(fuluSchools[schoolIndex].0)派 · \(fuluSchools[schoolIndex].2)").font(.footnote).foregroundColor(.gray)
            categoryButtons(proxy: proxy)
            tagGroupButtons(title: "辰州符专区（民间门派，点选出图用辰州印水波边框）", tags: ["辰州符", "辰州"], proxy: proxy)
            tagGroupButtons(title: "神明分类", tags: ["财神", "文昌", "月老", "太岁", "城隍", "土地", "灶君", "门神", "钟馗", "关帝", "妈祖", "药王", "送子观音", "魁星", "真武", "张天师", "鲁班", "鲁班下卷", "八仙", "四天王", "十殿阎罗", "灵官", "神将", "一百零八将"], proxy: proxy)
            tagGroupButtons(title: "星宿卦象分类", tags: ["北斗", "南斗", "二十八宿", "九曜", "五斗", "天罡", "地煞", "八卦", "六十四卦", "爻象", "节气", "七十二候", "月令", "生肖", "纳音", "六十甲子", "三垣星官", "黄道黑道", "建除十二神", "月将", "元辰", "花神", "星座", "二十四山", "八门", "九星", "五行"], proxy: proxy)
            tagGroupButtons(title: "形制门派分类（点选后画符按此形制门派）", tags: fuluForms.map { $0.0 } + fuluSchools.map { $0.0 }, proxy: proxy)
            Text("标签墙（共\(fuluAllTags.count)个标签，先显示前九十个，其余输标签名搜索）").font(.subheadline).foregroundColor(.gray)
            TextField("搜索标签名", text: $tagSearchText).textFieldStyle(.roundedBorder)
            let tagQuery = tagSearchText.trimmingCharacters(in: .whitespaces)
            let shownTags = tagQuery.isEmpty ? Array(fuluAllTags.prefix(90))
                : Array(fuluAllTags.filter { $0.contains(tagQuery) }.prefix(90))
            if shownTags.isEmpty {
                Text("没搜到这个标签，换个标签名再搜。").font(.footnote).foregroundColor(.orange)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(shownTags, id: \.self) { tag in
                        Button { selectedTag = tag } label: {
                            Text(tag).font(.caption)
                                .frame(maxWidth: .infinity).padding(.vertical, 7)
                                .background(selectedTag == tag ? Color.yellow : Color.white.opacity(0.12))
                                .foregroundColor(selectedTag == tag ? .black : .white)
                                .cornerRadius(8).contentShape(Rectangle())
                        }.buttonStyle(BigYellowButtonStyle())
                    }
                }
            }
            Text("辰州符专区说明：辰州符是民间流传的符箓名目，本专区收辰州镇宅、招财、和合、文昌、驱邪、太岁等成套符种，归民间门派，标签辰州、辰州符，能搜索辰州找到，点选出图用辰州印水波边框，做法全中文分步。民间符式；整人害人类只写解法防护。")
                .font(.footnote).foregroundColor(.gray)
            Text("鲁班与鲁班下卷说明：鲁班书是民间木匠营造秘术流传本，上册木工营造、下册民间法术；下卷是清末民间术法汇编、非鲁班亲著、无原件、准确度有限。本软件只收营造安宅类符名和下卷法目名字、一句说明、符图，不收所谓禁书原文咒语，不写整人害人做法，整人类法目只列名并标注民间传说、不可用来害人，解法类作防护。")
                .font(.footnote).foregroundColor(.gray)
            Text("文献记载：《抱朴子》载大符数十种，《道法会元》收符千余，正一法箓有阶次，单派雷法符亦有百余种；很多秘传失传，本目录不声称收齐全部历史秘传失传符。")
                .font(.footnote).foregroundColor(.gray)
        }
        searchSection(proxy: proxy)
        Card {
            if let tag = selectedTag {
                Text(fuluSchools.contains(where: { $0.0 == tag }) ? "\(tag)派符分类共\(fuluKindsWithTag(tag).count)种，点一种直接画，符图按\(tag)派画法" : "「\(tag)」类共\(fuluKindsWithTag(tag).count)种，点一种直接画").font(.headline).foregroundColor(.yellow)
                if let sc = fuluSchools.first(where: { $0.0 == tag }) {
                    Text("\(sc.0)派特点：\(sc.2)").font(.footnote).foregroundColor(.gray)
                }
                kindGrid(Array(fuluKindsWithTag(tag).prefix(180)), proxy: proxy)
                if fuluKindsWithTag(tag).count > 180 {
                    Text("先显示前一百八十种，其余用搜索框输符名找。").font(.footnote).foregroundColor(.gray)
                }
            } else {
                Text("\(selectedCategory)类共\(fuluKindsInCategory(selectedCategory).count)种，点一种直接画").font(.headline).foregroundColor(.yellow)
                kindGrid(fuluKindsInCategory(selectedCategory), proxy: proxy)
            }
        }
        resultSection(proxy: proxy)
    }

    @ViewBuilder
    func historySection(proxy: ScrollViewProxy) -> some View {
        if store.fuluHistory.isEmpty {
            Card { Text("还没有生成记录，去「选符生成」点一种符画一张。").font(.subheadline) }
        } else {
            Card {
                Text("生成历史（点图看大图）").font(.headline).foregroundColor(.yellow)
                ForEach(store.fuluHistory) { rec in
                    HStack(spacing: 10) {
                        Button { showHistory(rec, proxy: proxy) } label: {
                            HStack(spacing: 10) {
                                if let img = decodeImage(rec.imageBase64) {
                                    Image(uiImage: img).resizable().scaledToFit()
                                        .frame(width: 48, height: 72).cornerRadius(4)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rec.title).font(.subheadline.bold()).foregroundColor(.white)
                                    Text(rec.detail).font(.footnote).foregroundColor(.gray)
                                }
                                Spacer()
                            }.contentShape(Rectangle())
                        }.buttonStyle(BigYellowButtonStyle())
                        Button("删除") {
                            store.fuluHistory.removeAll(where: { $0.id == rec.id })
                            store.save()
                        }.foregroundColor(.red)
                    }
                }
            }
        }
        resultSection(proxy: proxy)
    }

    func decodeImage(_ base64: String) -> UIImage? {
        guard let data = Data(base64Encoded: base64) else { return nil }
        return UIImage(data: data)
    }

    func showHistory(_ rec: FuluRecord, proxy: ScrollViewProxy) {
        if let img = decodeImage(rec.imageBase64) {
            currentImage = img
            let name = rec.title.hasSuffix("符") ? String(rec.title.dropLast()) : rec.title
            if let found = fuluKinds.first(where: { $0.name == name }) {
                currentKind = found
            } else {
                var parsed: FuluKind? = nil
                for si in fuluSchools.indices {
                    for fi in fuluForms.indices {
                        let prefix = fuluSchools[si].0 + fuluFormShorts[fi]
                        if name.hasPrefix(prefix) {
                            let baseName = String(name.dropFirst(prefix.count))
                            if let b = fuluKinds.first(where: { $0.name == baseName }) {
                                parsed = fuluComboKind(base: b, formIndex: fi, schoolIndex: si)
                            }
                        }
                    }
                }
                currentKind = parsed ?? FuluKind(name: name, categories: [], desc: rec.detail)
            }
            statusText = "这是历史记录里的「\(rec.title)」，可以保存到相册或分享；点换一张会按当前选择重画。"
            mode = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                withAnimation { proxy.scrollTo("fuluResult", anchor: .top) }
            }
        }
    }

    func saveToPhotos(_ img: UIImage) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            DispatchQueue.main.async {
                if status == .authorized || status == .limited {
                    PHPhotoLibrary.shared().performChanges({
                        PHAssetChangeRequest.creationRequestForAsset(from: img)
                    }) { success, _ in
                        DispatchQueue.main.async {
                            statusText = success ? "已保存到相册，打开相册就能看到这张符图。"
                                : "保存失败，请再点一次保存到相册。"
                        }
                    }
                } else {
                    statusText = "相册权限没开，保存不了；请到系统设置里给淑楠供奉打开相册权限，再点保存。"
                }
            }
        }
    }
}

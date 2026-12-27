import SwiftUI
import UIKit
import Photos

// MARK: - 神用法器大全
// 法器照真样子画，器形材质纹样每种不同。
// 用途摆法开光保养按传统规矩排布，
// 提醒别花大钱买贵重法器。首页入口开关记住默认开，搜索能搜。

struct FaQiItem: Identifiable {
    var id: String { name }
    var name: String
    var category: String
    var use: String
}

let faQiRaw: [(String, String, String)] = [
    ("桃木剑", "镇宅辟邪", "镇宅辟邪、斩煞挡煞"),
    ("铜钱剑", "镇宅辟邪", "镇宅化煞、挡小人"),
    ("金钱剑", "镇宅辟邪", "镇宅招财两用"),
    ("枣木剑", "镇宅辟邪", "镇宅辟邪、雷击枣木更讲究"),
    ("八卦镜", "镇宅辟邪", "化路冲尖角煞，镜面朝外"),
    ("凸面镜", "镇宅辟邪", "反射煞气、化尖角"),
    ("凹面镜", "镇宅辟邪", "吸纳旺气、化形煞"),
    ("山海镇", "镇宅辟邪", "镇宅化煞、挡路冲"),
    ("山海镇镜", "镇宅辟邪", "山海镇加八卦镜合用"),
    ("泰山石敢当", "镇宅辟邪", "镇宅挡煞、立于门外"),
    ("泰山石", "镇宅辟邪", "镇宅靠山、稳宅"),
    ("虎头牌", "镇宅辟邪", "镇宅辟邪、挂门楣"),
    ("狮咬剑", "镇宅辟邪", "镇宅化煞、剑口朝外"),
    ("桃木斧", "镇宅辟邪", "镇宅辟邪、挂门后"),
    ("桃木牌", "镇宅辟邪", "随身护身、镇宅"),
    ("雷击木", "镇宅辟邪", "辟邪护身、雷击枣木桃木"),
    ("雷击枣木牌", "镇宅辟邪", "随身护身辟邪"),
    ("黑曜石", "镇宅辟邪", "辟邪挡煞、吸负能量说法"),
    ("黑曜石球", "镇宅辟邪", "镇宅辟邪、放玄关"),
    ("照妖镜", "镇宅辟邪", "镇宅辟邪、挂门上"),
    ("风水镜", "镇宅辟邪", "化煞调整气场"),
    ("铜镜", "镇宅辟邪", "镇宅化煞、菱花镜"),
    ("菱花镜", "镇宅辟邪", "镇宅辟邪、古代铜镜式"),
    ("五帝钱", "镇宅辟邪", "镇宅化煞招财，顺治康熙雍正乾隆嘉庆"),
    ("六帝钱", "镇宅辟邪", "镇宅化煞、加道光一枚"),
    ("铜钱编织", "镇宅辟邪", "铜钱串挂门后化煞"),
    ("八卦牌", "镇宅辟邪", "随身护身、镇宅"),
    ("太极牌", "镇宅辟邪", "阴阳调和、护身"),
    ("阴阳鱼", "镇宅辟邪", "阴阳平衡、镇宅"),
    ("河图洛书牌", "镇宅辟邪", "镇宅调气、河图洛书纹"),
    ("九宫八卦牌", "镇宅辟邪", "化煞护身、九宫八卦纹"),
    ("护身符袋", "镇宅辟邪", "装符随身带"),
    ("平安符牌", "镇宅辟邪", "随身保平安"),
    ("太岁牌", "镇宅辟邪", "犯太岁年随身化太岁"),
    ("金光咒牌", "镇宅辟邪", "随身护身、刻金光咒名目"),
    ("大悲咒手环", "镇宅辟邪", "随身护身念诵"),
    ("六字真言手环", "镇宅辟邪", "随身护身、唵嘛呢叭咪吽"),
    ("五色线", "镇宅辟邪", "系手腕辟邪保平安"),
    ("五色绳", "镇宅辟邪", "端午五色绳辟邪"),
    ("红绳", "镇宅辟邪", "系手腕转运辟邪"),
    ("本命年红腰带", "镇宅辟邪", "本命年穿红化太岁说法"),
    ("貔貅", "招财纳福", "招财守财、只进不出说法"),
    ("铜貔貅", "招财纳福", "招财守财、铜制"),
    ("金蟾", "招财纳福", "招财进宝、三足金蟾"),
    ("三足金蟾", "招财纳福", "招财、嘴含铜钱朝屋内"),
    ("聚宝盆", "招财纳福", "聚财守财、放财位"),
    ("金元宝", "招财纳福", "招财进宝摆件"),
    ("摇钱树", "招财纳福", "招财纳福摆件"),
    ("发财树", "招财纳福", "招财绿植、放财位"),
    ("白菜摆件", "招财纳福", "百财聚来、玉白菜"),
    ("金鸡", "招财纳福", "招财辟邪、铜公鸡化桃花煞"),
    ("铜公鸡", "招财纳福", "化桃花煞、招财"),
    ("大象摆件", "招财纳福", "吸水招财、太平有象"),
    ("铜大象", "招财纳福", "招财纳福、象鼻朝内"),
    ("马到成功摆件", "招财纳福", "事业成功、铜马"),
    ("铜马", "招财纳福", "马到成功、事业"),
    ("鲤鱼摆件", "招财纳福", "年年有余、招财"),
    ("双鱼摆件", "招财纳福", "双鱼聚财"),
    ("荷花摆件", "招财纳福", "和合纳福"),
    ("牡丹摆件", "招财纳福", "富贵荣华"),
    ("福禄寿三星", "招财纳福", "福禄寿全、贺寿"),
    ("八仙过海摆件", "招财纳福", "八仙赐福"),
    ("寿桃摆件", "招财纳福", "祝寿延年"),
    ("五福临门牌", "招财纳福", "五福临门挂牌"),
    ("百福图", "招财纳福", "百福挂画"),
    ("百寿图", "招财纳福", "百寿挂画贺寿"),
    ("中国结", "招财纳福", "吉祥纳福挂件"),
    ("大中国结", "招财纳福", "大门玄关纳福"),
    ("福字结", "招财纳福", "福字中国结"),
    ("盘长结", "招财纳福", "盘长吉祥结"),
    ("吉祥结挂件", "招财纳福", "吉祥纳福"),
    ("红灯笼", "招财纳福", "喜庆纳福、门前挂"),
    ("宫灯", "招财纳福", "喜庆纳福"),
    ("走马灯", "招财纳福", "喜庆转运"),
    ("年画", "招财纳福", "新年纳福年画"),
    ("剪纸福字", "招财纳福", "福字窗花纳福"),
    ("窗花", "招财纳福", "新年窗花纳福"),
    ("福字门贴", "招财纳福", "福字贴门纳福"),
    ("对联", "招财纳福", "春联纳福"),
    ("春联", "招财纳福", "新春对联"),
    ("财神贴", "招财纳福", "财神年画贴"),
    ("中堂画", "招财纳福", "中堂挂画镇宅纳福"),
    ("山水画", "招财纳福", "靠山纳福、水主财"),
    ("靠山图", "招财纳福", "背后有靠山"),
    ("旭日东升画", "招财纳福", "事业上升"),
    ("牡丹富贵画", "招财纳福", "富贵荣华画"),
    ("九鱼图", "招财纳福", "九鱼聚财图"),
    ("荷花九鱼图", "招财纳福", "和合聚财图"),
    ("八骏图", "招财纳福", "马到成功图"),
    ("雄鹰展翅画", "招财纳福", "大展宏图"),
    ("孔雀开屏画", "招财纳福", "富贵吉祥"),
    ("喜鹊登梅画", "招财纳福", "喜事临门"),
    ("松鹤图", "招财纳福", "松鹤延年"),
    ("竹子画", "招财纳福", "节节高升"),
    ("梅兰竹菊画", "招财纳福", "四君子高洁"),
    ("松鹤延年摆件", "招财纳福", "延年益寿"),
    ("龟鹤摆件", "招财纳福", "龟鹤延年"),
    ("福鹿摆件", "招财纳福", "福禄双全"),
    ("蝙蝠摆件", "招财纳福", "蝠通福、五福"),
    ("梅花摆件", "招财纳福", "五福梅花"),
    ("竹报平安摆件", "招财纳福", "竹报平安"),
    ("鱼跃龙门摆件", "招财纳福", "跃龙门升迁"),
    ("连中三元摆件", "招财纳福", "考试连中"),
    ("独占鳌头摆件", "招财纳福", "独占鳌头"),
    ("魁星点斗摆件", "招财纳福", "魁星点斗中状元"),
    ("文昌塔", "文昌学业", "旺文昌学业考试"),
    ("七层文昌塔", "文昌学业", "七层文昌塔旺学业"),
    ("九层文昌塔", "文昌学业", "九层文昌塔"),
    ("铜文昌塔", "文昌学业", "铜制文昌塔"),
    ("木文昌塔", "文昌学业", "木制文昌塔"),
    ("文昌笔", "文昌学业", "旺文昌、放书桌"),
    ("文殊塔", "文昌学业", "文殊智慧塔"),
    ("粉水晶", "姻缘桃花", "招桃花人缘"),
    ("粉水晶球", "姻缘桃花", "桃花人缘、放卧室"),
    ("鸳鸯摆件", "姻缘桃花", "夫妻和合"),
    ("和合二仙摆件", "姻缘桃花", "和合姻缘"),
    ("月老像", "姻缘桃花", "求姻缘月老"),
    ("红线", "姻缘桃花", "月老红线姻缘"),
    ("葫芦", "健康平安", "化病气、收煞气"),
    ("铜葫芦", "健康平安", "化五黄二黑病符"),
    ("桃木葫芦", "健康平安", "化病气辟邪"),
    ("葫芦挂件", "健康平安", "随身平安葫芦"),
    ("平安扣", "健康平安", "平安顺遂随身"),
    ("翡翠平安扣", "健康平安", "平安扣玉饰"),
    ("和田玉吊坠", "健康平安", "玉养人平安"),
    ("转运珠", "健康平安", "转运平安随身"),
    ("麒麟", "健康平安", "镇宅送子化煞"),
    ("铜麒麟", "健康平安", "镇宅化煞送子"),
    ("麒麟送子摆件", "健康平安", "求子添丁"),
    ("龙龟", "健康平安", "镇宅化煞延寿"),
    ("铜龙龟", "健康平安", "化煞延寿"),
    ("寿星像", "健康平安", "延寿祝寿"),
    ("门神", "神像供奉", "守门镇宅、贴大门"),
    ("门神画", "神像供奉", "门神年画贴门"),
    ("门神贴", "神像供奉", "门神贴纸"),
    ("钟馗像", "神像供奉", "镇宅辟邪捉鬼"),
    ("钟馗画", "神像供奉", "钟馗镇宅画"),
    ("关公像", "神像供奉", "镇宅招财忠义"),
    ("财神像", "神像供奉", "招财供奉"),
    ("五路财神像", "神像供奉", "五路财神招财"),
    ("赵公明像", "神像供奉", "武财神招财"),
    ("观音像", "神像供奉", "慈悲平安供奉"),
    ("白玉观音", "神像供奉", "玉观音平安"),
    ("送子观音", "神像供奉", "求子观音"),
    ("弥勒像", "神像供奉", "笑口常开纳福"),
    ("妈祖像", "神像供奉", "平安护佑妈祖"),
    ("土地公像", "神像供奉", "土地公守宅"),
    ("灶君像", "神像供奉", "灶君守厨房"),
    ("灶神贴", "神像供奉", "灶神年画贴"),
    ("天官赐福牌", "神像供奉", "天官赐福挂牌"),
    ("本命佛吊坠", "神像供奉", "生肖本命佛随身"),
    ("生肖守护神", "神像供奉", "生肖守护随身"),
    ("唐卡", "神像供奉", "藏传唐卡供奉"),
    ("坛城", "神像供奉", "坛城曼陀罗"),
    ("佛珠", "佛珠手串", "念佛计数随身"),
    ("念珠", "佛珠手串", "念诵计数"),
    ("108佛珠", "佛珠手串", "一百零八颗念珠"),
    ("菩提手串", "佛珠手串", "菩提子手串"),
    ("星月菩提", "佛珠手串", "星月菩提手串"),
    ("金刚菩提", "佛珠手串", "金刚菩提手串"),
    ("凤眼菩提", "佛珠手串", "凤眼菩提手串"),
    ("黑曜石手串", "佛珠手串", "辟邪手串"),
    ("朱砂手串", "佛珠手串", "朱砂辟邪手串"),
    ("朱砂吊坠", "佛珠手串", "朱砂辟邪吊坠"),
    ("桃木手串", "佛珠手串", "桃木辟邪手串"),
    ("沉香手串", "佛珠手串", "沉香安神手串"),
    ("檀香手串", "佛珠手串", "檀香手串"),
    ("蜜蜡手串", "佛珠手串", "蜜蜡手串"),
    ("虎眼石手串", "佛珠手串", "虎眼石勇气"),
    ("石榴石手串", "佛珠手串", "石榴石气血"),
    ("碧玺手串", "佛珠手串", "碧玺彩色手串"),
    ("绿幽灵", "佛珠手串", "绿幽灵事业财"),
    ("发晶", "佛珠手串", "发晶招财"),
    ("水晶球", "水晶玉石", "聚气纳福水晶球"),
    ("黄水晶", "水晶玉石", "招财黄水晶"),
    ("黄水晶球", "水晶玉石", "偏财黄水晶球"),
    ("紫水晶", "水晶玉石", "智慧贵人紫水晶"),
    ("紫晶洞", "水晶玉石", "聚财紫晶洞"),
    ("水晶洞", "水晶玉石", "聚气水晶洞"),
    ("白水晶柱", "水晶玉石", "净化白水晶"),
    ("灵璧石", "水晶玉石", "赏石镇宅"),
    ("太湖石", "水晶玉石", "赏石靠山"),
    ("铜铃", "法器法物", "摇铃辟邪招神"),
    ("三清铃", "法器法物", "道教法铃"),
    ("铜铃铛", "法器法物", "铃铛辟邪"),
    ("法印", "法器法物", "道教法印盖符"),
    ("天师印", "法器法物", "天师法印"),
    ("令牌", "法器法物", "道教令牌"),
    ("五雷号令牌", "法器法物", "五雷号令法牌"),
    ("法剑", "法器法物", "道教法剑"),
    ("拂尘", "法器法物", "拂尘除秽"),
    ("如意", "法器法物", "吉祥如意"),
    ("玉如意", "法器法物", "玉如意吉祥"),
    ("铜如意", "法器法物", "铜如意"),
    ("桃木如意", "法器法物", "桃木如意辟邪"),
    ("罗盘", "法器法物", "风水罗盘定方位"),
    ("二十四山罗盘", "法器法物", "二十四山向罗盘"),
    ("鲁班尺", "法器法物", "鲁班尺量吉凶尺寸"),
    ("墨斗", "法器法物", "木匠墨斗镇宅"),
    ("朱砂", "法器法物", "朱砂画符辟邪"),
    ("寻龙尺", "法器法物", "寻龙尺探风水说法"),
    ("量天尺", "法器法物", "量天尺法器"),
    ("木鱼", "法器法物", "敲木鱼念诵"),
    ("铜钵", "法器法物", "铜钵音疗供奉"),
    ("磬", "法器法物", "击磬念诵"),
    ("香炉", "法器法物", "上香供奉香炉"),
    ("铜香炉", "法器法物", "铜制香炉"),
    ("陶瓷香炉", "法器法物", "陶瓷香炉"),
    ("倒流香炉", "法器法物", "倒流香观赏"),
    ("供灯", "法器法物", "供灯祈福"),
    ("长明灯", "法器法物", "长明灯祈福"),
    ("莲花灯", "法器法物", "莲花供灯"),
    ("酥油灯", "法器法物", "酥油供灯"),
    ("供水杯", "法器法物", "供水净水杯"),
    ("净水杯", "法器法物", "净水供奉"),
    ("法螺", "法器法物", "法螺吹奏"),
    ("海螺", "法器法物", "海螺纳福"),
    ("金刚杵", "法器法物", "金刚杵法器"),
    ("金刚铃", "法器法物", "金刚铃法器"),
    ("转经筒", "法器法物", "转经筒祈福"),
    ("嘛呢轮", "法器法物", "嘛呢经轮"),
    ("五色旗", "法器法物", "五色经幡祈福"),
    ("经幡", "法器法物", "经幡祈福"),
    ("心经挂画", "法器法物", "心经挂画"),
    ("般若心经牌", "法器法物", "心经牌随身"),
    ("风水轮", "法器法物", "流水生财风水轮"),
    ("鱼缸", "法器法物", "养鱼招财、水主财"),
    ("风铃", "家居挂件", "风铃化煞招财"),
    ("铜风铃", "家居挂件", "铜风铃"),
    ("六管风铃", "家居挂件", "六管风铃化五黄"),
    ("八管风铃", "家居挂件", "八管风铃"),
    ("水晶风铃", "家居挂件", "水晶风铃"),
    ("贝壳风铃", "家居挂件", "贝壳风铃"),
    ("竹风铃", "家居挂件", "竹风铃"),
    ("门铃", "家居挂件", "铜门铃"),
    ("铜门环", "家居挂件", "铜门环镇宅"),
    ("狮头门环", "家居挂件", "狮头门环辟邪"),
    ("桃木挂件", "家居挂件", "桃木挂件辟邪"),
    ("红布袋", "家居挂件", "红布装符"),
    ("猛虎下山画", "家居挂件", "虎画镇宅、忌对门"),
    ("孔明灯", "家居挂件", "放灯祈福、注意防火"),
    ("车载平安扣", "车载随身", "车内平安挂件"),
    ("车载葫芦", "车载随身", "车内葫芦平安"),
    ("车载观音", "车载随身", "车内观音平安"),
    ("车载貔貅", "车载随身", "车内貔貅招财"),
    ("随身桃木剑", "车载随身", "小桃木剑随身"),
    ("随身五帝钱", "车载随身", "五帝钱随身"),
    ("钥匙扣铜钱", "车载随身", "铜钱钥匙扣"),
    ("手机平安挂件", "车载随身", "手机平安挂饰")
]

let faQiItems: [FaQiItem] = faQiRaw.map { FaQiItem(name: $0.0, category: $0.1, use: $0.2) }
let faQiCategories: [String] = ["镇宅辟邪", "招财纳福", "文昌学业", "姻缘桃花", "健康平安",
                                "神像供奉", "佛珠手串", "水晶玉石", "法器法物", "家居挂件", "车载随身"]

func faQiPlace(_ item: FaQiItem) -> String {
    switch item.category {
    case "镇宅辟邪": return "摆哪里：大门内侧、玄关或煞气来源对面（路冲、尖角、天斩煞方向）；镜子类镜面朝外对煞气，别照自己人。朝向：剑尖镜面朝外、朝煞气，不朝卧室床头。"
    case "招财纳福": return "摆哪里：进门斜对角财位（进门最里面对角）、收银台、办公桌左前方；财位干净明亮不堆杂物。朝向：貔貅金蟾头朝门外或窗外吸财，尾不对镜子不对厕所。"
    case "文昌学业": return "摆哪里：书桌左前方、书房文昌位或床头；学生放书桌、考生放卧室。朝向：塔尖向上，文昌笔笔尖朝上或朝自己。"
    case "姻缘桃花": return "摆哪里：卧室桃花位、床头柜；粉水晶放卧室西南或床头。朝向：鸳鸯成对摆不分开，月老像朝屋内。"
    case "健康平安": return "摆哪里：卧室床头、病人房间或随身带；葫芦挂床头化病气。朝向：葫芦口朝上，龙龟头朝门外化煞。"
    case "神像供奉": return "摆哪里：干净高处、神龛或柜子顶层，背后靠墙；不对厕所不对厨房灶台。朝向：神像朝屋内或朝大门，关公财神朝门外招财镇宅，观音弥勒朝屋内。"
    case "佛珠手串": return "摆哪里：随身戴左手或放干净盒里、枕边。朝向：戴左手说法居多，不戴时放高处不放裤兜鞋边。"
    case "水晶玉石": return "摆哪里：财位、书桌、玄关或随身；水晶洞洞口朝屋内聚气。朝向：球体无朝向，洞口朝人活动方向。"
    case "法器法物": return "摆哪里：神龛、书房、干净柜格；罗盘鲁班尺放工具处。朝向：法剑剑尖朝外或朝上，令牌法印字面朝外。"
    case "家居挂件": return "摆哪里：大门、窗边、玄关或煞气方位；风铃挂窗边或五黄二黑方位化煞。朝向：挂件字面朝外，风铃不挂卧室床头正上方。"
    default: return "摆哪里：车内后视镜旁、钥匙串或随身包里；车载挂件别挡视线别太长。朝向：字面朝前，平安扣圆面朝外。"
    }
}

func faQiTaboo(_ item: FaQiItem) -> String {
    var base = "禁忌：别对厕所、别放地上踩踏、别与秽物同放、破损开裂就妥善收起换新；家里人多嘴杂别乱摸乱动。"
    switch item.category {
    case "镇宅辟邪": base += "镜子剑尖不照自己人、不照床头；八卦镜别正对邻居大门惹纠纷；桃木剑别指人玩耍。"
    case "招财纳福": base += "貔貅金蟾别对镜子、别对厕所、别摸眼睛嘴巴说法；财位别放假花假水、别堆垃圾。"
    case "神像供奉": base += "神像别放卧室对床（观音弥勒可放卧室高处）、别放电视机顶震动处、供奉了就别三天打鱼两天晒网，撤供要妥善请走别乱丢。"
    case "佛珠手串": base += "佛珠别沾油污别戴着洗澡睡觉说法、别借人乱戴、断线珠子收好别乱丢。"
    case "水晶玉石": base += "水晶别暴晒褪色、别与硬物磕碰；玉器别摔别沾化学洗剂。"
    case "健康平安": base += "葫芦别装水别塞秽物；葫芦挂床头，口朝上。"
    case "法器法物": base += "法印令牌别乱盖乱玩、朱砂别入口别让孩子摸；香炉供灯注意防火，人走火灭。"
    case "家居挂件": base += "风铃别挂床头正上方吵人、猛虎画别正对大门说法；孔明灯注意防火禁放区别放。"
    default: base += "车载挂件别挡视线、别太重砸玻璃；随身件别放裤后兜坐压。"
    }
    return base
}

func faQiKaiguang(_ item: FaQiItem) -> String {
    "开光说法：传统说法是请师傅开光或自己净手净心、选吉日、用清水或朱砂点眼、心中默念所求后摆正；不讲究的擦净摆好讨个心安也可以。开光按净手净心、吉日点眼、默念所求分步完成。"
}

func faQiBaoyang(_ item: FaQiItem) -> String {
    switch item.category {
    case "佛珠手串", "水晶玉石": return "保养：定期软布擦拭，水晶月光下或清水冲洗说法消磁；木质珠子怕水怕汗，戴后擦干放盒里；玉器常戴常润，别沾洗洁精。"
    case "神像供奉": return "保养：定期干净软布擦灰，上香供水保持干净；金身掉漆别乱补，破损妥善处理。"
    case "法器法物": return "保养：铜器氧化用软布擦，别用钢丝球；香炉清灰，法印令牌放干燥处防潮防蛀。"
    default: return "保养：定期擦灰保持干净明亮，铜器氧化软布轻擦，木器防潮防晒防蛀，破损褪色就换新，旧的红布包好妥善处理别乱丢。"
    }
}

func faQiExplain(_ item: FaQiItem) -> String {
    "解析白话：\(item.name)是\(item.category)类法器，传统说法\(item.use)。白话说就是老辈人摆它讨个心安、图个好兆头，摆对位置看着顺心，家里收拾干净明亮本身就舒服。器形、材质、纹样、摆放朝向按法器规矩排布。"
}

// 法器照真样子画：器形、材质、纹样每种不同，一眼认出。
// 基础二百四十九种，材质尺寸纹样工艺配色底座吊坠组合无限种，自动起名。

let faQiMaterials = ["雷击桃木", "老桃木", "枣木", "紫檀", "黄杨木", "崖柏", "沉香木", "黄铜", "紫铜", "青铜", "纯银", "鎏金铜", "和田玉", "翡翠", "黑曜石", "朱砂", "黄水晶", "紫水晶", "粉水晶", "白水晶", "陶瓷", "琉璃", "蜜蜡", "菩提"]
let faQiSizes = ["迷你", "小号", "中号", "大号", "特大", "桌面", "落地", "随身", "车载", "门挂", "壁挂", "供奉"]
let faQiPatterns = ["云纹", "雷纹", "八卦纹", "太极纹", "莲花纹", "龙纹", "凤纹", "祥云纹", "回纹", "水波纹", "铜钱纹", "如意纹", "寿字纹", "福字纹", "星宿纹", "山水纹", "花鸟纹", "麒麟纹", "貔貅纹", "素面"]
let faQiCrafts = ["手工雕刻", "浮雕", "镂空雕", "描金", "嵌银丝", "烧蓝", "做旧", "抛光", "磨砂", "开片", "包浆", "彩绘", "贴金", "錾刻", "编织", "镶嵌"]
let faQiColors = ["原木色", "朱砂红", "鎏金色", "古铜色", "墨黑色", "玉白色", "翠绿色", "紫檀色", "蜜蜡黄", "藏蓝色", "绛红色", "月白色"]
let faQiBases = ["木座", "铜座", "石座", "莲花座", "八卦座", "云纹座", "无座", "挂绳"]
let faQiPendants = ["红绳穗", "铜钱坠", "玉坠", "朱砂坠", "五色线", "流苏", "平安扣坠", "无吊坠"]

struct FaQiVariant {
    var seed: Int
    var material: String
    var sizeName: String
    var pattern: String
    var craft: String
    var colorName: String
    var base: String
    var pendant: String
    var comboName: String
}

func faQiVariant(_ item: FaQiItem, seed: Int) -> FaQiVariant {
    func pick(_ arr: [String], _ salt: Int) -> String {
        arr[Int(seedHash("法器组合|\(item.name)|\(seed)|\(salt)") % UInt64(arr.count))]
    }
    let material = pick(faQiMaterials, 1)
    let sizeName = pick(faQiSizes, 2)
    let pattern = pick(faQiPatterns, 3)
    let craft = pick(faQiCrafts, 4)
    let colorName = pick(faQiColors, 5)
    let base = pick(faQiBases, 6)
    let pendant = pick(faQiPendants, 7)
    let namePart = item.name.contains(material) ? item.name : material + item.name
    let combo = "\(sizeName)\(pattern)\(craft)\(namePart)"
    return FaQiVariant(seed: seed, material: material, sizeName: sizeName, pattern: pattern,
                       craft: craft, colorName: colorName, base: base, pendant: pendant,
                       comboName: combo)
}

func faQiMaterialColor(_ material: String, _ colorName: String) -> (Color, Color) {
    if material.contains("桃木") || material.contains("枣木") { return (Color(red: 0.62, green: 0.34, blue: 0.16), Color(red: 0.38, green: 0.18, blue: 0.07)) }
    if material.contains("紫檀") || material.contains("沉香") { return (Color(red: 0.34, green: 0.16, blue: 0.10), Color(red: 0.18, green: 0.08, blue: 0.05)) }
    if material.contains("黄杨") || material.contains("崖柏") { return (Color(red: 0.82, green: 0.58, blue: 0.30), Color(red: 0.55, green: 0.34, blue: 0.15)) }
    if material.contains("铜") { return (Color(red: 0.88, green: 0.62, blue: 0.24), Color(red: 0.52, green: 0.32, blue: 0.10)) }
    if material.contains("银") { return (Color(red: 0.88, green: 0.90, blue: 0.94), Color(red: 0.55, green: 0.58, blue: 0.64)) }
    if material.contains("玉") { return (Color(red: 0.78, green: 0.90, blue: 0.78), Color(red: 0.42, green: 0.66, blue: 0.48)) }
    if material.contains("翡翠") { return (Color(red: 0.20, green: 0.72, blue: 0.42), Color(red: 0.06, green: 0.42, blue: 0.24)) }
    if material.contains("黑曜") { return (Color(red: 0.22, green: 0.20, blue: 0.26), Color(red: 0.05, green: 0.05, blue: 0.08)) }
    if material.contains("朱砂") { return (Color(red: 0.88, green: 0.20, blue: 0.10), Color(red: 0.55, green: 0.08, blue: 0.05)) }
    if material.contains("黄水晶") { return (Color(red: 0.98, green: 0.80, blue: 0.30), Color(red: 0.78, green: 0.52, blue: 0.10)) }
    if material.contains("紫水晶") { return (Color(red: 0.66, green: 0.46, blue: 0.92), Color(red: 0.38, green: 0.22, blue: 0.66)) }
    if material.contains("粉水晶") { return (Color(red: 0.98, green: 0.72, blue: 0.80), Color(red: 0.82, green: 0.44, blue: 0.56)) }
    if material.contains("白水晶") { return (Color(red: 0.94, green: 0.96, blue: 0.98), Color(red: 0.66, green: 0.74, blue: 0.84)) }
    if material.contains("陶瓷") { return (Color(red: 0.30, green: 0.48, blue: 0.78), Color(red: 0.14, green: 0.28, blue: 0.58)) }
    if material.contains("琉璃") { return (Color(red: 0.36, green: 0.76, blue: 0.84), Color(red: 0.12, green: 0.46, blue: 0.62)) }
    if material.contains("蜜蜡") { return (Color(red: 0.96, green: 0.68, blue: 0.22), Color(red: 0.74, green: 0.42, blue: 0.08)) }
    if material.contains("菩提") { return (Color(red: 0.72, green: 0.50, blue: 0.28), Color(red: 0.44, green: 0.28, blue: 0.13)) }
    return (Color(red: 0.85, green: 0.60, blue: 0.20), Color(red: 0.50, green: 0.32, blue: 0.10))
}

func faQiShape(_ name: String) -> Int {
    if name.contains("剑") || name.contains("斧") { return 0 }
    if name.contains("镜") || name.contains("山海镇") || name.contains("石敢当") || name.contains("泰山石") || name.contains("虎头牌") || name.contains("狮咬") { return 1 }
    if name.contains("葫芦") { return 2 }
    if name.contains("钱") || name.contains("铜钱") { return 3 }
    if name.contains("塔") { return 4 }
    if name.contains("像") || name.contains("门神") || name.contains("钟馗") || name.contains("关公") || name.contains("财神") || name.contains("观音") || name.contains("弥勒") || name.contains("月老") || name.contains("寿星") || name.contains("妈祖") || name.contains("土地公") || name.contains("灶君") || name.contains("福禄寿") || name.contains("八仙") || name.contains("和合") || name.contains("魁星") || name.contains("唐卡") || name.contains("坛城") { return 5 }
    if name.contains("手串") || name.contains("佛珠") || name.contains("念珠") || name.contains("菩提") || name.contains("手环") { return 6 }
    if name.contains("水晶") || name.contains("晶") || name.contains("玉") || name.contains("石") || name.contains("平安扣") || name.contains("转运珠") || name.contains("吊坠") || name.contains("黑曜") { return 7 }
    if name.contains("铃") || name.contains("磬") || name.contains("钵") || name.contains("木鱼") || name.contains("法螺") || name.contains("海螺") || name.contains("金刚") || name.contains("转经") || name.contains("嘛呢") { return 8 }
    if name.contains("印") || name.contains("牌") || name.contains("令") || name.contains("八卦牌") || name.contains("太极") || name.contains("河图") || name.contains("九宫") { return 9 }
    if name.contains("树") || name.contains("花") || name.contains("竹") || name.contains("梅") || name.contains("荷") || name.contains("牡丹") || name.contains("白菜") || name.contains("寿桃") || name.contains("盆") || name.contains("元宝") { return 10 }
    if name.contains("鱼") || name.contains("龙") || name.contains("龟") || name.contains("麒麟") || name.contains("貔貅") || name.contains("蟾") || name.contains("象") || name.contains("马") || name.contains("鸡") || name.contains("鹿") || name.contains("蝠") || name.contains("鹤") || name.contains("鸳鸯") || name.contains("虎") || name.contains("狮") || name.contains("鹰") || name.contains("孔雀") || name.contains("喜鹊") || name.contains("鳌") { return 11 }
    if name.contains("画") || name.contains("图") || name.contains("贴") || name.contains("联") || name.contains("年画") || name.contains("窗花") || name.contains("剪纸") || name.contains("对联") || name.contains("春联") || name.contains("中堂") { return 12 }
    if name.contains("炉") || name.contains("灯") || name.contains("杯") || name.contains("香") { return 13 }
    if name.contains("罗盘") || name.contains("尺") || name.contains("墨斗") || name.contains("寻龙") { return 14 }
    if name.contains("结") || name.contains("绳") || name.contains("线") || name.contains("带") || name.contains("挂件") || name.contains("风铃") || name.contains("门环") || name.contains("钥匙") || name.contains("手机") || name.contains("红线") || name.contains("旗") || name.contains("幡") || name.contains("袋") || name.contains("布袋") { return 15 }
    if name.contains("拂尘") || name.contains("如意") || name.contains("笔") { return 16 }
    if name.contains("风水轮") || name.contains("鱼缸") { return 17 }
    return 16
}

struct FaQiArt: View {
    var item: FaQiItem
    var size: CGFloat = 72
    var variantSeed: Int = 0
    var body: some View {
        let variant = faQiVariant(item, seed: variantSeed)
        let (main, dark) = faQiMaterialColor(variant.material, variant.colorName)
        Canvas { ctx, canvasSize in
            let w = canvasSize.width, h = canvasSize.height
            let c = CGPoint(x: w / 2, y: h / 2)
            let r = min(w, h) / 2 - 2
            var rng = FuluRNG(state: seedHash("法器图|\(item.name)|\(variantSeed)"))
            let ink = Color(red: 0.14, green: 0.08, blue: 0.03)
            let red = Color(red: 0.80, green: 0.12, blue: 0.06)
            let gold = Color(red: 0.92, green: 0.68, blue: 0.20)
            let cream = Color(red: 0.99, green: 0.93, blue: 0.76)
            func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ lw: CGFloat) {
                var p = Path(); p.move(to: a); p.addLine(to: b)
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            }
            func curve(_ pts: [CGPoint], _ color: Color, _ lw: CGFloat) {
                var p = Path()
                for (i, pt) in pts.enumerated() { if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round))
            }
            func fillPath(_ pts: [CGPoint], _ color: Color) {
                var p = Path()
                for (i, pt) in pts.enumerated() { if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
                p.closeSubpath(); ctx.fill(p, with: .color(color))
            }
            func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color) {
                ctx.fill(Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)), with: .color(color))
            }
            func ring(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: Color, _ lw: CGFloat) {
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)), with: .color(color), lineWidth: lw)
            }
            func text(_ s: String, _ cx: CGFloat, _ cy: CGFloat, _ fs: CGFloat, _ color: Color) {
                ctx.draw(Text(s).font(.system(size: fs, weight: .bold)).foregroundColor(color), at: CGPoint(x: cx, y: cy))
            }
            func grain(_ rect: CGRect, _ color: Color, _ n: Int) {
                for _ in 0..<n {
                    let yy = rect.minY + rect.height * CGFloat(rng.double(0.05, 0.95))
                    var pts: [CGPoint] = []
                    for k in 0...6 {
                        pts.append(CGPoint(x: rect.minX + rect.width * CGFloat(k) / 6,
                                           y: yy + sin(Double(k) * 1.3 + rng.double(0, 3)) * rect.height * 0.02))
                    }
                    curve(pts, color.opacity(0.35), max(0.7, r * 0.018))
                }
            }
            func coin(_ cx: CGFloat, _ cy: CGFloat, _ cr: CGFloat) {
                ellipse(cx, cy, cr, cr, gold)
                ring(cx, cy, cr, cr, dark, max(1, cr * 0.12))
                ring(cx, cy, cr * 0.78, cr * 0.78, dark.opacity(0.7), max(0.8, cr * 0.07))
                ctx.fill(Path(CGRect(x: cx - cr * 0.26, y: cy - cr * 0.26, width: cr * 0.52, height: cr * 0.52)), with: .color(Color(red: 0.16, green: 0.10, blue: 0.04)))
                text("通", cx, cy - cr * 0.52, cr * 0.42, dark)
                text("宝", cx, cy + cr * 0.52, cr * 0.42, dark)
            }
            func trigram(_ cx: CGFloat, _ cy: CGFloat, _ s: CGFloat, _ bits: Int, _ color: Color) {
                for row in 0..<3 {
                    let yy = cy + CGFloat(row - 1) * s * 0.42
                    if (bits >> row) & 1 == 1 {
                        line(CGPoint(x: cx - s, y: yy), CGPoint(x: cx + s, y: yy), color, max(1.2, s * 0.22))
                    } else {
                        line(CGPoint(x: cx - s, y: yy), CGPoint(x: cx - s * 0.22, y: yy), color, max(1.2, s * 0.22))
                        line(CGPoint(x: cx + s * 0.22, y: yy), CGPoint(x: cx + s, y: yy), color, max(1.2, s * 0.22))
                    }
                }
            }
            func taiji(_ cx: CGFloat, _ cy: CGFloat, _ tr: CGFloat) {
                ellipse(cx, cy, tr, tr, cream)
                var half = Path()
                half.addArc(center: CGPoint(x: cx, y: cy), radius: tr, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                half.closeSubpath(); ctx.fill(half, with: .color(ink))
                ellipse(cx, cy - tr / 2, tr / 2, tr / 2, ink)
                ellipse(cx, cy + tr / 2, tr / 2, tr / 2, cream)
                ellipse(cx, cy - tr / 2, tr * 0.14, tr * 0.14, cream)
                ellipse(cx, cy + tr / 2, tr * 0.14, tr * 0.14, ink)
                ring(cx, cy, tr, tr, ink, max(1, tr * 0.06))
            }
            // 深木底盘加铜边金光，不再是金圆糊弄
            ctx.fill(Path(roundedRect: CGRect(x: 1, y: 1, width: w - 2, height: h - 2), cornerRadius: r * 0.28),
                     with: .linearGradient(Gradient(colors: [Color(red: 0.30, green: 0.18, blue: 0.08), Color(red: 0.13, green: 0.07, blue: 0.03)]),
                                           startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            grain(CGRect(x: w * 0.06, y: h * 0.06, width: w * 0.88, height: h * 0.88), gold, 7)
            ctx.stroke(Path(roundedRect: CGRect(x: 2, y: 2, width: w - 4, height: h - 4), cornerRadius: r * 0.28),
                       with: .color(gold.opacity(0.85)), lineWidth: max(1.2, r * 0.035))
            // 底座
            if variant.base != "无座" && variant.base != "挂绳" {
                fillPath([CGPoint(x: c.x - r * 0.62, y: c.y + r * 0.86), CGPoint(x: c.x + r * 0.62, y: c.y + r * 0.86),
                          CGPoint(x: c.x + r * 0.48, y: c.y + r * 0.70), CGPoint(x: c.x - r * 0.48, y: c.y + r * 0.70)], dark)
                line(CGPoint(x: c.x - r * 0.62, y: c.y + r * 0.86), CGPoint(x: c.x + r * 0.62, y: c.y + r * 0.86), gold, max(1, r * 0.03))
            }
            let name = item.name
            switch faQiShape(name) {
            case 0: // 剑斧：木纹剑身、剑格、剑柄、红穗；铜钱剑串铜钱
                if name.contains("铜钱") || name.contains("金钱") {
                    for k in 0..<6 {
                        let yy = c.y - r * 0.72 + CGFloat(k) * r * 0.24
                        coin(c.x + (k % 2 == 0 ? -r * 0.10 : r * 0.10), yy, r * 0.20)
                    }
                    line(CGPoint(x: c.x - r * 0.46, y: c.y + r * 0.62), CGPoint(x: c.x + r * 0.46, y: c.y + r * 0.62), red, r * 0.09)
                    line(CGPoint(x: c.x, y: c.y + r * 0.62), CGPoint(x: c.x, y: c.y + r * 0.84), dark, r * 0.10)
                } else if name.contains("斧") {
                    fillPath([CGPoint(x: c.x - r * 0.08, y: c.y - r * 0.72), CGPoint(x: c.x + r * 0.58, y: c.y - r * 0.50),
                              CGPoint(x: c.x + r * 0.52, y: c.y + r * 0.02), CGPoint(x: c.x - r * 0.08, y: c.y - r * 0.10)], main)
                    grain(CGRect(x: c.x, y: c.y - r * 0.62, width: r * 0.45, height: r * 0.55), dark, 4)
                    line(CGPoint(x: c.x - r * 0.10, y: c.y - r * 0.80), CGPoint(x: c.x - r * 0.10, y: c.y + r * 0.82), dark, r * 0.13)
                    text("镇", c.x + r * 0.24, c.y - r * 0.30, r * 0.34, red)
                } else {
                    fillPath([CGPoint(x: c.x, y: c.y - r * 0.88), CGPoint(x: c.x + r * 0.16, y: c.y - r * 0.55),
                              CGPoint(x: c.x + r * 0.11, y: c.y + r * 0.42), CGPoint(x: c.x - r * 0.11, y: c.y + r * 0.42),
                              CGPoint(x: c.x - r * 0.16, y: c.y - r * 0.55)], main)
                    line(CGPoint(x: c.x, y: c.y - r * 0.82), CGPoint(x: c.x, y: c.y + r * 0.40), dark.opacity(0.75), max(1, r * 0.035))
                    grain(CGRect(x: c.x - r * 0.10, y: c.y - r * 0.62, width: r * 0.20, height: r * 0.95), dark, 6)
                    text(name.contains("雷") ? "雷" : "镇", c.x, c.y - r * 0.18, r * 0.30, red)
                    fillPath([CGPoint(x: c.x - r * 0.46, y: c.y + r * 0.44), CGPoint(x: c.x + r * 0.46, y: c.y + r * 0.44),
                              CGPoint(x: c.x + r * 0.36, y: c.y + r * 0.56), CGPoint(x: c.x - r * 0.36, y: c.y + r * 0.56)], gold)
                    line(CGPoint(x: c.x, y: c.y + r * 0.56), CGPoint(x: c.x, y: c.y + r * 0.80), dark, r * 0.14)
                    ellipse(c.x, c.y + r * 0.84, r * 0.11, r * 0.11, red)
                    curve([CGPoint(x: c.x + r * 0.08, y: c.y + r * 0.84), CGPoint(x: c.x + r * 0.30, y: c.y + r * 0.70), CGPoint(x: c.x + r * 0.34, y: c.y + r * 0.92)], red, r * 0.045)
                }
            case 1: // 镜：八卦爻线加镜面高光；石敢当石碑
                if name.contains("石") || name.contains("山海") {
                    fillPath([CGPoint(x: c.x - r * 0.52, y: c.y + r * 0.78), CGPoint(x: c.x - r * 0.44, y: c.y - r * 0.55),
                              CGPoint(x: c.x, y: c.y - r * 0.82), CGPoint(x: c.x + r * 0.44, y: c.y - r * 0.55),
                              CGPoint(x: c.x + r * 0.52, y: c.y + r * 0.78)], Color(red: 0.58, green: 0.56, blue: 0.52))
                    grain(CGRect(x: c.x - r * 0.42, y: c.y - r * 0.55, width: r * 0.84, height: r * 1.2), ink, 8)
                    text("泰山", c.x, c.y - r * 0.34, r * 0.30, red)
                    text("石敢当", c.x, c.y + r * 0.10, r * 0.34, ink)
                    if name.contains("山海") { text("山海镇", c.x, c.y + r * 0.48, r * 0.28, red) }
                } else {
                    ellipse(c.x, c.y, r * 0.78, r * 0.78, main)
                    ring(c.x, c.y, r * 0.78, r * 0.78, dark, r * 0.06)
                    ellipse(c.x, c.y, r * 0.52, r * 0.52, Color(red: 0.82, green: 0.90, blue: 0.94))
                    ring(c.x, c.y, r * 0.52, r * 0.52, gold, r * 0.04)
                    curve([CGPoint(x: c.x - r * 0.34, y: c.y + r * 0.30), CGPoint(x: c.x - r * 0.08, y: c.y - r * 0.10), CGPoint(x: c.x + r * 0.30, y: c.y - r * 0.36)], Color.white.opacity(0.85), r * 0.09)
                    if name.contains("八卦") || name.contains("山海") {
                        for k in 0..<8 {
                            let a = Double(k) * Double.pi / 4 - Double.pi / 2
                            trigram(c.x + cos(a) * r * 0.65, c.y + sin(a) * r * 0.65, r * 0.10, k, ink)
                        }
                        taiji(c.x, c.y, r * 0.20)
                    } else if name.contains("凸") {
                        ellipse(c.x - r * 0.14, c.y - r * 0.16, r * 0.20, r * 0.13, Color.white.opacity(0.8))
                    } else if name.contains("凹") {
                        ring(c.x, c.y, r * 0.34, r * 0.34, dark.opacity(0.55), r * 0.05)
                        ellipse(c.x, c.y, r * 0.13, r * 0.13, dark.opacity(0.45))
                    }
                    if name.contains("虎") { text("虎", c.x, c.y + r * 0.68, r * 0.30, red) }
                    if name.contains("狮") { text("狮", c.x, c.y + r * 0.68, r * 0.30, red) }
                }
            case 2: // 葫芦：上下肚、腰绳、塞子、纹字
                ellipse(c.x, c.y - r * 0.42, r * 0.34, r * 0.38, main)
                ellipse(c.x, c.y + r * 0.28, r * 0.54, r * 0.58, main)
                ring(c.x, c.y - r * 0.42, r * 0.34, r * 0.38, dark, r * 0.04)
                ring(c.x, c.y + r * 0.28, r * 0.54, r * 0.58, dark, r * 0.04)
                ellipse(c.x - r * 0.18, c.y + r * 0.05, r * 0.14, r * 0.26, Color.white.opacity(0.35))
                line(CGPoint(x: c.x - r * 0.30, y: c.y - r * 0.08), CGPoint(x: c.x + r * 0.30, y: c.y - r * 0.08), red, r * 0.09)
                fillPath([CGPoint(x: c.x - r * 0.10, y: c.y - r * 0.96), CGPoint(x: c.x + r * 0.10, y: c.y - r * 0.96),
                          CGPoint(x: c.x + r * 0.07, y: c.y - r * 0.78), CGPoint(x: c.x - r * 0.07, y: c.y - r * 0.78)], dark)
                text("福", c.x, c.y + r * 0.30, r * 0.42, red)
                curve([CGPoint(x: c.x + r * 0.10, y: c.y - r * 0.90), CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.72), CGPoint(x: c.x + r * 0.40, y: c.y - r * 0.38)], red, r * 0.04)
            case 3: // 五帝钱串
                line(CGPoint(x: c.x, y: c.y - r * 0.92), CGPoint(x: c.x, y: c.y + r * 0.78), red, r * 0.05)
                let labels = ["顺治", "康熙", "雍正", "乾隆", "嘉庆", "道光"]
                let n = name.contains("六帝") ? 6 : (name.contains("五帝") ? 5 : 4)
                for k in 0..<n {
                    let yy = c.y - r * 0.62 + CGFloat(k) * r * (1.24 / CGFloat(max(1, n - 1)))
                    coin(c.x, yy, r * 0.27)
                    text(labels[k], c.x + r * 0.48, yy, r * 0.20, gold)
                }
                curve([CGPoint(x: c.x, y: c.y + r * 0.78), CGPoint(x: c.x - r * 0.22, y: c.y + r * 0.96)], red, r * 0.05)
                curve([CGPoint(x: c.x, y: c.y + r * 0.78), CGPoint(x: c.x + r * 0.22, y: c.y + r * 0.96)], red, r * 0.05)
            case 4: // 文昌塔层塔飞檐
                let layers = name.contains("九层") ? 7 : (name.contains("七层") ? 6 : 5)
                line(CGPoint(x: c.x, y: c.y - r * 0.96), CGPoint(x: c.x, y: c.y - r * 0.78), gold, r * 0.05)
                ellipse(c.x, c.y - r * 0.98, r * 0.08, r * 0.08, red)
                for k in 0..<layers {
                    let t = CGFloat(k) / CGFloat(max(1, layers - 1))
                    let half = r * (0.24 + t * 0.42)
                    let yy = c.y - r * 0.72 + CGFloat(k) * r * (1.38 / CGFloat(layers))
                    fillPath([CGPoint(x: c.x - half - r * 0.12, y: yy), CGPoint(x: c.x + half + r * 0.12, y: yy),
                              CGPoint(x: c.x + half * 0.78, y: yy - r * 0.13), CGPoint(x: c.x - half * 0.78, y: yy - r * 0.13)], dark)
                    fillPath([CGPoint(x: c.x - half * 0.72, y: yy), CGPoint(x: c.x + half * 0.72, y: yy),
                              CGPoint(x: c.x + half * 0.72, y: yy + r * 0.17), CGPoint(x: c.x - half * 0.72, y: yy + r * 0.17)], main)
                    fillPath([CGPoint(x: c.x - r * 0.09, y: yy + r * 0.03), CGPoint(x: c.x + r * 0.09, y: yy + r * 0.03),
                              CGPoint(x: c.x + r * 0.09, y: yy + r * 0.15), CGPoint(x: c.x - r * 0.09, y: yy + r * 0.15)], ink)
                    ellipse(c.x - half - r * 0.12, yy + r * 0.04, r * 0.035, r * 0.035, gold)
                    ellipse(c.x + half + r * 0.12, yy + r * 0.04, r * 0.035, r * 0.035, gold)
                }
            case 5: // 神像：冠帽、脸、胡须、袍、持物、背光
                ring(c.x, c.y - r * 0.30, r * 0.52, r * 0.52, gold.opacity(0.75), r * 0.045)
                fillPath([CGPoint(x: c.x - r * 0.58, y: c.y + r * 0.82), CGPoint(x: c.x - r * 0.34, y: c.y - r * 0.22),
                          CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.22), CGPoint(x: c.x + r * 0.58, y: c.y + r * 0.82)], main)
                grain(CGRect(x: c.x - r * 0.42, y: c.y - r * 0.10, width: r * 0.84, height: r * 0.82), dark, 5)
                line(CGPoint(x: c.x - r * 0.20, y: c.y - r * 0.20), CGPoint(x: c.x, y: c.y + r * 0.22), gold, r * 0.05)
                line(CGPoint(x: c.x + r * 0.20, y: c.y - r * 0.20), CGPoint(x: c.x, y: c.y + r * 0.22), gold, r * 0.05)
                ellipse(c.x, c.y - r * 0.46, r * 0.27, r * 0.30, Color(red: 0.96, green: 0.78, blue: 0.60))
                ellipse(c.x - r * 0.10, c.y - r * 0.50, r * 0.035, r * 0.045, ink)
                ellipse(c.x + r * 0.10, c.y - r * 0.50, r * 0.035, r * 0.045, ink)
                curve([CGPoint(x: c.x - r * 0.10, y: c.y - r * 0.34), CGPoint(x: c.x, y: c.y - r * 0.30), CGPoint(x: c.x + r * 0.10, y: c.y - r * 0.34)], red, r * 0.035)
                if name.contains("钟馗") || name.contains("关公") || name.contains("财神") || name.contains("赵公明") || name.contains("土地") || name.contains("寿星") || name.contains("月老") {
                    fillPath([CGPoint(x: c.x - r * 0.20, y: c.y - r * 0.30), CGPoint(x: c.x + r * 0.20, y: c.y - r * 0.30),
                              CGPoint(x: c.x + r * 0.10, y: c.y + r * 0.28), CGPoint(x: c.x, y: c.y + r * 0.42),
                              CGPoint(x: c.x - r * 0.10, y: c.y + r * 0.28)], ink)
                }
                if name.contains("观音") {
                    ellipse(c.x, c.y - r * 0.78, r * 0.16, r * 0.14, ink)
                    fillPath([CGPoint(x: c.x - r * 0.34, y: c.y - r * 0.62), CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.62),
                              CGPoint(x: c.x + r * 0.26, y: c.y - r * 0.28), CGPoint(x: c.x - r * 0.26, y: c.y - r * 0.28)], cream.opacity(0.9))
                    ellipse(c.x + r * 0.34, c.y + r * 0.18, r * 0.10, r * 0.16, Color(red: 0.70, green: 0.86, blue: 0.78))
                } else if name.contains("弥勒") {
                    ellipse(c.x - r * 0.30, c.y - r * 0.44, r * 0.09, r * 0.20, Color(red: 0.96, green: 0.78, blue: 0.60))
                    ellipse(c.x + r * 0.30, c.y - r * 0.44, r * 0.09, r * 0.20, Color(red: 0.96, green: 0.78, blue: 0.60))
                    ellipse(c.x, c.y + r * 0.38, r * 0.34, r * 0.34, Color(red: 0.96, green: 0.78, blue: 0.60))
                } else {
                    fillPath([CGPoint(x: c.x - r * 0.34, y: c.y - r * 0.70), CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.70),
                              CGPoint(x: c.x + r * 0.24, y: c.y - r * 0.92), CGPoint(x: c.x - r * 0.24, y: c.y - r * 0.92)], dark)
                    ellipse(c.x, c.y - r * 0.82, r * 0.09, r * 0.09, red)
                    line(CGPoint(x: c.x - r * 0.34, y: c.y - r * 0.70), CGPoint(x: c.x - r * 0.62, y: c.y - r * 0.58), gold, r * 0.05)
                    line(CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.70), CGPoint(x: c.x + r * 0.62, y: c.y - r * 0.58), gold, r * 0.05)
                }
                if name.contains("关公") { line(CGPoint(x: c.x + r * 0.48, y: c.y - r * 0.72), CGPoint(x: c.x + r * 0.48, y: c.y + r * 0.72), gold, r * 0.06) }
                if name.contains("财神") || name.contains("赵公明") { coin(c.x, c.y + r * 0.42, r * 0.22) }
                if name.contains("钟馗") { line(CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.30), CGPoint(x: c.x + r * 0.62, y: c.y + r * 0.55), ink, r * 0.07) }
                text(String(name.prefix(2)), c.x, c.y + r * 0.70, r * 0.24, cream)
            case 6: // 珠串：材质珠、纹路、佛头、流苏
                let beadN = name.contains("108") ? 24 : 16
                for k in 0..<beadN {
                    let a = Double(k) * Double.pi * 2 / Double(beadN) - Double.pi / 2
                    let px = c.x + cos(a) * r * 0.62, py = c.y + sin(a) * r * 0.62
                    ellipse(px, py, r * 0.13, r * 0.13, k % 5 == 0 ? red : main)
                    ring(px, py, r * 0.13, r * 0.13, dark.opacity(0.7), max(0.8, r * 0.02))
                    ellipse(px - r * 0.04, py - r * 0.04, r * 0.035, r * 0.035, Color.white.opacity(0.75))
                    if name.contains("星月") { ellipse(px + r * 0.03, py + r * 0.02, r * 0.025, r * 0.025, ink) }
                    if name.contains("凤眼") { curve([CGPoint(x: px - r * 0.06, y: py), CGPoint(x: px, y: py - r * 0.05), CGPoint(x: px + r * 0.06, y: py)], ink, max(0.8, r * 0.02)) }
                }
                ellipse(c.x, c.y + r * 0.76, r * 0.14, r * 0.14, gold)
                for dx in [-0.16, -0.08, 0.0, 0.08, 0.16] {
                    curve([CGPoint(x: c.x, y: c.y + r * 0.86), CGPoint(x: c.x + r * CGFloat(dx), y: c.y + r * 1.0)], red, r * 0.035)
                }
                text(String(name.prefix(2)), c.x, c.y, r * 0.30, gold)
            case 7: // 水晶玉石：切面、高光、洞簇、平安扣
                if name.contains("平安扣") {
                    ellipse(c.x, c.y, r * 0.62, r * 0.62, main)
                    ring(c.x, c.y, r * 0.62, r * 0.62, dark, r * 0.05)
                    ellipse(c.x, c.y, r * 0.24, r * 0.24, Color(red: 0.16, green: 0.10, blue: 0.04))
                    curve([CGPoint(x: c.x - r * 0.42, y: c.y + r * 0.34), CGPoint(x: c.x - r * 0.10, y: c.y - r * 0.18), CGPoint(x: c.x + r * 0.38, y: c.y - r * 0.42)], Color.white.opacity(0.65), r * 0.08)
                    line(CGPoint(x: c.x, y: c.y - r * 0.62), CGPoint(x: c.x, y: c.y - r * 0.92), red, r * 0.05)
                } else if name.contains("洞") {
                    fillPath([CGPoint(x: c.x - r * 0.62, y: c.y + r * 0.78), CGPoint(x: c.x - r * 0.52, y: c.y - r * 0.42),
                              CGPoint(x: c.x, y: c.y - r * 0.82), CGPoint(x: c.x + r * 0.52, y: c.y - r * 0.42),
                              CGPoint(x: c.x + r * 0.62, y: c.y + r * 0.78)], dark)
                    ellipse(c.x, c.y + r * 0.05, r * 0.38, r * 0.52, main)
                    for _ in 0..<26 {
                        let px = c.x + CGFloat(rng.double(-0.30, 0.30)) * r
                        let py = c.y + CGFloat(rng.double(-0.38, 0.48)) * r
                        fillPath([CGPoint(x: px, y: py - r * 0.09), CGPoint(x: px + r * 0.05, y: py + r * 0.06), CGPoint(x: px - r * 0.05, y: py + r * 0.06)], cream.opacity(0.9))
                    }
                } else if name.contains("球") {
                    ellipse(c.x, c.y, r * 0.66, r * 0.66, main)
                    ring(c.x, c.y, r * 0.66, r * 0.66, dark.opacity(0.6), r * 0.04)
                    ellipse(c.x - r * 0.22, c.y - r * 0.26, r * 0.20, r * 0.13, Color.white.opacity(0.75))
                    for _ in 0..<12 {
                        ellipse(c.x + CGFloat(rng.double(-0.48, 0.48)) * r, c.y + CGFloat(rng.double(-0.48, 0.48)) * r, r * 0.035, r * 0.035, cream.opacity(0.7))
                    }
                } else {
                    let spikes: [(CGFloat, CGFloat, CGFloat)] = [(-0.42, 0.55, 0.62), (-0.18, 0.30, 0.95), (0.08, 0.42, 0.78), (0.34, 0.60, 0.55)]
                    for sp in spikes {
                        fillPath([CGPoint(x: c.x + r * (sp.0 - 0.13), y: c.y + r * 0.78),
                                  CGPoint(x: c.x + r * sp.0, y: c.y - r * sp.2),
                                  CGPoint(x: c.x + r * (sp.0 + 0.13), y: c.y + r * 0.78)], main)
                        line(CGPoint(x: c.x + r * sp.0, y: c.y - r * sp.2), CGPoint(x: c.x + r * sp.0, y: c.y + r * 0.78), cream.opacity(0.8), max(1, r * 0.025))
                    }
                    fillPath([CGPoint(x: c.x - r * 0.62, y: c.y + r * 0.88), CGPoint(x: c.x + r * 0.62, y: c.y + r * 0.88),
                              CGPoint(x: c.x + r * 0.48, y: c.y + r * 0.68), CGPoint(x: c.x - r * 0.48, y: c.y + r * 0.68)], dark)
                }
            case 8: // 铃钵木鱼法螺转经筒
                if name.contains("木鱼") {
                    ellipse(c.x, c.y + r * 0.18, r * 0.66, r * 0.52, main)
                    grain(CGRect(x: c.x - r * 0.55, y: c.y - r * 0.20, width: r * 1.1, height: r * 0.75), dark, 5)
                    curve([CGPoint(x: c.x - r * 0.48, y: c.y + r * 0.10), CGPoint(x: c.x, y: c.y - r * 0.16), CGPoint(x: c.x + r * 0.48, y: c.y + r * 0.10)], ink, r * 0.06)
                    line(CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.72), CGPoint(x: c.x + r * 0.10, y: c.y - r * 0.18), dark, r * 0.07)
                    ellipse(c.x + r * 0.46, c.y - r * 0.76, r * 0.11, r * 0.11, red)
                } else if name.contains("转经") || name.contains("嘛呢") {
                    fillPath([CGPoint(x: c.x - r * 0.34, y: c.y - r * 0.62), CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.62),
                              CGPoint(x: c.x + r * 0.34, y: c.y + r * 0.48), CGPoint(x: c.x - r * 0.34, y: c.y + r * 0.48)], main)
                    for k in 0..<4 {
                        let yy = c.y - r * 0.40 + CGFloat(k) * r * 0.26
                        line(CGPoint(x: c.x - r * 0.34, y: yy), CGPoint(x: c.x + r * 0.34, y: yy), gold, r * 0.04)
                    }
                    text("唵嘛呢", c.x, c.y - r * 0.08, r * 0.26, cream)
                    line(CGPoint(x: c.x, y: c.y - r * 0.62), CGPoint(x: c.x, y: c.y - r * 0.88), gold, r * 0.06)
                    ellipse(c.x, c.y - r * 0.92, r * 0.09, r * 0.09, red)
                    line(CGPoint(x: c.x - r * 0.34, y: c.y + r * 0.48), CGPoint(x: c.x + r * 0.34, y: c.y + r * 0.48), dark, r * 0.08)
                } else if name.contains("螺") {
                    curve([CGPoint(x: c.x - r * 0.62, y: c.y + r * 0.52), CGPoint(x: c.x - r * 0.20, y: c.y - r * 0.10),
                           CGPoint(x: c.x + r * 0.28, y: c.y - r * 0.52), CGPoint(x: c.x + r * 0.62, y: c.y - r * 0.30),
                           CGPoint(x: c.x + r * 0.34, y: c.y + r * 0.22), CGPoint(x: c.x - r * 0.18, y: c.y + r * 0.48)], cream, r * 0.16)
                    for k in 0..<4 {
                        ring(c.x - r * 0.30 + CGFloat(k) * r * 0.22, c.y + r * 0.34 - CGFloat(k) * r * 0.20, r * 0.16, r * 0.12, gold, r * 0.035)
                    }
                } else {
                    fillPath([CGPoint(x: c.x - r * 0.58, y: c.y + r * 0.42), CGPoint(x: c.x - r * 0.42, y: c.y - r * 0.42),
                              CGPoint(x: c.x, y: c.y - r * 0.68), CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.42),
                              CGPoint(x: c.x + r * 0.58, y: c.y + r * 0.42)], main)
                    grain(CGRect(x: c.x - r * 0.45, y: c.y - r * 0.45, width: r * 0.9, height: r * 0.8), dark, 4)
                    line(CGPoint(x: c.x - r * 0.58, y: c.y + r * 0.42), CGPoint(x: c.x + r * 0.58, y: c.y + r * 0.42), dark, r * 0.07)
                    text(name.contains("三清") ? "三清" : String(name.prefix(2)), c.x, c.y - r * 0.02, r * 0.28, cream)
                    ellipse(c.x, c.y + r * 0.62, r * 0.13, r * 0.13, red)
                    line(CGPoint(x: c.x, y: c.y - r * 0.68), CGPoint(x: c.x, y: c.y - r * 0.90), gold, r * 0.06)
                }
            case 9: // 印牌令牌八卦牌
                if name.contains("八卦") || name.contains("太极") || name.contains("九宫") || name.contains("河图") {
                    ellipse(c.x, c.y, r * 0.72, r * 0.72, main)
                    ring(c.x, c.y, r * 0.72, r * 0.72, dark, r * 0.05)
                    for k in 0..<8 {
                        let a = Double(k) * Double.pi / 4 - Double.pi / 2
                        trigram(c.x + cos(a) * r * 0.55, c.y + sin(a) * r * 0.55, r * 0.085, k, ink)
                    }
                    taiji(c.x, c.y, r * 0.30)
                    line(CGPoint(x: c.x, y: c.y - r * 0.72), CGPoint(x: c.x, y: c.y - r * 0.94), red, r * 0.05)
                } else {
                    fillPath([CGPoint(x: c.x - r * 0.42, y: c.y - r * 0.78), CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.78),
                              CGPoint(x: c.x + r * 0.48, y: c.y + r * 0.62), CGPoint(x: c.x, y: c.y + r * 0.86),
                              CGPoint(x: c.x - r * 0.48, y: c.y + r * 0.62)], main)
                    grain(CGRect(x: c.x - r * 0.36, y: c.y - r * 0.68, width: r * 0.72, height: r * 1.3), dark, 5)
                    ctx.stroke(Path(CGRect(x: c.x - r * 0.32, y: c.y - r * 0.64, width: r * 0.64, height: r * 1.18)), with: .color(gold), lineWidth: r * 0.035)
                    let label = name.contains("五雷") ? "五雷号令" : (name.contains("天师") ? "天师印" : String(name.prefix(4)))
                    for (i, ch) in Array(label).enumerated() {
                        text(String(ch), c.x, c.y - r * 0.42 + CGFloat(i) * r * 0.30, r * 0.30, red)
                    }
                    ellipse(c.x, c.y - r * 0.88, r * 0.08, r * 0.08, gold)
                }
            case 10: // 摇钱树聚宝盆元宝花木
                if name.contains("盆") {
                    fillPath([CGPoint(x: c.x - r * 0.66, y: c.y - r * 0.05), CGPoint(x: c.x + r * 0.66, y: c.y - r * 0.05),
                              CGPoint(x: c.x + r * 0.48, y: c.y + r * 0.62), CGPoint(x: c.x - r * 0.48, y: c.y + r * 0.62)], main)
                    ellipse(c.x, c.y - r * 0.05, r * 0.66, r * 0.16, gold)
                    for k in 0..<7 { coin(c.x + CGFloat(k - 3) * r * 0.18, c.y - r * 0.28 - (k % 2 == 0 ? r * 0.08 : 0), r * 0.15) }
                    text("聚宝", c.x, c.y + r * 0.34, r * 0.30, cream)
                } else if name.contains("元宝") {
                    fillPath([CGPoint(x: c.x - r * 0.70, y: c.y + r * 0.42), CGPoint(x: c.x - r * 0.52, y: c.y - r * 0.28),
                              CGPoint(x: c.x, y: c.y - r * 0.02), CGPoint(x: c.x + r * 0.52, y: c.y - r * 0.28),
                              CGPoint(x: c.x + r * 0.70, y: c.y + r * 0.42), CGPoint(x: c.x + r * 0.42, y: c.y + r * 0.66),
                              CGPoint(x: c.x - r * 0.42, y: c.y + r * 0.66)], gold)
                    ellipse(c.x, c.y - r * 0.10, r * 0.28, r * 0.18, Color(red: 0.99, green: 0.86, blue: 0.36))
                    text("招财", c.x, c.y + r * 0.38, r * 0.30, red)
                } else {
                    fillPath([CGPoint(x: c.x - r * 0.42, y: c.y + r * 0.88), CGPoint(x: c.x + r * 0.42, y: c.y + r * 0.88),
                              CGPoint(x: c.x + r * 0.32, y: c.y + r * 0.48), CGPoint(x: c.x - r * 0.32, y: c.y + r * 0.48)], Color(red: 0.62, green: 0.28, blue: 0.14))
                    line(CGPoint(x: c.x, y: c.y + r * 0.52), CGPoint(x: c.x, y: c.y - r * 0.28), dark, r * 0.10)
                    for k in 0..<9 {
                        let a = Double(k) * Double.pi * 2 / 9
                        let px = c.x + cos(a) * r * 0.42, py = c.y - r * 0.42 + sin(a) * r * 0.34
                        ellipse(px, py, r * 0.20, r * 0.16, Color(red: 0.18, green: 0.52, blue: 0.24))
                        if name.contains("摇钱") || name.contains("发财") { coin(px, py, r * 0.11) }
                        else { ellipse(px, py, r * 0.09, r * 0.09, red) }
                    }
                    text(String(name.prefix(2)), c.x, c.y + r * 0.70, r * 0.24, cream)
                }
            case 11: // 瑞兽：貔貅麒麟龙龟金蟾象马鱼等分特征
                ellipse(c.x - r * 0.08, c.y + r * 0.18, r * 0.58, r * 0.40, main)
                grain(CGRect(x: c.x - r * 0.55, y: c.y - r * 0.10, width: r * 1.0, height: r * 0.55), dark, 5)
                ellipse(c.x + r * 0.48, c.y - r * 0.22, r * 0.30, r * 0.30, main)
                ellipse(c.x + r * 0.58, c.y - r * 0.28, r * 0.045, r * 0.045, ink)
                curve([CGPoint(x: c.x + r * 0.52, y: c.y - r * 0.02), CGPoint(x: c.x + r * 0.72, y: c.y + r * 0.02)], red, r * 0.05)
                for dx in [-0.42, -0.14, 0.22, 0.44] {
                    line(CGPoint(x: c.x + r * CGFloat(dx), y: c.y + r * 0.48), CGPoint(x: c.x + r * CGFloat(dx), y: c.y + r * 0.80), dark, r * 0.11)
                    ellipse(c.x + r * CGFloat(dx), c.y + r * 0.82, r * 0.09, r * 0.05, dark)
                }
                curve([CGPoint(x: c.x - r * 0.62, y: c.y + r * 0.02), CGPoint(x: c.x - r * 0.88, y: c.y - r * 0.34), CGPoint(x: c.x - r * 0.72, y: c.y - r * 0.62)], dark, r * 0.08)
                if name.contains("貔貅") {
                    line(CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.50), CGPoint(x: c.x + r * 0.58, y: c.y - r * 0.86), gold, r * 0.08)
                    fillPath([CGPoint(x: c.x - r * 0.30, y: c.y - r * 0.16), CGPoint(x: c.x + r * 0.18, y: c.y - r * 0.48), CGPoint(x: c.x + r * 0.10, y: c.y + r * 0.02)], gold.opacity(0.9))
                    coin(c.x + r * 0.68, c.y + r * 0.28, r * 0.16)
                } else if name.contains("麒麟") {
                    line(CGPoint(x: c.x + r * 0.36, y: c.y - r * 0.48), CGPoint(x: c.x + r * 0.30, y: c.y - r * 0.88), gold, r * 0.07)
                    line(CGPoint(x: c.x + r * 0.56, y: c.y - r * 0.48), CGPoint(x: c.x + r * 0.66, y: c.y - r * 0.88), gold, r * 0.07)
                    for k in 0..<6 { ring(c.x - r * 0.38 + CGFloat(k % 3) * r * 0.30, c.y + CGFloat(k / 3) * r * 0.28, r * 0.12, r * 0.09, gold.opacity(0.8), r * 0.03) }
                    if name.contains("送子") { ellipse(c.x - r * 0.10, c.y - r * 0.42, r * 0.18, r * 0.20, cream) }
                } else if name.contains("龙龟") || name.contains("龟") {
                    ellipse(c.x - r * 0.12, c.y + r * 0.10, r * 0.52, r * 0.38, Color(red: 0.24, green: 0.46, blue: 0.28))
                    for k in 0..<6 { ring(c.x - r * 0.38 + CGFloat(k % 3) * r * 0.28, c.y - r * 0.02 + CGFloat(k / 3) * r * 0.26, r * 0.11, r * 0.09, gold, r * 0.03) }
                    line(CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.48), CGPoint(x: c.x + r * 0.62, y: c.y - r * 0.82), gold, r * 0.06)
                    coin(c.x - r * 0.12, c.y - r * 0.42, r * 0.17)
                } else if name.contains("蟾") {
                    ellipse(c.x, c.y + r * 0.30, r * 0.62, r * 0.44, gold)
                    ellipse(c.x - r * 0.28, c.y - r * 0.18, r * 0.13, r * 0.13, cream)
                    ellipse(c.x + r * 0.28, c.y - r * 0.18, r * 0.13, r * 0.13, cream)
                    ellipse(c.x - r * 0.28, c.y - r * 0.18, r * 0.05, r * 0.05, ink)
                    ellipse(c.x + r * 0.28, c.y - r * 0.18, r * 0.05, r * 0.05, ink)
                    coin(c.x, c.y + r * 0.34, r * 0.24)
                    for k in 0..<10 { ellipse(c.x + CGFloat(rng.double(-0.5, 0.5)) * r, c.y + CGFloat(rng.double(-0.05, 0.55)) * r, r * 0.045, r * 0.045, dark.opacity(0.6)) }
                } else if name.contains("象") {
                    curve([CGPoint(x: c.x + r * 0.68, y: c.y - r * 0.10), CGPoint(x: c.x + r * 0.92, y: c.y + r * 0.28), CGPoint(x: c.x + r * 0.78, y: c.y + r * 0.62)], main, r * 0.16)
                    ellipse(c.x + r * 0.34, c.y - r * 0.24, r * 0.24, r * 0.30, dark.opacity(0.75))
                    fillPath([CGPoint(x: c.x - r * 0.34, y: c.y - r * 0.24), CGPoint(x: c.x + r * 0.24, y: c.y - r * 0.24),
                              CGPoint(x: c.x + r * 0.18, y: c.y + r * 0.02), CGPoint(x: c.x - r * 0.28, y: c.y + r * 0.02)], red)
                } else if name.contains("马") {
                    curve([CGPoint(x: c.x + r * 0.38, y: c.y - r * 0.42), CGPoint(x: c.x + r * 0.62, y: c.y - r * 0.78)], dark, r * 0.14)
                    fillPath([CGPoint(x: c.x - r * 0.30, y: c.y - r * 0.22), CGPoint(x: c.x + r * 0.28, y: c.y - r * 0.22),
                              CGPoint(x: c.x + r * 0.22, y: c.y + r * 0.04), CGPoint(x: c.x - r * 0.24, y: c.y + r * 0.04)], red)
                } else if name.contains("鱼") || name.contains("鸳鸯") {
                    ellipse(c.x - r * 0.05, c.y + r * 0.12, r * 0.58, r * 0.34, Color(red: 0.92, green: 0.42, blue: 0.14))
                    fillPath([CGPoint(x: c.x - r * 0.58, y: c.y + r * 0.12), CGPoint(x: c.x - r * 0.92, y: c.y - r * 0.22), CGPoint(x: c.x - r * 0.88, y: c.y + r * 0.48)], red)
                    ellipse(c.x + r * 0.36, c.y + r * 0.02, r * 0.05, r * 0.05, ink)
                    for k in 0..<4 { curve([CGPoint(x: c.x - r * 0.30 + CGFloat(k) * r * 0.20, y: c.y - r * 0.12), CGPoint(x: c.x - r * 0.22 + CGFloat(k) * r * 0.20, y: c.y + r * 0.14), CGPoint(x: c.x - r * 0.30 + CGFloat(k) * r * 0.20, y: c.y + r * 0.38)], gold, r * 0.035) }
                } else if name.contains("鸡") {
                    fillPath([CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.52), CGPoint(x: c.x + r * 0.78, y: c.y - r * 0.34), CGPoint(x: c.x + r * 0.40, y: c.y - r * 0.16)], gold)
                    ellipse(c.x + r * 0.38, c.y - r * 0.58, r * 0.13, r * 0.13, red)
                    curve([CGPoint(x: c.x - r * 0.55, y: c.y), CGPoint(x: c.x - r * 0.92, y: c.y - r * 0.52)], Color(red: 0.16, green: 0.48, blue: 0.30), r * 0.10)
                } else {
                    text(String(name.prefix(2)), c.x - r * 0.08, c.y + r * 0.16, r * 0.30, cream)
                }
            case 12: // 画贴卷轴
                fillPath([CGPoint(x: c.x - r * 0.58, y: c.y - r * 0.82), CGPoint(x: c.x + r * 0.58, y: c.y - r * 0.82),
                          CGPoint(x: c.x + r * 0.58, y: c.y + r * 0.82), CGPoint(x: c.x - r * 0.58, y: c.y + r * 0.82)], cream)
                ctx.stroke(Path(CGRect(x: c.x - r * 0.58, y: c.y - r * 0.82, width: r * 1.16, height: r * 1.64)), with: .color(red), lineWidth: r * 0.05)
                line(CGPoint(x: c.x - r * 0.70, y: c.y - r * 0.82), CGPoint(x: c.x + r * 0.70, y: c.y - r * 0.82), dark, r * 0.09)
                line(CGPoint(x: c.x - r * 0.70, y: c.y + r * 0.82), CGPoint(x: c.x + r * 0.70, y: c.y + r * 0.82), dark, r * 0.09)
                if name.contains("山水") || name.contains("靠山") || name.contains("旭日") {
                    fillPath([CGPoint(x: c.x - r * 0.50, y: c.y + r * 0.48), CGPoint(x: c.x - r * 0.18, y: c.y - r * 0.28),
                              CGPoint(x: c.x + r * 0.08, y: c.y + r * 0.10), CGPoint(x: c.x + r * 0.30, y: c.y - r * 0.42),
                              CGPoint(x: c.x + r * 0.50, y: c.y + r * 0.48)], Color(red: 0.24, green: 0.44, blue: 0.36))
                    ellipse(c.x + r * 0.32, c.y - r * 0.52, r * 0.14, r * 0.14, red)
                    curve([CGPoint(x: c.x - r * 0.44, y: c.y + r * 0.62), CGPoint(x: c.x, y: c.y + r * 0.50), CGPoint(x: c.x + r * 0.44, y: c.y + r * 0.62)], Color(red: 0.20, green: 0.48, blue: 0.72), r * 0.05)
                } else if name.contains("鱼") {
                    for k in 0..<3 {
                        ellipse(c.x + CGFloat(k - 1) * r * 0.30, c.y + CGFloat(k % 2) * r * 0.34 - r * 0.12, r * 0.20, r * 0.12, red)
                    }
                } else {
                    let label = name.contains("福") ? "福" : (name.contains("寿") ? "寿" : String(name.prefix(1)))
                    text(label, c.x, c.y - r * 0.08, r * 0.72, red)
                    text(String(name.prefix(4)), c.x, c.y + r * 0.52, r * 0.22, ink)
                }
            case 13: // 香炉供灯
                if name.contains("灯") {
                    fillPath([CGPoint(x: c.x - r * 0.44, y: c.y - r * 0.52), CGPoint(x: c.x + r * 0.44, y: c.y - r * 0.52),
                              CGPoint(x: c.x + r * 0.34, y: c.y + r * 0.34), CGPoint(x: c.x - r * 0.34, y: c.y + r * 0.34)], red.opacity(0.92))
                    for k in 0..<5 { line(CGPoint(x: c.x + CGFloat(k - 2) * r * 0.18, y: c.y - r * 0.52), CGPoint(x: c.x + CGFloat(k - 2) * r * 0.14, y: c.y + r * 0.34), gold.opacity(0.8), r * 0.03) }
                    text("福", c.x, c.y - r * 0.08, r * 0.42, gold)
                    line(CGPoint(x: c.x, y: c.y - r * 0.52), CGPoint(x: c.x, y: c.y - r * 0.88), gold, r * 0.05)
                    for dx in [-0.20, -0.10, 0.0, 0.10, 0.20] {
                        curve([CGPoint(x: c.x, y: c.y + r * 0.34), CGPoint(x: c.x + r * CGFloat(dx), y: c.y + r * 0.78)], gold, r * 0.04)
                    }
                } else {
                    ellipse(c.x, c.y + r * 0.28, r * 0.62, r * 0.42, main)
                    ring(c.x, c.y + r * 0.28, r * 0.62, r * 0.42, dark, r * 0.045)
                    ellipse(c.x, c.y - r * 0.08, r * 0.50, r * 0.16, dark)
                    for dx in [-0.28, -0.14, 0.0, 0.14, 0.28] {
                        line(CGPoint(x: c.x + r * CGFloat(dx), y: c.y - r * 0.10), CGPoint(x: c.x + r * CGFloat(dx) * 1.25, y: c.y - r * 0.78), Color(red: 0.55, green: 0.32, blue: 0.14), r * 0.035)
                        ellipse(c.x + r * CGFloat(dx) * 1.25, c.y - r * 0.80, r * 0.045, r * 0.045, red)
                        curve([CGPoint(x: c.x + r * CGFloat(dx) * 1.25, y: c.y - r * 0.84), CGPoint(x: c.x + r * CGFloat(dx) * 1.45, y: c.y - r * 1.0)], cream.opacity(0.65), r * 0.03)
                    }
                    for dx in [-0.38, 0.0, 0.38] { line(CGPoint(x: c.x + r * CGFloat(dx), y: c.y + r * 0.62), CGPoint(x: c.x + r * CGFloat(dx), y: c.y + r * 0.86), dark, r * 0.09) }
                    text("香", c.x, c.y + r * 0.32, r * 0.34, cream)
                }
            case 14: // 罗盘鲁班尺墨斗
                if name.contains("尺") {
                    fillPath([CGPoint(x: c.x - r * 0.82, y: c.y - r * 0.20), CGPoint(x: c.x + r * 0.82, y: c.y - r * 0.20),
                              CGPoint(x: c.x + r * 0.82, y: c.y + r * 0.28), CGPoint(x: c.x - r * 0.82, y: c.y + r * 0.28)], Color(red: 0.86, green: 0.66, blue: 0.34))
                    grain(CGRect(x: c.x - r * 0.78, y: c.y - r * 0.16, width: r * 1.56, height: r * 0.40), dark, 3)
                    let words = ["财", "病", "离", "义", "官", "劫", "害", "本"]
                    for k in 0..<8 {
                        let xx = c.x - r * 0.72 + CGFloat(k) * r * 0.205
                        line(CGPoint(x: xx, y: c.y - r * 0.20), CGPoint(x: xx, y: c.y + r * 0.28), ink, max(1, r * 0.025))
                        text(words[k], xx + r * 0.10, c.y + r * 0.04, r * 0.20, k % 2 == 0 ? red : ink)
                    }
                    text(name.contains("鲁班") ? "鲁班尺" : "门公尺", c.x, c.y + r * 0.58, r * 0.30, gold)
                } else if name.contains("墨斗") {
                    ellipse(c.x - r * 0.28, c.y + r * 0.22, r * 0.42, r * 0.36, main)
                    ellipse(c.x - r * 0.28, c.y + r * 0.10, r * 0.28, r * 0.16, ink)
                    line(CGPoint(x: c.x - r * 0.05, y: c.y + r * 0.05), CGPoint(x: c.x + r * 0.78, y: c.y - r * 0.42), ink, r * 0.035)
                    ellipse(c.x + r * 0.80, c.y - r * 0.44, r * 0.09, r * 0.09, red)
                    ring(c.x + r * 0.42, c.y + r * 0.36, r * 0.24, r * 0.24, gold, r * 0.06)
                } else {
                    ellipse(c.x, c.y, r * 0.80, r * 0.80, Color(red: 0.42, green: 0.24, blue: 0.10))
                    ring(c.x, c.y, r * 0.80, r * 0.80, gold, r * 0.05)
                    ring(c.x, c.y, r * 0.62, r * 0.62, cream.opacity(0.8), r * 0.03)
                    ring(c.x, c.y, r * 0.42, r * 0.42, cream.opacity(0.7), r * 0.03)
                    let dirs = ["子", "癸", "丑", "艮", "寅", "甲", "卯", "乙", "辰", "巽", "巳", "丙", "午", "丁", "未", "坤", "申", "庚", "酉", "辛", "戌", "乾", "亥", "壬"]
                    for k in 0..<24 {
                        let a = Double(k) * Double.pi / 12 - Double.pi / 2
                        text(dirs[k], c.x + cos(a) * r * 0.70, c.y + sin(a) * r * 0.70, r * 0.16, cream)
                    }
                    for k in 0..<8 {
                        let a = Double(k) * Double.pi / 4 - Double.pi / 2
                        trigram(c.x + cos(a) * r * 0.50, c.y + sin(a) * r * 0.50, r * 0.07, k, gold)
                    }
                    ellipse(c.x, c.y, r * 0.22, r * 0.22, cream)
                    line(CGPoint(x: c.x, y: c.y), CGPoint(x: c.x, y: c.y - r * 0.19), red, r * 0.05)
                    line(CGPoint(x: c.x, y: c.y), CGPoint(x: c.x, y: c.y + r * 0.19), ink, r * 0.05)
                }
            case 15: // 中国结风铃门环挂件
                if name.contains("风铃") {
                    line(CGPoint(x: c.x, y: c.y - r * 0.92), CGPoint(x: c.x, y: c.y - r * 0.55), red, r * 0.05)
                    ellipse(c.x, c.y - r * 0.48, r * 0.42, r * 0.14, main)
                    for k in 0..<6 {
                        let xx = c.x + CGFloat(k - 2) * r * 0.20 - r * 0.10
                        line(CGPoint(x: xx, y: c.y - r * 0.40), CGPoint(x: xx, y: c.y + r * 0.42), gold, r * 0.07)
                        ellipse(xx, c.y + r * 0.50, r * 0.055, r * 0.055, red)
                    }
                    text("铃", c.x, c.y + r * 0.76, r * 0.28, gold)
                } else if name.contains("门环") {
                    ellipse(c.x, c.y - r * 0.34, r * 0.42, r * 0.42, main)
                    ellipse(c.x - r * 0.15, c.y - r * 0.44, r * 0.06, r * 0.06, ink)
                    ellipse(c.x + r * 0.15, c.y - r * 0.44, r * 0.06, r * 0.06, ink)
                    text("狮", c.x, c.y - r * 0.20, r * 0.34, cream)
                    ring(c.x, c.y + r * 0.34, r * 0.40, r * 0.40, gold, r * 0.09)
                } else {
                    line(CGPoint(x: c.x, y: c.y - r * 0.94), CGPoint(x: c.x, y: c.y - r * 0.52), red, r * 0.06)
                    for k in 0..<3 {
                        ring(c.x, c.y - r * 0.28 + CGFloat(k) * r * 0.22, r * (0.30 - CGFloat(k) * 0.04), r * 0.16, red, r * 0.07)
                    }
                    text("福", c.x, c.y - r * 0.06, r * 0.36, gold)
                    for dx in [-0.24, -0.12, 0.0, 0.12, 0.24] {
                        curve([CGPoint(x: c.x, y: c.y + r * 0.24), CGPoint(x: c.x + r * CGFloat(dx), y: c.y + r * 0.88)], red, r * 0.045)
                    }
                }
            case 17: // 风水轮鱼缸
                fillPath([CGPoint(x: c.x - r * 0.66, y: c.y - r * 0.42), CGPoint(x: c.x + r * 0.66, y: c.y - r * 0.42),
                          CGPoint(x: c.x + r * 0.54, y: c.y + r * 0.62), CGPoint(x: c.x - r * 0.54, y: c.y + r * 0.62)], Color(red: 0.36, green: 0.66, blue: 0.84).opacity(0.75))
                ctx.stroke(Path(CGRect(x: c.x - r * 0.66, y: c.y - r * 0.42, width: r * 1.32, height: r * 1.04)), with: .color(cream.opacity(0.8)), lineWidth: r * 0.04)
                for k in 0..<3 {
                    let yy = c.y - r * 0.10 + CGFloat(k) * r * 0.28
                    curve([CGPoint(x: c.x - r * 0.52, y: yy), CGPoint(x: c.x - r * 0.18, y: yy - r * 0.10), CGPoint(x: c.x + r * 0.18, y: yy), CGPoint(x: c.x + r * 0.52, y: yy - r * 0.10)], cream.opacity(0.85), r * 0.04)
                    ellipse(c.x + CGFloat(k - 1) * r * 0.34, yy + r * 0.12, r * 0.16, r * 0.09, red)
                }
                if name.contains("风水轮") {
                    ring(c.x, c.y - r * 0.62, r * 0.28, r * 0.28, gold, r * 0.06)
                    for k in 0..<6 {
                        let a = Double(k) * Double.pi / 3
                        line(CGPoint(x: c.x, y: c.y - r * 0.62), CGPoint(x: c.x + cos(a) * r * 0.28, y: c.y - r * 0.62 + sin(a) * r * 0.28), gold, r * 0.04)
                    }
                }
            default: // 拂尘如意笔通用法物
                if name.contains("拂尘") {
                    line(CGPoint(x: c.x - r * 0.10, y: c.y + r * 0.86), CGPoint(x: c.x + r * 0.08, y: c.y - r * 0.08), dark, r * 0.11)
                    for k in 0..<11 {
                        let dx = CGFloat(k - 5) * r * 0.085
                        curve([CGPoint(x: c.x + r * 0.08, y: c.y - r * 0.08), CGPoint(x: c.x + dx, y: c.y - r * 0.62), CGPoint(x: c.x + dx * 1.25, y: c.y - r * 0.94)], cream.opacity(0.92), r * 0.035)
                    }
                } else if name.contains("如意") {
                    curve([CGPoint(x: c.x - r * 0.62, y: c.y + r * 0.62), CGPoint(x: c.x - r * 0.10, y: c.y + r * 0.10), CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.34)], main, r * 0.16)
                    ellipse(c.x + r * 0.46, c.y - r * 0.48, r * 0.30, r * 0.24, main)
                    ring(c.x + r * 0.46, c.y - r * 0.48, r * 0.18, r * 0.13, gold, r * 0.04)
                    text("如意", c.x - r * 0.18, c.y + r * 0.34, r * 0.28, cream)
                } else if name.contains("笔") {
                    line(CGPoint(x: c.x + r * 0.42, y: c.y - r * 0.82), CGPoint(x: c.x - r * 0.08, y: c.y + r * 0.28), dark, r * 0.11)
                    fillPath([CGPoint(x: c.x - r * 0.08, y: c.y + r * 0.28), CGPoint(x: c.x - r * 0.34, y: c.y + r * 0.82), CGPoint(x: c.x + r * 0.10, y: c.y + r * 0.52)], ink)
                    text("文昌", c.x + r * 0.30, c.y - r * 0.30, r * 0.28, gold)
                } else {
                    taiji(c.x, c.y - r * 0.10, r * 0.48)
                    text(String(name.prefix(4)), c.x, c.y + r * 0.62, r * 0.28, gold)
                }
            }
            // 纹样点缀：按组合纹样加小纹，不遮主体
            if variant.pattern.contains("云") {
                for k in 0..<3 {
                    curve([CGPoint(x: c.x - r * 0.78, y: c.y - r * 0.72 + CGFloat(k) * r * 0.62),
                           CGPoint(x: c.x - r * 0.58, y: c.y - r * 0.86 + CGFloat(k) * r * 0.62),
                           CGPoint(x: c.x - r * 0.42, y: c.y - r * 0.68 + CGFloat(k) * r * 0.62)], gold.opacity(0.55), max(1, r * 0.03))
                }
            }
            if variant.pendant.contains("红绳") || variant.pendant.contains("流苏") || variant.pendant.contains("五色") {
                for dx in [-0.10, 0.0, 0.10] {
                    curve([CGPoint(x: c.x + r * 0.72, y: c.y + r * 0.52), CGPoint(x: c.x + r * (0.72 + CGFloat(dx)), y: c.y + r * 0.94)], red, max(1, r * 0.035))
                }
            }
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.50), radius: 6)
    }
}

struct FaQiView: View {
    @State var searchText = ""
    @State var selectedCategory = "全部"
    var shown: [FaQiItem] {
        faQiItems.filter { item in
            let v = faQiVariant(item, seed: 0)
            return (selectedCategory == "全部" || item.category == selectedCategory)
                && (searchText.isEmpty || item.name.contains(searchText) || item.category.contains(searchText)
                    || item.use.contains(searchText) || v.comboName.contains(searchText)
                    || v.material.contains(searchText) || v.pattern.contains(searchText))
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("神用法器大全（基础\(faQiItems.count)种 · 组合无限种）").font(.title3.bold()).foregroundColor(.yellow)
                    Text("每种照真样子画，器形材质纹样一眼认出。材质二十四种、尺寸十二档、纹样二十种、工艺十六种、配色十二种、底座八种、吊坠八种组合无限种，自动起名。点一种进单独窗口，换一种出新组合。")
                        .font(.subheadline).foregroundColor(.gray)
                    TextField("搜索法器，例如：桃木剑、貔貅、文昌、雷击、云纹", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(["全部"] + faQiCategories, id: \.self) { cat in
                                Button {
                                    selectedCategory = cat
                                } label: {
                                    Text(cat == "全部" ? "全部\(faQiItems.count)种" : "\(cat)\(faQiItems.filter { $0.category == cat }.count)种")
                                        .font(.subheadline.bold())
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .background(selectedCategory == cat ? Color.yellow : Color.white.opacity(0.12))
                                        .foregroundColor(selectedCategory == cat ? .black : .yellow)
                                        .cornerRadius(8).contentShape(Rectangle())
                                }.buttonStyle(BigYellowButtonStyle())
                            }
                        }
                    }
                }
                if shown.isEmpty {
                    Card { Text("没找到这种法器，换个词搜搜，例如桃木、铜钱、文昌。").font(.subheadline) }
                }
                LazyVStack(spacing: 10) {
                    ForEach(shown) { item in
                        NavigationLink(destination: FaQiDetailView(item: item)) {
                            Card {
                                HStack(spacing: 12) {
                                    FaQiArt(item: item, size: 84)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.name).font(.headline).foregroundColor(.yellow)
                                        Text(faQiVariant(item, seed: 0).comboName).font(.footnote).foregroundColor(Color(red: 0.92, green: 0.78, blue: 0.48))
                                        Text("\(item.category) · \(item.use)").font(.subheadline).foregroundColor(.gray)
                                    }
                                    Spacer()
                                    Text("单独窗口").font(.footnote).foregroundColor(.orange)
                                }
                            }
                        }.buttonStyle(.plain)
                    }
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle("神用法器")
    }
}

struct FaQiDetailView: View {
    var item: FaQiItem
    @State var variantSeed = 0
    @State var showWindow = false
    @State var showShare = false
    @State var savedTip = ""
    @AppStorage("faqi_favorites") var favoritesText = ""
    var variant: FaQiVariant { faQiVariant(item, seed: variantSeed) }
    var isFavorite: Bool { favoritesText.split(separator: ",").contains(Substring(variant.comboName)) }
    func toggleFavorite() {
        var arr = favoritesText.split(separator: ",").map(String.init)
        if arr.contains(variant.comboName) { arr.removeAll(where: { $0 == variant.comboName }) }
        else { arr.insert(variant.comboName, at: 0) }
        favoritesText = arr.joined(separator: ",")
    }
    @MainActor func renderImage() -> UIImage? {
        let renderer = ImageRenderer(content: FaQiArt(item: item, size: 640, variantSeed: variantSeed)
            .frame(width: 640, height: 640).background(Color(red: 0.13, green: 0.07, blue: 0.03)))
        renderer.scale = 2
        return renderer.uiImage
    }
    @MainActor func saveToAlbum() {
        guard let img = renderImage() else { savedTip = "生成图片失败，再点一次"; return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            if status == .authorized || status == .limited {
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAsset(from: img)
                }) { ok, _ in
                    DispatchQueue.main.async { savedTip = ok ? "已保存到相册" : "保存失败，检查相册权限" }
                }
            } else {
                DispatchQueue.main.async { savedTip = "相册权限没开，去设置里打开照片权限" }
            }
        }
    }
    @ViewBuilder var actionButtons: some View {
        HStack(spacing: 10) {
            Button("换一种") { variantSeed += 1; savedTip = "" }
                .font(.headline).padding(.vertical, 12).frame(maxWidth: .infinity)
                .background(Color.yellow).foregroundColor(.black).cornerRadius(10).contentShape(Rectangle())
            Button("单独窗口") { showWindow = true }
                .font(.headline).padding(.vertical, 12).frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.14)).foregroundColor(.yellow).cornerRadius(10).contentShape(Rectangle())
        }
        HStack(spacing: 10) {
            Button("存相册") { saveToAlbum() }
                .font(.headline).padding(.vertical, 12).frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.14)).foregroundColor(.yellow).cornerRadius(10).contentShape(Rectangle())
            Button("分享") { showShare = true }
                .font(.headline).padding(.vertical, 12).frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.14)).foregroundColor(.yellow).cornerRadius(10).contentShape(Rectangle())
            Button(isFavorite ? "已收藏" : "收藏") { toggleFavorite() }
                .font(.headline).padding(.vertical, 12).frame(maxWidth: .infinity)
                .background(isFavorite ? Color(red: 0.80, green: 0.12, blue: 0.06) : Color.white.opacity(0.14))
                .foregroundColor(.white).cornerRadius(10).contentShape(Rectangle())
        }
        if !savedTip.isEmpty { Text(savedTip).font(.subheadline).foregroundColor(.yellow) }
    }
    @ViewBuilder var detailCards: some View {
        Card {
            HStack { Spacer(); FaQiArt(item: item, size: 230, variantSeed: variantSeed); Spacer() }
            Text(variant.comboName).font(.title2.bold()).foregroundColor(.yellow)
            Text("\(item.category) · \(item.use)").font(.subheadline).foregroundColor(.gray)
            Text("材质\(variant.material) · \(variant.sizeName) · \(variant.pattern) · \(variant.craft) · \(variant.colorName) · \(variant.base) · \(variant.pendant)")
                .font(.footnote).foregroundColor(Color(red: 0.92, green: 0.78, blue: 0.48))
            actionButtons
        }
        Card {
            Text("用途").font(.headline).foregroundColor(.yellow)
            Text("\(item.use)。").font(.subheadline)
            Text("摆哪里和朝向").font(.headline).foregroundColor(.yellow)
            Text(faQiPlace(item)).font(.subheadline)
            Text("禁忌").font(.headline).foregroundColor(.yellow)
            Text(faQiTaboo(item)).font(.subheadline)
            Text("开光").font(.headline).foregroundColor(.yellow)
            Text(faQiKaiguang(item)).font(.subheadline)
            Text("保养").font(.headline).foregroundColor(.yellow)
            Text(faQiBaoyang(item)).font(.subheadline)
            Text("解析").font(.headline).foregroundColor(.yellow)
            Text(faQiExplain(item)).font(.subheadline)
        }
        Card {
            SectionsView(name: variant.comboName, category: item.category,
                         mantra: "平安顺遂正气护身吉祥如意")
        }
        Text(disclaimerText).font(.footnote).foregroundColor(.gray)
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) { detailCards }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle(item.name)
        .sheet(isPresented: $showShare) {
            if let img = renderImage() { ShareSheet(items: [img]) }
        }
        .fullScreenCover(isPresented: $showWindow) {
            ZStack {
                WoodBackground().ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text(variant.comboName).font(.title3.bold()).foregroundColor(.yellow)
                            Spacer()
                            Button("关闭") { showWindow = false }
                                .font(.headline).padding(.horizontal, 16).padding(.vertical, 10)
                                .background(Color.white.opacity(0.14)).foregroundColor(.white).cornerRadius(10)
                        }
                        HStack { Spacer(); FaQiArt(item: item, size: 340, variantSeed: variantSeed); Spacer() }
                        Text("材质\(variant.material) · \(variant.sizeName) · \(variant.pattern) · \(variant.craft) · \(variant.colorName) · \(variant.base) · \(variant.pendant)")
                            .font(.subheadline).foregroundColor(Color(red: 0.92, green: 0.78, blue: 0.48))
                        actionButtons
                        Card {
                            Text("用途").font(.headline).foregroundColor(.yellow)
                            Text("\(item.use)。\(faQiPlace(item))").font(.subheadline)
                            Text("禁忌").font(.headline).foregroundColor(.yellow)
                            Text(faQiTaboo(item)).font(.subheadline)
                            Text("解析").font(.headline).foregroundColor(.yellow)
                            Text(faQiExplain(item)).font(.subheadline)
                        }
                        Card {
                            SectionsView(name: variant.comboName, category: item.category,
                                         mantra: "平安顺遂正气护身吉祥如意")
                        }
                    }.padding(16)
                }
            }
        }
    }
}

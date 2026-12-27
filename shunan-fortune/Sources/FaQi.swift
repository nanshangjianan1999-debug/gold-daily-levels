import SwiftUI

// MARK: - 神用法器大全
// 法器样子为程序按器形加种子画的示意图，每种不同，不冒充实物照片。
// 用途摆法开光保养为传统民俗说法整理，标注传统文化参考，不保证灵验，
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
    case "健康平安": base += "葫芦别装水别塞秽物；身体不舒服先看医生，法器不能替代看病吃药。"
    case "法器法物": base += "法印令牌别乱盖乱玩、朱砂别入口别让孩子摸；香炉供灯注意防火，人走火灭。"
    case "家居挂件": base += "风铃别挂床头正上方吵人、猛虎画别正对大门说法；孔明灯注意防火禁放区别放。"
    default: base += "车载挂件别挡视线、别太重砸玻璃；随身件别放裤后兜坐压。"
    }
    return base
}

func faQiKaiguang(_ item: FaQiItem) -> String {
    "开光说法：传统说法是请师傅开光或自己净手净心、选吉日、用清水或朱砂点眼、心中默念所求后摆正；不讲究的擦净摆好讨个心安也可以。开光是民俗仪式，不保证灵验，别花大钱请人开光，更别买天价法器，几十块的桃木铜器一样讨心安。"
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
    "解析白话：\(item.name)是\(item.category)类法器，传统说法\(item.use)。白话说就是老辈人摆它讨个心安、图个好兆头，摆对位置看着顺心，家里收拾干净明亮本身就舒服。法力感是视觉气势和民俗说法，传统文化参考，不保证灵验；真要解决问题，健康看医生、生意靠经营、学业靠读书，法器别当救命稻草，更别花大钱买贵重法器。"
}

// 法器示意图：按器形画，每种种子纹样颜色不同
func faQiShape(_ name: String) -> Int {
    if name.contains("剑") { return 0 }
    if name.contains("镜") || name.contains("球") || name.contains("扣") { return 1 }
    if name.contains("葫芦") { return 2 }
    if name.contains("钱") || name.contains("铜钱") { return 3 }
    if name.contains("塔") { return 4 }
    if name.contains("像") || name.contains("神") || name.contains("观音") || name.contains("弥勒") || name.contains("钟馗") || name.contains("关公") || name.contains("财神") || name.contains("月老") || name.contains("寿星") || name.contains("妈祖") || name.contains("土地公") || name.contains("灶君") { return 5 }
    if name.contains("手串") || name.contains("佛珠") || name.contains("念珠") || name.contains("菩提") { return 6 }
    if name.contains("水晶") || name.contains("晶") || name.contains("玉") || name.contains("石") { return 7 }
    if name.contains("铃") || name.contains("磬") || name.contains("钵") { return 8 }
    if name.contains("印") || name.contains("牌") || name.contains("令") { return 9 }
    if name.contains("树") || name.contains("花") || name.contains("竹") || name.contains("梅") || name.contains("荷") || name.contains("牡丹") { return 10 }
    if name.contains("鱼") || name.contains("龙") || name.contains("龟") || name.contains("麒麟") || name.contains("貔貅") || name.contains("蟾") || name.contains("象") || name.contains("马") || name.contains("鸡") || name.contains("鹿") || name.contains("蝠") || name.contains("鹤") || name.contains("鸳鸯") || name.contains("虎") || name.contains("狮") || name.contains("鹰") || name.contains("孔雀") || name.contains("喜鹊") { return 11 }
    if name.contains("画") || name.contains("图") || name.contains("贴") || name.contains("联") || name.contains("年画") || name.contains("唐卡") { return 12 }
    if name.contains("炉") || name.contains("灯") || name.contains("杯") { return 13 }
    if name.contains("罗盘") || name.contains("尺") || name.contains("斗") { return 14 }
    if name.contains("结") || name.contains("绳") || name.contains("线") || name.contains("带") || name.contains("挂件") || name.contains("风铃") { return 15 }
    return 16
}

struct FaQiArt: View {
    var item: FaQiItem
    var size: CGFloat = 72
    var body: some View {
        Canvas { ctx, canvasSize in
            let w = canvasSize.width, h = canvasSize.height
            let c = CGPoint(x: w / 2, y: h / 2)
            let r = min(w, h) / 2 - 3
            var rng = FuluRNG(state: seedHash("法器|" + item.name))
            // 铜盘底加金光晕
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [Color(red: 0.99, green: 0.90, blue: 0.62),
                                                             Color(red: 0.72, green: 0.48, blue: 0.18)]),
                                           center: c, startRadius: 0, endRadius: r))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                       with: .color(Color(red: 0.45, green: 0.28, blue: 0.08)), lineWidth: 2)
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.86, y: c.y - r * 0.86, width: r * 1.72, height: r * 1.72)),
                       with: .color(Color(red: 0.80, green: 0.12, blue: 0.06).opacity(0.55)), lineWidth: 1)
            // 种子星点雷纹
            for _ in 0..<10 {
                let a = rng.double(0, 6.28), rr = rng.double(0.55, 0.92) * Double(r)
                let p = CGPoint(x: c.x + cos(a) * rr, y: c.y + sin(a) * rr)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 1.6, y: p.y - 1.6, width: 3.2, height: 3.2)),
                         with: .color(Color(red: 0.80, green: 0.12, blue: 0.06).opacity(0.7)))
            }
            let ink = Color(red: 0.16, green: 0.09, blue: 0.04)
            let red = Color(red: 0.80, green: 0.12, blue: 0.06)
            let gold = Color(red: 0.85, green: 0.60, blue: 0.12)
            func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ lw: CGFloat) {
                var p = Path(); p.move(to: a); p.addLine(to: b)
                ctx.stroke(p, with: .color(color), lineWidth: lw)
            }
            switch faQiShape(item.name) {
            case 0: // 剑
                line(CGPoint(x: c.x, y: c.y - r * 0.78), CGPoint(x: c.x, y: c.y + r * 0.55), ink, 4)
                line(CGPoint(x: c.x - r * 0.42, y: c.y + r * 0.38), CGPoint(x: c.x + r * 0.42, y: c.y + r * 0.38), red, 4)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.10, y: c.y + r * 0.58, width: r * 0.20, height: r * 0.20)), with: .color(red))
            case 1: // 镜球扣
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.55, y: c.y - r * 0.55, width: r * 1.1, height: r * 1.1)), with: .color(ink), lineWidth: 4)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.34, y: c.y - r * 0.34, width: r * 0.68, height: r * 0.68)), with: .color(red), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.12, y: c.y - r * 0.12, width: r * 0.24, height: r * 0.24)), with: .color(gold))
            case 2: // 葫芦
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.30, y: c.y - r * 0.78, width: r * 0.60, height: r * 0.60)), with: .color(ink), lineWidth: 4)
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.48, y: c.y - r * 0.28, width: r * 0.96, height: r * 0.96)), with: .color(red), lineWidth: 4)
                line(CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.2), CGPoint(x: c.x + r * 0.3, y: c.y - r * 0.2), gold, 3)
            case 3: // 铜钱串
                for k in 0..<3 {
                    let cy = c.y + CGFloat(k - 1) * r * 0.52
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.34, y: cy - r * 0.34, width: r * 0.68, height: r * 0.68)), with: .color(gold), lineWidth: 4)
                    ctx.stroke(Path(CGRect(x: c.x - r * 0.13, y: cy - r * 0.13, width: r * 0.26, height: r * 0.26)), with: .color(ink), lineWidth: 2)
                }
                line(CGPoint(x: c.x, y: c.y - r * 0.9), CGPoint(x: c.x, y: c.y + r * 0.9), red, 2)
            case 4: // 塔
                for k in 0..<5 {
                    let yy = c.y + r * 0.72 - CGFloat(k) * r * 0.34
                    let half = r * (0.62 - CGFloat(k) * 0.10)
                    line(CGPoint(x: c.x - half, y: yy), CGPoint(x: c.x + half, y: yy), k % 2 == 0 ? ink : red, 5)
                    line(CGPoint(x: c.x - half * 0.6, y: yy), CGPoint(x: c.x - half * 0.6, y: yy - r * 0.30), ink, 3)
                    line(CGPoint(x: c.x + half * 0.6, y: yy), CGPoint(x: c.x + half * 0.6, y: yy - r * 0.30), ink, 3)
                }
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.09, y: c.y - r * 0.92, width: r * 0.18, height: r * 0.18)), with: .color(red))
            case 5: // 神像剪影
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.22, y: c.y - r * 0.82, width: r * 0.44, height: r * 0.44)), with: .color(gold))
                var robe = Path()
                robe.move(to: CGPoint(x: c.x - r * 0.55, y: c.y + r * 0.78))
                robe.addLine(to: CGPoint(x: c.x - r * 0.28, y: c.y - r * 0.30))
                robe.addLine(to: CGPoint(x: c.x + r * 0.28, y: c.y - r * 0.30))
                robe.addLine(to: CGPoint(x: c.x + r * 0.55, y: c.y + r * 0.78))
                robe.closeSubpath()
                ctx.fill(robe, with: .color(red.opacity(0.88)))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.42, y: c.y - r * 0.95, width: r * 0.84, height: r * 0.84)), with: .color(gold.opacity(0.7)), lineWidth: 2)
            case 6: // 珠串
                for k in 0..<14 {
                    let a = Double(k) * Double.pi * 2 / 14
                    let p = CGPoint(x: c.x + cos(a) * r * 0.58, y: c.y + sin(a) * r * 0.58)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.13, y: p.y - r * 0.13, width: r * 0.26, height: r * 0.26)),
                             with: .color(k % 3 == 0 ? red : ink))
                }
                line(CGPoint(x: c.x, y: c.y + r * 0.66), CGPoint(x: c.x, y: c.y + r * 0.92), red, 3)
            case 7: // 水晶
                var cry = Path()
                cry.move(to: CGPoint(x: c.x, y: c.y - r * 0.85))
                cry.addLine(to: CGPoint(x: c.x + r * 0.45, y: c.y - r * 0.2))
                cry.addLine(to: CGPoint(x: c.x + r * 0.3, y: c.y + r * 0.78))
                cry.addLine(to: CGPoint(x: c.x - r * 0.3, y: c.y + r * 0.78))
                cry.addLine(to: CGPoint(x: c.x - r * 0.45, y: c.y - r * 0.2))
                cry.closeSubpath()
                ctx.fill(cry, with: .color(Color(red: 0.62, green: 0.45, blue: 0.85).opacity(0.75)))
                ctx.stroke(cry, with: .color(ink), lineWidth: 2)
                line(CGPoint(x: c.x, y: c.y - r * 0.85), CGPoint(x: c.x, y: c.y + r * 0.78), Color.white.opacity(0.8), 2)
            case 8: // 铃钵
                var bell = Path()
                bell.move(to: CGPoint(x: c.x - r * 0.5, y: c.y + r * 0.45))
                bell.addQuadCurve(to: CGPoint(x: c.x + r * 0.5, y: c.y + r * 0.45), control: CGPoint(x: c.x, y: c.y - r * 0.95))
                bell.closeSubpath()
                ctx.fill(bell, with: .color(gold))
                ctx.stroke(bell, with: .color(ink), lineWidth: 2)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.12, y: c.y + r * 0.5, width: r * 0.24, height: r * 0.24)), with: .color(red))
            case 9: // 印牌
                ctx.fill(Path(CGRect(x: c.x - r * 0.48, y: c.y - r * 0.62, width: r * 0.96, height: r * 1.24)), with: .color(red))
                ctx.stroke(Path(CGRect(x: c.x - r * 0.36, y: c.y - r * 0.50, width: r * 0.72, height: r * 1.0)), with: .color(Color.white.opacity(0.85)), lineWidth: 2)
                ctx.draw(Text(String(item.name.prefix(1))).font(.system(size: r * 0.72, weight: .bold)).foregroundColor(.white), at: c)
            case 10: // 花木
                line(CGPoint(x: c.x, y: c.y + r * 0.8), CGPoint(x: c.x, y: c.y - r * 0.1), ink, 4)
                for k in 0..<6 {
                    let a = Double(k) * Double.pi * 2 / 6
                    let p = CGPoint(x: c.x + cos(a) * r * 0.34, y: c.y - r * 0.38 + sin(a) * r * 0.34)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.20, y: p.y - r * 0.20, width: r * 0.40, height: r * 0.40)), with: .color(red.opacity(0.85)))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.14, y: c.y - r * 0.52, width: r * 0.28, height: r * 0.28)), with: .color(gold))
            case 11: // 瑞兽
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.58, y: c.y - r * 0.28, width: r * 1.16, height: r * 0.72)), with: .color(gold))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x + r * 0.28, y: c.y - r * 0.72, width: r * 0.52, height: r * 0.52)), with: .color(gold))
                line(CGPoint(x: c.x + r * 0.45, y: c.y - r * 0.72), CGPoint(x: c.x + r * 0.62, y: c.y - r * 0.98), red, 4)
                for dx in [-0.4, -0.12, 0.2, 0.45] {
                    line(CGPoint(x: c.x + r * dx, y: c.y + r * 0.38), CGPoint(x: c.x + r * dx, y: c.y + r * 0.78), ink, 4)
                }
                ctx.fill(Path(ellipseIn: CGRect(x: c.x + r * 0.52, y: c.y - r * 0.58, width: r * 0.12, height: r * 0.12)), with: .color(ink))
            case 12: // 画贴
                ctx.fill(Path(CGRect(x: c.x - r * 0.55, y: c.y - r * 0.72, width: r * 1.1, height: r * 1.44)), with: .color(Color(red: 0.98, green: 0.90, blue: 0.66)))
                ctx.stroke(Path(CGRect(x: c.x - r * 0.55, y: c.y - r * 0.72, width: r * 1.1, height: r * 1.44)), with: .color(red), lineWidth: 3)
                ctx.draw(Text(String(item.name.prefix(1))).font(.system(size: r * 0.8, weight: .bold)).foregroundColor(red), at: c)
            case 13: // 炉灯
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r * 0.52, y: c.y + r * 0.05, width: r * 1.04, height: r * 0.62)), with: .color(gold))
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.52, y: c.y + r * 0.05, width: r * 1.04, height: r * 0.62)), with: .color(ink), lineWidth: 2)
                var flame = Path()
                flame.move(to: CGPoint(x: c.x, y: c.y - r * 0.85))
                flame.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r * 0.05), control: CGPoint(x: c.x + r * 0.34, y: c.y - r * 0.35))
                flame.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r * 0.85), control: CGPoint(x: c.x - r * 0.34, y: c.y - r * 0.35))
                ctx.fill(flame, with: .color(red.opacity(0.9)))
            case 14: // 罗盘尺
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.68, y: c.y - r * 0.68, width: r * 1.36, height: r * 1.36)), with: .color(ink), lineWidth: 3)
                for k in 0..<12 {
                    let a = Double(k) * Double.pi / 6
                    line(CGPoint(x: c.x + cos(a) * r * 0.52, y: c.y + sin(a) * r * 0.52),
                         CGPoint(x: c.x + cos(a) * r * 0.68, y: c.y + sin(a) * r * 0.68), red, 2)
                }
                line(CGPoint(x: c.x, y: c.y), CGPoint(x: c.x, y: c.y - r * 0.48), red, 4)
                line(CGPoint(x: c.x, y: c.y), CGPoint(x: c.x, y: c.y + r * 0.48), ink, 4)
            case 15: // 结绳挂件
                line(CGPoint(x: c.x, y: c.y - r * 0.9), CGPoint(x: c.x, y: c.y - r * 0.25), red, 3)
                ctx.stroke(Path(CGRect(x: c.x - r * 0.34, y: c.y - r * 0.28, width: r * 0.68, height: r * 0.68)), with: .color(red), lineWidth: 4)
                for dx in [-0.22, 0.0, 0.22] {
                    line(CGPoint(x: c.x + r * dx, y: c.y + r * 0.4), CGPoint(x: c.x + r * dx * 1.4, y: c.y + r * 0.9), red, 3)
                }
            default: // 通用纹章
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r * 0.58, y: c.y - r * 0.58, width: r * 1.16, height: r * 1.16)), with: .color(ink), lineWidth: 3)
                for k in 0..<8 {
                    let a = Double(k) * Double.pi / 4 + rng.double(0, 0.4)
                    line(CGPoint(x: c.x + cos(a) * r * 0.25, y: c.y + sin(a) * r * 0.25),
                         CGPoint(x: c.x + cos(a) * r * 0.55, y: c.y + sin(a) * r * 0.55), red, 3)
                }
                ctx.draw(Text(String(item.name.prefix(1))).font(.system(size: r * 0.62, weight: .bold)).foregroundColor(ink), at: c)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.95, green: 0.72, blue: 0.20).opacity(0.55), radius: 6)
    }
}

struct FaQiView: View {
    @State var searchText = ""
    @State var selectedCategory = "全部"
    var shown: [FaQiItem] {
        faQiItems.filter { item in
            (selectedCategory == "全部" || item.category == selectedCategory)
                && (searchText.isEmpty || item.name.contains(searchText) || item.category.contains(searchText) || item.use.contains(searchText))
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    Text("神用法器大全（共\(faQiItems.count)种）").font(.title3.bold()).foregroundColor(.yellow)
                    Text("每种有样子示意图、用途、摆哪里、朝向禁忌、开光说法、保养和解析白话。传统文化参考，不保证灵验，别花大钱买贵重法器。")
                        .font(.subheadline).foregroundColor(.gray)
                    TextField("搜索法器，例如：桃木剑、貔貅、文昌", text: $searchText)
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
                                    FaQiArt(item: item, size: 72)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(item.name).font(.headline).foregroundColor(.yellow)
                                        Text("\(item.category) · \(item.use)").font(.subheadline).foregroundColor(.gray)
                                    }
                                    Spacer()
                                    Text("看详情").font(.footnote).foregroundColor(.orange)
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
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Card {
                    HStack { Spacer(); FaQiArt(item: item, size: 190); Spacer() }
                    Text(item.name).font(.title2.bold()).foregroundColor(.yellow)
                    Text("\(item.category) · \(item.use)").font(.subheadline).foregroundColor(.gray)
                    Text("样子为程序按器形画的示意图，每种不同，不是实物照片。").font(.footnote).foregroundColor(.gray)
                }
                Card {
                    Text("用途").font(.headline).foregroundColor(.yellow)
                    Text("传统说法：\(item.use)。").font(.subheadline)
                    Text("摆哪里和朝向").font(.headline).foregroundColor(.yellow)
                    Text(faQiPlace(item)).font(.subheadline)
                    Text("禁忌").font(.headline).foregroundColor(.yellow)
                    Text(faQiTaboo(item)).font(.subheadline)
                    Text("开光说法").font(.headline).foregroundColor(.yellow)
                    Text(faQiKaiguang(item)).font(.subheadline)
                    Text("保养").font(.headline).foregroundColor(.yellow)
                    Text(faQiBaoyang(item)).font(.subheadline)
                    Text("解析白话").font(.headline).foregroundColor(.yellow)
                    Text(faQiExplain(item)).font(.subheadline)
                }
                Card {
                    SectionsView(name: item.name, category: item.category,
                                 mantra: "平安顺遂正气护身吉祥如意")
                }
                Text(disclaimerText).font(.footnote).foregroundColor(.gray)
            }.padding(16)
        }
        .background(WoodBackground().ignoresSafeArea())
        .navigationTitle(item.name)
    }
}

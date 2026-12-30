# 淑楠点位

淑楠点位 iOS App（版本1.11/构建13）：黄金/白银每日点位分析可切换（选择记住），桌面与标题左上角均显示「淑楠点位」。每天打开点「更新点位」，联网拉取点位（中转主源>Pages兜底>raw兜底）并画线标记；切换栏下面两个按钮选算法并记住，黄金白银都一样：网络版是楠宝算（黄金拉中转最新期，白银拉服务端 `levels-silver.json` 或黄金点位包内嵌 silverIssues，未上线明示未上线），本地版是自动算（本机按三源日线昨日高低收枢轴自动计算并明示）。K线三源自动切：金十主源、法布第一备用（K线延迟约10-20分钟）、东财第二备用（当日1分钟聚合、无买卖价），黄金XAUUSD/白银XAGUSD独立取数，北京时间桶对齐、缺根自动补，当前源顶部标明。打开自动查更新清单 `gold-levels-update.json`（gh-proxy/raw/workers 三地址取最新），有新版自动弹下载，设置/历史点位覆盖装保留。日历与全部历史点位默认折叠，点标题展开/收起并记住。

- 包名 com.li.goldlevels，显示名「淑楠点位」，中文名请用全能签安装，不要用 SideStore。
- 点位源：https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/levels.json
- 仓库需公开：手机无登录拉取点位，代码与点位不含任何账号/密码。

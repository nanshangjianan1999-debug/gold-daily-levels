# 黄金每日点位

淑楠黄金每日点位 iOS App（版本1.1/构建3）。每天打开点「更新点位」，联网拉取点位（中转主源>Pages兜底>raw兜底）并画线标记；K线三源自动切：金十主源、法布第一备用（K线延迟约10-20分钟）、东财第二备用（当日1分钟聚合、无买卖价），北京时间桶对齐、缺根自动补，当前源顶部标明。打开自动查更新清单 `gold-levels-update.json`（gh-proxy/raw/workers 三地址取最新），有新版自动弹下载，设置/历史点位覆盖装保留。

- 包名 com.li.goldlevels，显示名「淑楠黄金每日点位」，中文名请用全能签安装，不要用 SideStore。
- 点位源：https://raw.githubusercontent.com/nanshangjianan1999-debug/gold-daily-levels/main/levels.json
- 仓库需公开：手机无登录拉取点位，代码与点位不含任何账号/密码。

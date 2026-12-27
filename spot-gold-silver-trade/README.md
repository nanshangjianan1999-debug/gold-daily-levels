# 现货金银交易

现货黄金/白银模拟纸面交易 iOS App。打开自动拉取中转 `trade.json`，每 15 秒自动刷新（也可下拉刷新），不用点更新。

- 显示：账户余额/净值（固定本金 20000 美元，不追加）、每日盈利与目标 5000 美元进度、黄金/白银现货价、持仓每笔方向/手数/入场/止损/止盈一二三、交易日志、休市/开市状态、最后更新时间。
- 拉不到显示本地缓存和错误原因，不编数；红涨绿跌，中文界面。
- 数据源：https://gold-levels.shunan.workers.dev/trade.json （无登录只读拉取，源码不含任何密钥）
- 包名 com.li.spottrading，显示名「淑楠现货金银交易」，构建 3。中文名请用全能签安装，不要用 SideStore。
- 模拟纸面交易，不接真实券商、不下真单；每日 5000 为目标，不保证必达。
- 打包：与黄金每日点位同仓，根 .circleci/config.yml 第二个 job spot-trade-unsigned-ipa 构建本子目录（硬校验包名/构建号/中转地址），出未签名 IPA SpotGoldSilverTrade-unsigned.ipa。

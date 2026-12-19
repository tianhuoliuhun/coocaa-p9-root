#!/system/bin/sh
# P9 系统应用断网（iptables/ip6tables 按 UID DROP）。
# 用法（需 root）：sh /data/local/tmp/p9_netblock.sh
# 重启后规则丢失，重新执行本脚本即可。
#
# 断网名单（独立 UID 的广告/遥测/预装应用）：
#   10022 com.coocaa.sysreport      遥测上报
#   10030 com.coocaa.mitee.tv       儿童频道
#   10032 com.coocaa.app_browser    预装浏览器
#   10034 com.tianci.user           用户服务
#   10036 com.coocaa.messageprovider 推广弹窗
#   10038 com.coocaa.sky.ccapi      酷开 API
#   10040 com.coocaa.os.ccosservice 酷开云服务
#   10041/10042/10044 三个预装主题包
#
# 切勿加入：
#   uid 1000 (android.uid.system)：movieplatform 与 system_server/NTP 共用，断它=断全网
#   蓝牙(1002)、投影插件、输入法、B站/当贝桌面等你在用的应用
UIDS="10022 10030 10032 10034 10036 10038 10040 10041 10042 10044"
for uid in $UIDS; do
  iptables -t mangle -C OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null || \
    iptables -t mangle -I OUTPUT 1 -m owner --uid-owner "$uid" -j DROP
  ip6tables -t mangle -C OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null || \
    ip6tables -t mangle -I OUTPUT 1 -m owner --uid-owner "$uid" -j DROP
done
echo "netblock applied: $UIDS"

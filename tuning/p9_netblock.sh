#!/system/bin/sh
# P9 系统应用断网（iptables/ip6tables 按包名动态查 UID DROP）。
# 用法（需 root）：sh /data/local/tmp/p9_netblock.sh
# 重启后规则丢失，重新执行本脚本即可。
#
# 安全保护：仅对 UID >= 10000 的独立应用生效，自动跳过 uid 1000 (system) / 1002 (bluetooth) 等系统 UID。
PKGS="
com.coocaa.sysreport
com.coocaa.mitee.tv
com.coocaa.app_browser
com.tianci.user
com.coocaa.messageprovider
com.coocaa.sky.ccapi
com.coocaa.os.ccosservice
com.coocaa.theme_package_ccos_nine
com.coocaa.theme_package_starry_night
com.coocaa.theme_world_cup
"

PLIST=/data/system/packages.list
if [ ! -r "$PLIST" ]; then
  echo "error: cannot read $PLIST (need root)" >&2
  exit 1
fi

applied=""
for pkg in $PKGS; do
  uid=$(awk -v p="$pkg" '$1 == p {print $2; exit}' "$PLIST")
  [ -z "$uid" ] && continue
  # Never block system/shared privileged UIDs (e.g. 1000 android.uid.system, 1002 bluetooth)
  if [ "$uid" -lt 10000 ] 2>/dev/null; then
    echo "skip system uid=$uid ($pkg)"
    continue
  fi
  iptables -t mangle -C OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null || \
    iptables -t mangle -I OUTPUT 1 -m owner --uid-owner "$uid" -j DROP
  ip6tables -t mangle -C OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null || \
    ip6tables -t mangle -I OUTPUT 1 -m owner --uid-owner "$uid" -j DROP
  applied="$applied $pkg($uid)"
done
echo "netblock applied:$applied"

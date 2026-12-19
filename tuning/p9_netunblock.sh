#!/system/bin/sh
# 恢复 p9_netblock.sh 断网的所有应用联网（按包名动态查 UID）。
# 用法（需 root）：sh /data/local/tmp/p9_netunblock.sh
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

for pkg in $PKGS; do
  uid=$(awk -v p="$pkg" '$1 == p {print $2; exit}' "$PLIST")
  [ -z "$uid" ] && continue
  [ "$uid" -lt 10000 ] 2>/dev/null && continue
  while iptables -t mangle -D OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null; do :; done
  while ip6tables -t mangle -D OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null; do :; done
done
echo "netblock removed"

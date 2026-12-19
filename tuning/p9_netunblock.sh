#!/system/bin/sh
# 恢复 p9_netblock.sh 断网的所有应用联网。
# 用法（需 root）：sh /data/local/tmp/p9_netunblock.sh
UIDS="10022 10030 10032 10034 10036 10038 10040 10041 10042 10044"
for uid in $UIDS; do
  while iptables -t mangle -D OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null; do :; done
  while ip6tables -t mangle -D OUTPUT -m owner --uid-owner "$uid" -j DROP 2>/dev/null; do :; done
done
echo "netblock removed"

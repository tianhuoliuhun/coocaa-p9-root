#!/system/bin/sh
# 把 hosts.p9block（广告+官方桌面内容全拦）写入 /system/etc/hosts。
# 原文件先备份到 /data/local/tmp/hosts.bak。需 root。
# 回滚：cp /data/local/tmp/hosts.bak /system/etc/hosts
set -e
mount -o rw,remount / 2>/dev/null || true
[ -f /data/local/tmp/hosts.bak ] || cp /system/etc/hosts /data/local/tmp/hosts.bak
cp /data/local/tmp/hosts.p9block /system/etc/hosts
chmod 644 /system/etc/hosts
chcon u:object_r:system_file:s0 /system/etc/hosts 2>/dev/null || true
echo "hosts applied. rollback: cp /data/local/tmp/hosts.bak /system/etc/hosts"

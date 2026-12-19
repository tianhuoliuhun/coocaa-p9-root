#!/system/bin/sh
# p9_apply_all.sh - 酷开 P9 重启后一键应用全部运行时调优（需 root）。
# 用法：
#   su -c 'sh /data/local/tmp/p9_apply_all.sh'           # 蓝牙/音频 nice -12 + oom -800 + swappiness=60 + 动态 UID 断网
#   su -c 'sh /data/local/tmp/p9_apply_all.sh --perf'    # 额外将 CPU 锁到 performance（1.5 GHz）
DIR=$(cd "$(dirname "$0")" && pwd)

if [ -f "$DIR/p9tune.sh" ]; then
  sh "$DIR/p9tune.sh" --once
else
  echo "skip p9tune.sh (not found in $DIR)"
fi

if [ -f "$DIR/p9_netblock.sh" ]; then
  sh "$DIR/p9_netblock.sh"
else
  echo "skip p9_netblock.sh (not found in $DIR)"
fi

if [ "$1" = "--perf" ]; then
  for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    [ -w "$c" ] && echo performance > "$c"
  done
  echo "cpu governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null)"
fi

echo "done. swappiness=$(cat /proc/sys/vm/swappiness 2>/dev/null)"

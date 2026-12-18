#!/system/bin/sh
# p9tune.sh - Coocaa P9 boot tuning (installed by p9-root, 2026-12-18).
# Started by /vendor/etc/init/p9tune.rc as root:
#   - nice -12: com.android.bluetooth, audioserver
#   - oom_score_adj -800: com.android.bluetooth
#   - vm.swappiness = 60
# Re-applies when either process restarts.
# NOTE: toybox `renice -n X` is a POSIX *increment*, so we compute the delta
#       from the process's current nice value to get an absolute -12.
LOG=/data/local/tmp/p9tune.log

set_nice_abs() {
    # $1 = pid, $2 = target nice
    cur=$(awk '{print $19}' /proc/$1/stat 2>/dev/null)
    [ -z "$cur" ] && return 0
    delta=$(( $2 - cur ))
    [ "$delta" -ne 0 ] && renice -n $delta -p $1 >/dev/null 2>&1
}

apply() {
    bt=$(pidof com.android.bluetooth 2>/dev/null)
    au=$(pidof audioserver 2>/dev/null)
    if [ -n "$bt" ]; then
        set_nice_abs $bt -12
        echo -800 > /proc/$bt/oom_score_adj 2>/dev/null
    fi
    if [ -n "$au" ]; then
        set_nice_abs $au -12
    fi
    echo 60 > /proc/sys/vm/swappiness 2>/dev/null
    echo "$(date '+%Y-%m-%d %H:%M:%S') bt=$bt au=$au swappiness=$(cat /proc/sys/vm/swappiness 2>/dev/null)" >> $LOG
}

if [ "$1" = "--once" ]; then
    apply
    exit 0
fi

# Wait up to 90s for both processes to appear at boot.
i=0
while [ $i -lt 90 ]; do
    [ -n "$(pidof com.android.bluetooth)" ] && [ -n "$(pidof audioserver)" ] && break
    sleep 1
    i=$((i+1))
done

last=""
while true; do
    bt=$(pidof com.android.bluetooth 2>/dev/null)
    au=$(pidof audioserver 2>/dev/null)
    cur="$bt|$au"
    if [ "$cur" != "$last" ] && { [ -n "$bt" ] || [ -n "$au" ]; }; then
        apply
        last="$cur"
    fi
    # keep swappiness at 60
    [ "$(cat /proc/sys/vm/swappiness 2>/dev/null)" = "60" ] || echo 60 > /proc/sys/vm/swappiness 2>/dev/null
    sleep 10
done

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
p9-root 的 JDWP 桥。

让 uid=1000 (system) 的 com.cvte.tv.api.impl（DEBUGGABLE）通过断点注入执行
/data/local/tmp/p9root_outer.sh；那个脚本以 system 身份调用
/data/local/tmp/rootsock 连接 /dev/socket/rootdaemon，从而以 root 执行命令。

com.cvte.tv.api.impl 是常驻应用，但被注入/广播后偶尔会被系统重新拉起（换 PID），
刚重启后的 JDWP 可能短暂拒绝握手（closed）。所以这里每次重新 pidof，并自动重试。
"""

from __future__ import annotations

import argparse
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import root_via_jdwp as R  # noqa: E402

BRIDGE_PKG = "com.cvte.tv.api.impl"
BREAK_ON = "android.os.Handler#dispatchMessage"
TRIGGER_ACTION = "cvte.at.FactoryKey"
REMOTE_SCRIPT = "/data/local/tmp/p9root_outer.sh"
RETRIES = 3


def main() -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    except Exception:  # noqa: BLE001
        pass

    ap = argparse.ArgumentParser(description="P9 root JDWP bridge")
    ap.add_argument("--serial", required=True, help="adb serial, e.g. <projector-ip>:5555")
    ap.add_argument("--remote-script", default=REMOTE_SCRIPT)
    ap.add_argument("--timeout", type=float, default=15.0)
    ap.add_argument("-v", "--verbose", action="store_true")
    a = ap.parse_args()

    adb = R.Adb(a.serial)
    last = None

    for attempt in range(1, RETRIES + 1):
        pids = adb.shell("pidof %s" % BRIDGE_PKG).strip().split()
        if not pids:
            last = "no pid"
            if a.verbose:
                print("[p9-root] 第 %d 次：%s 没有在运行，等 2 秒重试" % (attempt, BRIDGE_PKG),
                      file=sys.stderr)
            time.sleep(2.0)
            continue
        pid = pids[0]
        if a.verbose:
            print("[p9-root] 第 %d 次：bridge pid=%s" % (attempt, pid), file=sys.stderr)

        port = R._free_port()
        r = adb.run("forward", "tcp:%d" % port, "jdwp:%s" % pid)
        if r.returncode != 0:
            last = "adb forward failed: %s" % (r.stderr or r.stdout)
            time.sleep(1.5)
            continue

        trigger = "adb -s %s shell am broadcast -a %s -p %s" % (
            a.serial, TRIGGER_ACTION, BRIDGE_PKG)
        try:
            R.jdwp_exec_breakpoint(
                "127.0.0.1", port, "sh %s" % a.remote_script,
                BREAK_ON, trigger, timeout=a.timeout, verbose=a.verbose)
            return 0
        except Exception as e:  # noqa: BLE001
            last = repr(e)
            if a.verbose:
                print("[p9-root] 第 %d 次注入失败：%s" % (attempt, last), file=sys.stderr)
        finally:
            try:
                adb.run("forward", "--remove", "tcp:%d" % port, timeout=15)
            except Exception:  # noqa: BLE001
                pass

        if attempt < RETRIES:
            time.sleep(2.0)

    print("[p9-root] JDWP 注入失败（已重试 %d 次）：%s" % (RETRIES, last), file=sys.stderr)
    return 4


if __name__ == "__main__":
    sys.exit(main())

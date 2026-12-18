# 给其他 AI / 自动化脚本的 root 使用说明（Hand‑off）

> 适用于已经按 [permanent-root.md](permanent-root.md) 做好永久 root 的酷开 P9。
> 把下面灰色代码块整段复制给另一个 AI（或写进它的 `AGENTS.md`）即可。

```text
你在操作一台酷开 P9 投影仪（MediaTek MT5862 / Android 9 / armv7 / 内核 4.9.118），它已经有【永久 root】。

1) 连接设备（ADB）
   adb connect <投影仪IP>:5555
   adb -s <投影仪IP>:5555 shell getprop ro.product.model   # 应为 Projector
   如果不知道 IP：在电脑上运行 adb mdns services，找 _adb._tcp 那一条；或 adb devices 看已连接的条目。

2) 以 root 执行命令
   adb -s <投影仪IP>:5555 shell "su -c 'id'"
   期望输出：uid=0(root) gid=0(root) groups=0(root) context=u:r:rootdaemon:s0

   例：
   adb -s <投影仪IP>:5555 shell "su -c 'getprop ro.build.display.id'"
   adb -s <投影仪IP>:5555 shell "su -c 'ls -l /data/local/tmp'"

   多行 / 复杂命令：先在电脑上写成 .sh，adb push 到 /data/local/tmp/xxx.sh，
   然后 adb shell "su -c 'sh /data/local/tmp/xxx.sh'"。
   （Windows PowerShell 里请用单引号包住带 $(...) 的整段命令，避免被 PowerShell 先展开。）

说明与注意事项：
- 这是永久的 root，重启后仍可用。不是 Magisk：没有授权弹窗、没有模块管理；root 命令运行在
  u:r:rootdaemon:s0 上下文（SELinux 是 Permissive）。
- /vendor/bin/su 是包装器，它连接 /dev/socket/rootdaemon（init 把 socket 设成了 0666）。
  所以本机任何 uid 都能用，不只是 adb shell。请只在可信设备上使用。
- 如果 su 不可用或找不到：
  * Windows 电脑上有临时 root 工具：D:\HM\tools\p9-root\p9-root.ps1 "命令"
    或者 https://github.com/tianhuoliuhun/coocaa-p9-root 里的 p9-root.ps1（需要 adb + Python + capstone）。
  * 也可以在 adb shell 里用 /vendor/bin/p9rootsock "命令"（直连 rootdaemon 的备用客户端）。
- /vendor 平时是只读的；需要写 /vendor（比如改 init rc）时先：su -c 'mount -o rw,remount /vendor'，改完谨慎。
- 不要禁用 com.tianci.movieplatform 整包（酷开开机桌面依赖），可单独禁用其 DialogBoxService / LaboratoryApiService 减负，但切勿按 uid=1000 对其断网（与 system 共用 UID）；不要随意改 /vendor/etc/init。
- 蓝牙为 USB 模块（sys.usb.bluetooth=1），不支持硬件 A2DP Offload（A2dpOffloadEnabled: false），无需尝试开启。
- adb 网络调试端口是明文 5555，请在可信局域网使用。
```

## 相关细节

- `su` 的退出码：rootdaemon 回包末尾有 `result <waitStatus> <exitCode>`，
  `/vendor/bin/su` 会把它剥掉并以 `<exitCode>` 返回。`su -c "exit 7"` 的退出码为 7。
- 实现位置：`/vendor/bin/su`（源码 [../permanent/su.c](../permanent/su.c)）、
  `/vendor/bin/p9rootsock`、修改过的 `/vendor/etc/init/hw/init.root_shell_tool.rc`
  （`socket rootdaemon stream 666 system system`）。
- 还原：见 [permanent-root.md](permanent-root.md) 的「回滚」一节。

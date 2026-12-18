# AI 咒语（可直接复制）

> 用法：把对应代码块**整段复制**给 AI 助手即可（GitHub 代码块右上角有 Copy 按钮）。
> `<投影仪IP>` 换成实际地址：在电脑上 `adb devices` 查看，或用 `adb mdns services` 找 `_adb._tcp`。
>
> - 还没部署永久 root、只想临时执行 root 命令 → 用 **咒语 1（临时 root）**
> - 已部署永久 root（`/vendor/bin/su`）→ 用 **咒语 2（永久 root）**
>
> 永久 root 的安装与回滚步骤见 [docs/permanent-root.md](docs/permanent-root.md)。

---

## 咒语 1 · 临时 root（Windows `p9-root.ps1`，不改系统分区）

```text
你在 Windows 电脑上帮我用【临时 root】操作酷开 P9 投影仪（MediaTek MT5862 / Android 9 / armv7 / 内核 4.9.118）。
工具在 D:\HM\tools\p9-root\ ；仓库 https://github.com/tianhuoliuhun/coocaa-p9-root

1) 连接设备
   adb connect <投影仪IP>:5555
   adb -s <投影仪IP>:5555 shell getprop ro.product.model     # 应为 Projector
   （不知道 IP：adb mdns services 找 _adb._tcp；或 adb devices 看已连接条目）

2) 以临时 root 执行命令（在 D:\HM\tools\p9-root 目录运行）
   .\p9-root.ps1 -Serial <投影仪IP>:5555 "id"
   期望输出：uid=0(root) gid=0(root) groups=0(root) context=u:r:rootdaemon:s0

   执行别的命令：
   .\p9-root.ps1 -Serial <投影仪IP>:5555 "命令字符串"

原理：adb → JDWP 断点注入 uid=1000 的 com.cvte.tv.api.impl → 连接 /dev/socket/rootdaemon → uid=0。

说明与注意事项：
- 依赖 Windows + PowerShell、adb 在 PATH、Python 3 且 pip install capstone。
- 这是临时 root：不写系统分区，重启后失效、需重新跑一次；若 JDWP 报 closed / 超时，脚本会自动重试（最多 3 次）。
- 不要禁用 com.tianci.movieplatform 整包（酷开开机桌面依赖），可单独禁用其 DialogBoxService / LaboratoryApiService 减负，但切勿按 uid=1000 对其断网（与 system 共用 UID）；不要随意改 /vendor/etc/init。
- 蓝牙为 USB 模块（sys.usb.bluetooth=1），不支持硬件 A2DP Offload（A2dpOffloadEnabled: false），无需尝试开启。
- adb 网络调试口是明文 5555，请在可信局域网使用。
```

---

## 咒语 2 · 永久 root（已部署 `/vendor/bin/su`，重启后仍可用）

```text
你在操作一台酷开 P9 投影仪（MediaTek MT5862 / Android 9 / armv7 / 内核 4.9.118），它已经有【永久 root】。

1) 连接设备
   adb connect <投影仪IP>:5555
   adb -s <投影仪IP>:5555 shell getprop ro.product.model     # 应为 Projector
   （不知道 IP：adb mdns services 找 _adb._tcp；或 adb devices 看已连接条目）

2) 以 root 执行命令
   adb -s <投影仪IP>:5555 shell "su -c 'id'"
   期望输出：uid=0(root) gid=0(root) groups=0(root) context=u:r:rootdaemon:s0

   例：
   adb -s <投影仪IP>:5555 shell "su -c 'getprop ro.build.display.id'"
   adb -s <投影仪IP>:5555 shell "su -c 'ls -l /data/local/tmp'"

   多行 / 复杂命令：把命令写成 .sh 文件 → adb push 到 /data/local/tmp/xxx.sh
   → adb shell "su -c 'sh /data/local/tmp/xxx.sh'"
   （Windows PowerShell 里请用单引号包住带 $(...) 的整段命令，避免被 PowerShell 先展开。）

说明与注意事项：
- 这是永久的 root，重启后仍可用。不是 Magisk：没有授权弹窗、没有模块管理；
  root 命令运行在 u:r:rootdaemon:s0 上下文（SELinux 是 Permissive）。
- /vendor/bin/su 是包装器，连接 /dev/socket/rootdaemon（init 把 socket 设成 0666）。
  本机任何 uid 都能用，不只是 adb shell。
- 如果 su 不可用：用电脑上的 D:\HM\tools\p9-root\p9-root.ps1 "命令"（临时 root），
  或 adb shell '/vendor/bin/p9rootsock "命令"'（直连 rootdaemon 的备用客户端）。
- /vendor 平时只读；要写先：su -c 'mount -o rw,remount /vendor'。
- 不要禁用 com.tianci.movieplatform 整包（酷开开机桌面依赖），可单独禁用其 DialogBoxService / LaboratoryApiService 减负，但切勿按 uid=1000 对其断网（与 system 共用 UID）；不要随意改 /vendor/etc/init。
- 蓝牙为 USB 模块（sys.usb.bluetooth=1），不支持硬件 A2DP Offload（A2dpOffloadEnabled: false），无需尝试开启。
- adb 网络调试口是明文 5555，请在可信局域网使用。
```

---

相关文档：[docs/ai-handoff.md](docs/ai-handoff.md)（永久 root 交接说明）、
[docs/permanent-root.md](docs/permanent-root.md)（永久 root 安装与回滚）、
[docs/enable-adb.md](docs/enable-adb.md)（怎么开 ADB）、仓库根 [AGENTS.md](AGENTS.md)。

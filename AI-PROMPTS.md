# AI 咒语（可直接复制）

> 用法：把对应代码块**整段复制**给 AI 助手即可（GitHub 代码块右上角有 Copy 按钮）。
> `<投影仪IP>` 换成实际地址：在电脑上 `adb devices` 查看，或用 `adb mdns services` 找 `_adb._tcp`。
>
> 已有永久 root 的 P9 最常用的是 **咒语 1**；还没 root 用 **咒语 2**；
> 用临时 root 装永久 root 用 **咒语 3**；想还原用 **咒语 4**。

---

## 咒语 1 · 日常以 root 操作投影仪（已部署永久 root，最常用）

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

## 咒语 2 · 还没有 root：用 p9-root 拿临时 root（Windows）

```text
你在 Windows 电脑上帮我给酷开 P9 投影仪（MediaTek MT5862 / Android 9 / armv7）拿临时 root。
工具在 D:\HM\tools\p9-root\ ；仓库 https://github.com/tianhuoliuhun/coocaa-p9-root

步骤：
1. 确认投影仪已唤醒、ADB 打开：adb connect <投影仪IP>:5555 ; adb devices
   不知道 IP 时：adb mdns services 找 _adb._tcp
2. 在 D:\HM\tools\p9-root 里运行：
   .\p9-root.ps1 -Serial <投影仪IP>:5555 "id"
   期望：uid=0(root) ... context=u:r:rootdaemon:s0
3. 要执行别的 root 命令：
   .\p9-root.ps1 -Serial <投影仪IP>:5555 "命令字符串"

原理：adb → JDWP 断点注入 uid=1000 的 com.cvte.tv.api.impl → 连接 /dev/socket/rootdaemon → uid=0。

注意事项：
- 依赖 Windows + PowerShell、adb 在 PATH、Python 3 且 pip install capstone。
- 这是临时 root：不写系统分区，每次 adb 在线时跑一次；重启后需要重跑。
- 若 JDWP 报 closed / 超时，重试即可（脚本自动重试 3 次）。
- 该机已有永久 su 时，直接 adb shell "su -c 'id'" 就行，不必跑 p9-root.ps1。
```

---

## 咒语 3 · 从临时 root 安装永久 root（改 init rc + /vendor/bin/su）

```text
你的目标：给酷开 P9 投影仪（MediaTek MT5862 / Android 9 / armv7）安装【永久 root】
（重启后仍可用），不装 Magisk、不需要 TWRP。

原理：/vendor/etc/init/hw/init.root_shell_tool.rc 里 rootdaemon 的 socket 权限为
"600 system system"，改成 "666 system system" 后重启，普通 adb shell 也能连这个 uid=0 的服务；
再在 /vendor/bin/su 放一个 C 包装（源码 permanent/su.c，仓库带编译好的 permanent/su）。

前置：已经能用 p9-root.ps1 拿临时 root（.\p9-root.ps1 "id" 成功）。
所有命令都在仓库根目录（https://github.com/tianhuoliuhun/coocaa-p9-root）执行。

0) 备份原 rc：
   adb shell "cp /vendor/etc/init/hw/init.root_shell_tool.rc /data/local/tmp/init.root_shell_tool.rc.orig"
1) 推文件：
   adb push permanent/su /data/local/tmp/su_new
   adb push rootsock /data/local/tmp/rootsock
2) 用临时 root 写入（改一行 rc + 放两个二进制）：
   .\p9-root.ps1 "mount -o rw,remount /vendor; cp /data/local/tmp/su_new /vendor/bin/su; cp /data/local/tmp/rootsock /vendor/bin/p9rootsock; chown 0:0 /vendor/bin/su /vendor/bin/p9rootsock; chmod 755 /vendor/bin/su /vendor/bin/p9rootsock; sed -i 's/socket rootdaemon stream 600 system system/socket rootdaemon stream 666 system system/' /vendor/etc/init/hw/init.root_shell_tool.rc; sync"
3) 重启并验证：
   adb reboot
   adb shell "su -c id"        # → uid=0(root) ... context=u:r:rootdaemon:s0
   adb shell "su -c 'exit 7'"; echo $?   # → 7

警告：socket 666 后本机任意 App 可调用 rootdaemon。回滚见 咒语 4 / docs/permanent-root.md。
```

---

## 咒语 4 · 回滚永久 root（恢复原厂 socket 权限）

```text
请把酷开 P9 投影仪（MediaTek MT5862 / Android 9）的永久 root 还原，恢复原厂状态：
1) 如果 su 还能用：
   adb shell "su -c 'mount -o rw,remount /vendor; cp /data/local/tmp/init.root_shell_tool.rc.orig /vendor/etc/init/hw/init.root_shell_tool.rc; rm -f /vendor/bin/su /vendor/bin/p9rootsock; sync'"
2) adb reboot
3) 验证：adb shell "ls -l /dev/socket/rootdaemon" 应为 srw------- system system；
   adb shell "su -c id" 应失败（su 已删除）。
之后仍可用临时 root：D:\HM\tools\p9-root\p9-root.ps1 "id"。
（原 rc 备份若不在：/data/local/tmp/init.root_shell_tool.rc.orig）
```

---

## 咒语 5 · 只读状态体检（不改任何东西）

```text
只读检查酷开 P9 投影仪（MediaTek MT5862 / Android 9）的 root 状态，不要修改任何东西：
adb -s <投影仪IP>:5555 shell "id"
adb -s <投影仪IP>:5555 shell "su -c id"
adb -s <投影仪IP>:5555 shell "ls -l /dev/socket/rootdaemon /vendor/bin/su"
adb -s <投影仪IP>:5555 shell "cat /vendor/etc/init/hw/init.root_shell_tool.rc"
adb -s <投影仪IP>:5555 shell "getprop ro.build.display.id; getenforce"

期望：
- id 为 uid=2000(shell)
- su -c id 为 uid=0(root) ... context=u:r:rootdaemon:s0
- /dev/socket/rootdaemon 为 srw-rw-rw- system system
- rc 里是 "socket rootdaemon stream 666 system system"
- getenforce 为 Permissive
```

---

相关文档：[docs/ai-handoff.md](docs/ai-handoff.md)（同一份交接说明）、
[docs/permanent-root.md](docs/permanent-root.md)（永久 root 原理与回滚）、
[docs/enable-adb.md](docs/enable-adb.md)（怎么开 ADB）、仓库根 [AGENTS.md](AGENTS.md)。

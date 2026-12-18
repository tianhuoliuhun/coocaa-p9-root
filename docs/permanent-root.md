# 永久 root（酷开 P9 实测，重启后仍有效）

> 前提：已经能用 [`p9-root.ps1`](../README.md) 拿到临时 root。
> 本方法改动了 `/vendor` 分区（新增两个文件 + 修改一行 init rc），**请先备份**。

## 结果

重启后，普通 adb shell（uid 2000）直接：

```powershell
adb shell su -c id
```

```
uid=0(root) gid=0(root) groups=0(root) context=u:r:rootdaemon:s0
```

`su -c "exit 7"` 的退出码也能正确返回（7）。

## 原理

P9 的 `/system/xbin/rootdaemon` 是 init 开机启动的 root 服务，其 socket 权限由
`/vendor/etc/init/hw/init.root_shell_tool.rc` 决定：

```
service rootdaemon /system/xbin/rootdaemon
    class main
    user root
    group root
    socket rootdaemon stream 600 system system
```

- **把最后一行 `600 system system` 改成 `666 system system`**。重启后 init 会按新的
  rc 把 `/dev/socket/rootdaemon` chmod 成 `srw-rw-rw-`，于是普通 adb shell
  （uid 2000）也能直接 connect 这个 root 服务。
- 在 `/vendor/bin/su` 放一个约 7 KB 的 C 包装（源码 [`permanent/su.c`](../permanent/su.c)）：
  它 connect `/dev/socket/rootdaemon`、发送命令、把 stdout 打出来，并从 rootdaemon
  末尾的 `result <waitStatus> <exitCode>` 行解析出退出码返回。
- `/vendor/bin` 本来就在 PATH 里，所以 `su -c "id"` 直接可用。

不需要 Magisk，不靠 setuid，也没有常驻的 su daemon。

## 步骤

### 0. 备份原始 rc

```powershell
adb shell "cp /vendor/etc/init/hw/init.root_shell_tool.rc /data/local/tmp/init.root_shell_tool.rc.orig"
```

### 1. 推到设备

```powershell
adb push permanent/su /data/local/tmp/su_new
adb push rootsock /data/local/tmp/rootsock
```

（`su` 是 ARMv7 动态链接二进制；也可以用 NDK 自己编译 `permanent/su.c`：
`armv7a-linux-androideabi21-clang -O2 -o su su.c`。）

### 2. 用临时 root 写入 `/vendor`

```powershell
.\p9-root.ps1 "mount -o rw,remount /vendor; cp /data/local/tmp/su_new /vendor/bin/su; cp /data/local/tmp/rootsock /vendor/bin/p9rootsock; chown 0:0 /vendor/bin/su /vendor/bin/p9rootsock; chmod 755 /vendor/bin/su /vendor/bin/p9rootsock; sed -i 's/socket rootdaemon stream 600 system system/socket rootdaemon stream 666 system system/' /vendor/etc/init/hw/init.root_shell_tool.rc; cat /vendor/etc/init/hw/init.root_shell_tool.rc; sync"
```

应看到 rc 最后一行是：

```
    socket rootdaemon stream 666 system system
```

### 3. 重启并验证

```powershell
adb reboot
# 等投影仪起来、adb 重连后：
adb shell "su -c id"
adb shell "ls -l /dev/socket/rootdaemon"   # srw-rw-rw- 1 system system
```

## 回滚

（在还能用 su 的时候执行）

```powershell
adb shell "su -c 'mount -o rw,remount /vendor; cp /data/local/tmp/init.root_shell_tool.rc.orig /vendor/etc/init/hw/init.root_shell_tool.rc; rm -f /vendor/bin/su /vendor/bin/p9rootsock; sync'"
adb reboot
```

之后 rootdaemon 的 socket 会回到 `600 system system`，p9-root 的临时 root 不受影响。

## 安全提醒

- socket 改成 0666 后，**本机任意 uid 的 App 都能向 rootdaemon 发命令**（不只是 adb shell）。
  个人投影仪可以接受；共享设备 / 不受信任环境请勿这样改。
- 这只是把厂商自带的 rootdaemon 对本地开放，不提供 Magisk 那样的授权管理、隐藏或模块。

## 其他仓库是怎么做的（参考）

- [InfTyve/Skyworth-RootPoC](https://github.com/InfTyve/Skyworth-RootPoC)：只有**临时**提权。
  `start.sh` 每次 `adb connect` 后重新跑 `jdwp_socket.py`，再用 `jdwp_shi.py` 把 Shizuku
  以 root 启动；没有写开机的持久化。仓库里另带了 `vbmeta_signed_disabled_4k.img`、
  `emmc_32m.img` 等镜像，似乎是给刷 Magisk / 关验证准备的，但 README 没写流程。
- [xushihushuo-art/cve-2019-2215-skyworth](https://github.com/xushihushuo-art/cve-2019-2215-skyworth)：README 明说
  “It gives a temporary root shell; nothing is installed persistently.”（创维 65G60）。
- [carteakey/alvidaa](https://github.com/carteakey/alvidaa) 的 `docs/research/EXPLOITS.md`：Hisense VIDAA 电视上有
  “Vendor serviceList persistence”“re_sshd serviceList autostart” 等做法 —— **改厂商自启动的
  服务配置**让 root 命令循环每次开机起来。这启发了本方案（改 init 的 rootdaemon socket 权限）。
- ZNDS 的酷开 55C3 / T963 Android 9 教程：用 TWRP 备份 recovery → 用 Magisk 修补 recovery.img
  （该机 boot.img 没有 ramdisk）→ 刷回 recovery。通用但需要 TWRP /刷机工具，不适合这台没有
  TWRP 的 P9。

## 尝试过但没成功的

- **setuid-root `su`**：放 `/vendor/bin/su`、owner root、mode 4755。执行后 `getuid()==geteuid()==2000`，
  `setuid(0)` 返回 EPERM。已确认 `/vendor` 的 mountinfo 没有 nosuid、adb shell 的
  `no_new_privs=0`、SELinux 是 permissive——但 setuid 位仍未被采用，原因未明。
  因此改用上面 rootdaemon socket 的方案。
- **新增 init 服务**（`/vendor/etc/init/hw/init.mt5862.rc` 里追加 `service p9tune`，class main/late_start
  都试过）：重启后 `init.svc.p9tune` 不出现、脚本没跑。改 `init.root_shell_tool.rc` 的 socket 行
  是有效的，所以最终走这条路。

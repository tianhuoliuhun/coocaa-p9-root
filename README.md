# coocaa-p9-root — 酷开 P9 投影仪临时 root 工具

在 **酷开 P9 投影仪**（MediaTek MT5862 / Android 9 / 内核 4.9.118 / 32 位）上，用一条命令以 **root（uid=0）** 身份执行 shell 命令。

- 不刷机、不解锁 Bootloader、不写系统分区。
- 不安装 `su` / Magisk；root 只在 `rootdaemon` 的进程上下文里生效（临时通道）。
- 每次执行需要投影仪开着 ADB（网络 5555）。

## AI 咒语（可直接复制）

不想看长文、想让别的 AI 助手直接上手？见 **[AI-PROMPTS.md](AI-PROMPTS.md)** ——
里面是可整段复制（GitHub 代码块带 Copy 按钮）的提示词：

1. 临时 root（Windows `p9-root.ps1`，不改系统分区）
2. 永久 root（已部署 `/vendor/bin/su`，重启后仍可用）

仓库根目录的 [AGENTS.md](AGENTS.md) 也会让读仓库的 AI 代理自动看到 root 使用方式。

## 适用设备

| 项 | 值 |
|---|---|
| 机型 | 酷开 P9 投影仪（Coocaa P9） |
| SoC / 平台 | MediaTek MT5862（`mt5862_bga_1g`），4×Cortex-A53，`armeabi-v7a` |
| 系统 | Android 9（SDK 28），Coocaa OS，`PPR2.180905.006.A1 dev-keys` |
| 内核 | `4.9.118+`，PREEMPT，SELinux Permissive |
| 安全补丁 | 2020-04-05 |

工作原理依赖两条该固件自带的东西：一个 **DEBUGGABLE 的 system UID 系统应用** 和一个 **以 root 运行的 `rootdaemon`**。
其他机型 / 固件未经验证，未必有同样的组件。

## 原理

```
PC  p9-root.ps1
 │  adb push rootsock + 两个 sh 脚本
 ▼
adb ── JDWP 断点注入 ──▶ com.cvte.tv.api.impl      (uid=1000 system, DEBUGGABLE, 常驻)
                               │ Runtime.exec("sh /data/local/tmp/p9root_outer.sh")
                               ▼
                        /data/local/tmp/rootsock
                               │ 连接 /dev/socket/rootdaemon
                               ▼
                        rootdaemon (uid=0, u:r:rootdaemon:s0)
                               │ popen("sh /data/local/tmp/p9root_run.sh")
                               ▼
                        stdout → /sdcard/p9root_out.txt → PC 显示
```

具体步骤：

1. `com.cvte.tv.api.impl`（来自 `/system/app/cvte-tv-service`）是 `android.uid.system`、`PERSISTENT`、标记 `DEBUGGABLE` 的常驻系统应用，因此 `adb jdwp` 能连上它。
2. 在它的 `android.os.Handler#dispatchMessage` 设断点，发 `cvte.at.FactoryKey` 广播触发消息分发，用 JDWP 调 `Runtime.exec()`，**以 uid=1000 (system) 身份**执行命令。
3. `/dev/socket/rootdaemon`（权限 `600 system:system`）由 init 服务 `/vendor/etc/init/hw/init.root_shell_tool.rc` 启动，可执行文件 `/system/xbin/rootdaemon`。它以 **root** 跑 `popen(command)` 并把输出发回。
4. `rootsock` 是一个约 7 KB 的 ARMv7 动态链接小程序，用于从 system 上下文连接该 UNIX socket。
5. `root_via_jdwp.py` 里的 JDWP 客户端（来自 [InfTyve/Skyworth-RootPoC](https://github.com/InfTyve/Skyworth-RootPoC)）负责断点注入。

> 试过 MediaTek 的 `mtk-su`（CVE-2020-0069），该芯片上返回 `Incompatible platform`，未采用。

## 前置条件

- Windows + PowerShell（5.1 或 7 均可）；`adb` 在 PATH 里
- Python 3；需要 `capstone`：`pip install capstone`
- 投影仪已唤醒，网络 ADB 已开启（`<投影仪 IP>:5555`），打开方法见下

## 如何打开 ADB（酷开 P9）

1. 投影仪进入 **设置 → 通用**。
2. 光标移到 **关于本机** 上停住（不点进去），用遥控器连续按 **左键 7 次**：
   `LEFT LEFT LEFT LEFT LEFT LEFT LEFT`
3. 退回到 **通用** 菜单，**开发者选项** 会出现在「关于本机」下方。
4. 进入开发者选项，打开 **USB 调试**。
5. 在电脑上连接：

   ```powershell
   adb connect <投影仪IP>:5555
   adb devices
   ```

   显示 `device` 即成功；若投影仪弹出「允许 USB 调试」对话框，勾选「一律允许」后确定。
   不知道 IP 时可在电脑上执行 `adb mdns services` 找 `_adb._tcp`，或用路由器后台查看。

更详细的图文说明见 [docs/enable-adb.md](docs/enable-adb.md)。

## 用法

```powershell
git clone https://github.com/tianhuoliuhun/coocaa-p9-root.git
cd coocaa-p9-root
pip install capstone

# 自动探测（adb devices 或 adb mdns 里找 model=Projector 的设备）
.\p9-root.ps1 id

# 多条命令
.\p9-root.ps1 "getprop ro.build.display.id; getenforce; ls /data | head"

# 指定设备
.\p9-root.ps1 -Serial <投影仪IP>:5555 "id"
```

CMD 下：

```bat
p9-root.cmd id
```

- 可通过环境变量 `P9_ROOT_SERIAL` 指定设备。
- 不传命令时默认执行 `id`。
- `-VerboseBridge` 可查看 JDWP 注入的细节。

### 实测输出

```
uid=0(root) gid=0(root) groups=0(root) context=u:r:rootdaemon:s0
PPR2.180905.006.A1 dev-keys
Permissive
```

## 文件

| 文件 | 说明 |
|---|---|
| `p9-root.ps1` | 主入口：探测设备、推送文件、调用 JDWP 桥、等待并打印输出 |
| `p9-root.cmd` | CMD 快捷入口（调用 Windows PowerShell） |
| `p9-root-bridge.py` | JDWP 桥：`pidof com.cvte.tv.api.impl` → `adb forward` → 断点注入，失败自动重试（最多 3 次） |
| `root_via_jdwp.py` | JDWP 客户端库（来自 InfTyve/Skyworth-RootPoC，GPL-3.0） |
| `rootsock.c` / `rootsock` | 连接 `/dev/socket/rootdaemon` 的 C 源码与 ARMv7 二进制 |
| `tuning/p9tune.sh` | 可选的手动调优脚本（见下） |
| `tuning/hosts.p9block` / `tuning/hosts.stock` / `tuning/apply_hosts.sh` | hosts 全量拦截：广告+官方桌面内容域名名单、原始备份、一键应用脚本（见下） |
| `tuning/p9_netblock.sh` / `tuning/p9_netunblock.sh` | 按 UID 断网系统应用（iptables）与一键恢复（见下） |
| `docs/enable-adb.md` | 酷开 P9 打开 ADB / USB 调试的详细步骤 |
| `permanent/su.c` / `permanent/su` | 永久 root：通过 rootdaemon socket 的 su 包装（源码 / ARMv7 二进制） |
| `docs/permanent-root.md` | 永久 root 的步骤、原理、回滚与其他仓库做法 |

## 可选调优（手动，重启后失效）

`tuning/p9tune.sh --once` 会用 root 做：

- `com.android.bluetooth`、`audioserver` 的 nice 设为 **-12**（脚本会按当前 nice 算差值，因为 toybox 的 `renice -n` 是增量语义）
- `com.android.bluetooth` 的 `oom_score_adj` = **-800**
- `vm.swappiness` = **60**

```powershell
adb push tuning/p9tune.sh /data/local/tmp/p9tune.sh
adb shell chmod 755 /data/local/tmp/p9tune.sh
.\p9-root.ps1 "sh /data/local/tmp/p9tune.sh --once"
```

验证：

```powershell
adb shell 'for p in $(pidof com.android.bluetooth) $(pidof audioserver); do echo "$(cat /proc/$p/comm) nice=$(awk "{print \$19}" /proc/$p/stat) oom=$(cat /proc/$p/oom_score_adj)"; done; cat /proc/sys/vm/swappiness'
```

> 说明：这些值是运行时的（重启 / 进程重启后恢复默认）。曾尝试把同样的调优做成 `/vendor/etc/init` 的 init 服务开机自动执行，
> 但在 P9 的固件上没能被 init 注册（`init.svc.*` 不出现），已放弃并还原，不包含在本仓库里。

### 持久化调优与实测硬件限制（root）

1. **精准削减 `com.tianci.movieplatform` 冗余子服务（持久化生效，不影响开机）**：
   `com.tianci.movieplatform` 为酷开开机硬依赖，不可整包禁用；但在 root 下可单独禁用内部广告弹窗与实验室服务（实测后台 RSS 从 ~141 MB 降至 ~58.7 MB）：
   ```sh
   su -c 'pm disable com.tianci.movieplatform/com.coocaa.dialogbox.DialogBoxService'
   su -c 'pm disable com.tianci.movieplatform/com.tianci.laboratory.service.LaboratoryApiService'
   ```
   > **注意**：`com.tianci.movieplatform` 与 `system_server`、NTP 对时等核心服务共用 `uid=1000`（`android.uid.system`），**切勿**按 UID 对它做 `iptables` / `netpolicy` 断网，否则会切断系统网络。禁用上述两个子服务后，`dumpsys meminfo` 实测其 `Private Dirty` 仅剩 **~4.0 MB**（`Graphics = 0`），`ps` 看到的 ~120 MB RSS 主要是共享只读映射，无需再冒险禁用剩余核心服务。
2. **蓝牙 `A2dpOffloadEnabled: false` 为硬件限制**：
   实测 `sys.usb.bluetooth=1`、`persist.vendor.bluetooth.rtkcoex=true`——蓝牙为 USB 接口 Realtek 二合一模块，与主控音频 DSP 之间无硬件 I2S/PCM 直通总线，有 root 也无法开启硬件 A2DP Offload。
3. **本地 APK 安装绕开酷开拦截（无需替换 `/system`）**：
   `/system/priv-app/SkyPackageInstaller/SkyPackageInstaller.apk`（`com.android.packageinstaller`）同时负责系统运行时权限弹窗，不建议直接删除或替换。可在 `/data/app` 安装 **`InstallerX` 经典原版 `1.7`**（`com.rosan.installer.x`，授权器选 `root`）接管本地 APK 安装（`InstallerX-Revived 26.09` 在该 Android 9 固件上会闪退）。
4. **hosts 全量拦截官方桌面的广告、内容与账号/会员（持久化生效，`/system` 分区）**：
   从设备自带 APK（`SkyADService.apk`、`SkyMovie.apk`、`com.tianci.push`）提取并清洗去重后保留 **312** 个广告/推送/日志/遥测/内容 CDN/账号/支付/会员（`passport` / `pay` / `member`）域名（已移除 DEX 误提取的 Java 包名与 `www.baidu.com` / `www.qq.com` 等公共连通性检测域名；`aerial.qust.me` 改为可选注释行），全部按标准格式带 `127.0.0.1 localhost`、`::1 ip6-localhost` 和 `0.0.0.0 ` 前缀写入 `/system/etc/hosts`。`tuning/hosts.p9block` 为拦截名单，`tuning/hosts.stock` 为原始文件，`tuning/apply_hosts.sh` 一键应用（自动备份原文件到 `/data/local/tmp/hosts.bak`）。回滚：`cp /data/local/tmp/hosts.bak /system/etc/hosts`。
   > hosts 在 `/system` 分区，重启后仍生效。注意 `/` 与 `/vendor` 默认只读，写入前需 `mount -o rw,remount /`。
5. **按包名动态查 UID 断网系统应用（iptables，重启后失效需重跑）**：
   `tuning/p9_netblock.sh` 会从 `/data/system/packages.list` 按包名动态解析 UID（并自动跳过 `UID < 10000` 的系统共享 UID，避免不同固件/重装误封），对 10 个独立 UID 的广告/遥测/预装应用（sysreport、messageprovider、ccosservice、sky.ccapi、预装浏览器、儿童频道、主题包等）下发 `iptables`/`ip6tables` 的 `owner --uid-owner ... -j DROP` 规则；`tuning/p9_netunblock.sh` 一键恢复。
   `tuning/p9_apply_all.sh` 可一键串联 `p9tune.sh --once` + `p9_netblock.sh`（加 `--perf` 参数可同时将 CPU 切至 `performance` 锁最高频 1.5 GHz）。
   > **切勿**把 `uid=1000`（android.uid.system）加进断网名单——movieplatform 与 system_server/NTP 共用该 UID，断它等于断全网。规则是运行时的，重启后重跑脚本即可。
6. **CPU performance 调频（运行时生效，持久化未解决）**：
   `for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo performance > $c; done` 可锁最高频（实测 4 核稳定 1.5 GHz，应用切换 WaitTime ~25 ms）。
   > 曾尝试做成 `/vendor/etc/init` 开机服务：init 拒绝执行无 SELinux 域转换的脚本/二进制（`Could not ctl.start ... incorrect label`，`/system/bin/sh` 为 `shell_exec`、`/system/xbin` 下为 `system_file`，init 域均无转换规则），已放弃。如需持久化需自定义 SELinux 策略或找 init 可执行的带正确标签的二进制。

## 永久 root（可选，重启后仍有效）

临时 root 之后可以把 rootdaemon 的 socket 权限从 `600 system system` 改成 `666 system system`
（改 `/vendor/etc/init/hw/init.root_shell_tool.rc`），并在 `/vendor/bin/su` 放一个约 7KB 的
C 包装（`permanent/su.c`）。重启后普通 adb shell 直接：

```powershell
adb shell su -c id
# uid=0(root) ... context=u:r:rootdaemon:s0
```

`su -c "exit 7"` 也能返回正确的退出码。完整步骤 / 原理 / 回滚见
**[docs/permanent-root.md](docs/permanent-root.md)**。

> 注意：改后本机任意 uid 的 App 都能向 rootdaemon 发命令。这是把厂商自带的 root 服务对本地开放，
> 不是 Magisk（没有授权管理/隐藏）。改动前请备份原 rc。

## 合规、限制与免责声明

- **仅限自有/授权设备与合法研究**：本仓库所有脚本、源码与文档**仅限用于本人合法拥有所有权、或已取得明确书面授权的设备**，用于个人技术研究、学习及设备自主管理。**严禁**将本项目用于任何未授权的第三方设备、商业破解/批量刷机牟利、绕过数字版权保护（DRM）或任何违反适用法律法规的行为。
- **不含厂商专有固件与商标声明**：本仓库不包含任何提取自原厂设备的固件镜像、APK 或专有二进制文件。文中提及的 Coocaa（酷开）、Skyworth（创维）、MediaTek 等商标与产品名称均归各自权利人所有，本项目与上述厂商无任何关联或背书关系。
- **安全与保修风险**：
  - 本工具来自个人逆向与设备研究记录，**按「现状（AS IS）」提供，不作任何明示或默示担保**；可能导致设备失去官方保修、系统异常或数据丢失，使用者需自行评估并承担全部风险。
  - **临时 root 通道**（默认用法）：不写系统分区；仅在一台酷开 P9（`PPR2.180905.006.A1`，kernel 4.9.118）上实测，固件不同可能完全不适用。
  - 注入后 `com.cvte.tv.api.impl` 偶尔会被系统重启（PID 变化）；JDWP 桥会重新 `pidof` 并自动重试。
  - 调试通道是 ADB 明文 `5555` 端口，若按 [docs/permanent-root.md](docs/permanent-root.md) 将 `rootdaemon` socket 设为 `666`，本机任意 App 均可向其发指令——**请仅在受信任的隔离局域网内使用**，用完建议关闭 USB 调试或按文档回滚。

## 致谢

- JDWP 注入工具：[InfTyve/Skyworth-RootPoC](https://github.com/InfTyve/Skyworth-RootPoC)（GPL-3.0）
- 酷开 P9 设备资料：[Gathin23/cleanyourtv — examples/coocaa-p9-projector](https://github.com/Gathin23/cleanyourtv/tree/main/examples/coocaa-p9-projector)

## License

本仓库所有文件（包括预编译二进制 `rootsock`、`permanent/su` 及其对应源码 `rootsock.c`、`permanent/su.c`，以及基于上游 `root_via_jdwp.py` 的代码）均遵循 **GNU General Public License v3.0（[LICENSE](LICENSE)）** 发布，不提供任何担保。

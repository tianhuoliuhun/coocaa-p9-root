# AGENTS.md — 给 AI 代理的说明

本仓库是 **酷开 P9 投影仪**（MediaTek MT5862 / Android 9 / armv7）的 root 工具。

## 在已部署永久 root 的投影仪上工作

- 设备连接：`adb connect <投影仪IP>:5555` → `adb -s <投影仪IP>:5555 shell getprop ro.product.model` 应为 `Projector`
- 获取 root：`adb -s <投影仪IP>:5555 shell "su -c 'id'"` → 期望 `uid=0(root) ... context=u:r:rootdaemon:s0`
- 完整的 AI 交接口令（可直接复制）：[docs/ai-handoff.md](docs/ai-handoff.md)
- 更多可复制咒语（日常 root / 临时 root / 装永久 root / 回滚 / 体检）：[AI-PROMPTS.md](AI-PROMPTS.md)
- 永久 root 的原理/回滚：[docs/permanent-root.md](docs/permanent-root.md)
- 只有临时 root 时：`.\p9-root.ps1 "命令"`（需要 Windows + adb + Python capstone）

## 注意

- 不要把真实的局域网 IP 写进仓库，用 `<投影仪IP>` 占位。
- 不要禁用 `com.tianci.movieplatform` 整包（酷开开机桌面依赖）；如需减负可单独 `pm disable` 其 `DialogBoxService` 与 `LaboratoryApiService`，且切勿按 `uid=1000` 对其断网（与 `system_server` / NTP 共用 `android.uid.system`）。
- 蓝牙为 USB Realtek 模块（`sys.usb.bluetooth=1`），`A2dpOffloadEnabled: false` 属硬件限制，无法开启。
- 修改 `/vendor` 前后要记得 `su -c 'mount -o rw,remount /vendor'` / 备份。

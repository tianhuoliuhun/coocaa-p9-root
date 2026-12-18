# 酷开 P9 打开 ADB（USB 调试）

适用：酷开 P9 投影仪（Coocaa OS / Android 9，`PPR2.180905.006.A1 dev-keys`）。

## 步骤

1. 打开投影仪，按遥控器进入 **设置 → 通用**。
2. 把光标移到 **关于本机** 上，**停在该项**（不要点进去）。
3. 在遥控器上连续按 **左键 7 次**：
   ```
   LEFT LEFT LEFT LEFT LEFT LEFT LEFT
   ```
4. 返回 / 退回上一级到 **通用** 菜单，此时 **开发者选项** 会出现在「关于本机」下面。
5. 进入 **开发者选项**，打开 **USB 调试**。
6. 查看投影仪的 IP：**设置 → 网络 / WLAN** 当前连接信息里看（或在电脑上 `adb mdns services` 找 `_adb._tcp` 那条）。
7. 在电脑上连接：

   ```powershell
   adb connect <投影仪IP>:5555
   adb devices
   ```

   `adb devices` 里显示 `device` 即连接成功。
   如果投影仪屏幕弹出「允许 USB 调试吗？」对话框，勾选「一律允许」再点「确定」。
8. IP 变了：电脑上运行 `adb mdns services` 找到新地址，或把地址用 `-Serial` 传给 `p9-root.ps1`。

## 关闭

回到 **开发者选项**，关掉 **USB 调试**。

## 提示

- 网络 ADB 是明文的 5555 端口，请只在可信的局域网里开启。
- 不要禁用 `com.tianci.movieplatform` 等系统依赖（详见
  [cleanyourtv 的 P9 说明](https://github.com/Gathin23/cleanyourtv/tree/main/examples/coocaa-p9-projector)）。
- 上述「左键 7 次」的入口在酷开 P9 上实测可用，其他机型 / 固件可能不同。

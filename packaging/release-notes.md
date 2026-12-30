**Download `ShutAwake.dmg` below.** Universal: Apple Silicon and Intel, macOS 13 or later.

ShutAwake is a menu bar app with two independent switches, and it always shows the real state:
- **ShutAwake** keeps a MacBook running with the lid closed (`pmset -a disablesleep 1`).
- **Keep screen on** (new in 1.1.0) stops the screen dimming and sleeping while the lid is open, like Caffeine: until you turn it off, or for 30 min / 1 / 2 / 5 hours. No password. It stops when you quit the app; "until I turn it off" comes back when the app opens again.

**New in 1.1.0**
- Keep screen on (menu › Keep Screen On ›). The low-battery auto turn-off (below 20% on battery) now turns off both switches.
- A narrow menu bar icon, no text (at most about 40 pt), so it no longer disappears next to the notch. Orange = ShutAwake ON; a screen with a sun = Keep screen on ON; orange with a screen = both; outline moon = both off.

**First open** (the app is free and open source but not notarized by Apple, so macOS blocks it once):
1. Open the DMG and drag ShutAwake to Applications.
2. Open it. macOS says "“ShutAwake” Not Opened". Click **Done**.
3. System Settings › Privacy & Security › scroll to Security › **Open Anyway**, then confirm.
4. Click the moon in the menu bar › **Turn On**. The first time, choose **Set up (recommended)**: one password, and it never asks again. (Asks every time? Menu › **Set up password-free toggle…**.) Keep screen on never asks for a password.

ShutAwake 菜单栏 App 有两个互不影响的开关，永远显示真实状态：
- **合盖不睡**：MacBook 合上盖子也继续跑（`pmset -a disablesleep 1`）。
- **屏幕常亮**（1.1.0 新增）：开着盖子时屏幕不变暗、不熄灭，和 Caffeine 一样；可以一直开，也可以开 30 分钟 / 1 / 2 / 5 小时。不用密码。退出 App 时随之结束；「一直开」下次打开 App 时恢复。

**1.1.0 新内容**
- 屏幕常亮（菜单 › 开启屏幕常亮 ›）。低电量自动关闭（用电池、低于 20%）现在两个开关都关。
- 菜单栏图标改窄、不带文字（最宽约 40 pt），不会再被刘海旁边藏掉。橙色 = 合盖不睡开着；带太阳的屏幕 = 屏幕常亮开着；橙色里有屏幕 = 两个都开；空心月亮 = 都关。

**首次打开**（免费开源，但没有 Apple 公证，所以第一次会被拦一下）：
1. 打开 DMG，把 ShutAwake 拖进「应用程序」。
2. 打开它，macOS 提示没有打开 ShutAwake，点「完成」。
3. 系统设置 › 隐私与安全性 › 往下拉到「安全性」› 点「仍要打开」并确认。
4. 点菜单栏的月亮 › 「开启合盖不睡」。第一次会提示免密设置，选「设置（推荐）」：输一次密码，以后不再问。（每次都要密码？菜单 › 「设置免密切换…」。）屏幕常亮从来不要密码。

Full instructions / 完整说明: [README](https://github.com/yizhouyu/shut-awake#readme)

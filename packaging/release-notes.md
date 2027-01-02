**Download `ShutAwake.dmg` below.** Universal: Apple Silicon and Intel, macOS 13 or later.

ShutAwake is a menu bar app with independent switches, and it always shows the real state:
- **ShutAwake** keeps a MacBook running with the lid closed (`pmset -a disablesleep 1`).
- **Keep screen on** (new in 1.1.0) stops the screen dimming and sleeping while the lid is open, like Caffeine: until you turn it off, or for 30 min / 1 / 2 / 5 hours. No password. It stops when you quit the app; "until I turn it off" comes back when the app opens again.

**New in 1.2.0: Dark Screen for Agents** (menu › Dark Screen for Agents; off by default)
- For leaving the Mac to a software agent (screenshots, clicks, moving windows) while you are away: about 10 s after you turn it on the screen goes black, and agents keep working. Close the lid too if you like (turn ShutAwake on as well).
- Touch the keyboard, trackpad or a mouse, or open the lid, and it locks the screen at once (password needed), then puts everything back. Input an agent sends doesn't count. Nothing is shown until the lock is confirmed.
- Needs Input Monitoring (System Settings › Privacy & Security). It never unlocks a locked Mac. While a password field is active, key presses can't be seen, so typing then doesn't lock it; the trackpad still does.

**First open** (the app is free and open source but not notarized by Apple, so macOS blocks it once):
1. Open the DMG and drag ShutAwake to Applications.
2. Open it. macOS says "“ShutAwake” Not Opened". Click **Done**.
3. System Settings › Privacy & Security › scroll to Security › **Open Anyway**, then confirm.
4. Click the moon in the menu bar › **Turn On**. The first time, choose **Set up (recommended)**: one password, and it never asks again. (Asks every time? Menu › **Set up password-free toggle…**.) Keep screen on never asks for a password.

ShutAwake 菜单栏 App 有几个互不影响的开关，永远显示真实状态：
- **合盖不睡**：MacBook 合上盖子也继续跑（`pmset -a disablesleep 1`）。
- **屏幕常亮**（1.1.0 新增）：开着盖子时屏幕不变暗、不熄灭，和 Caffeine 一样；可以一直开，也可以开 30 分钟 / 1 / 2 / 5 小时。不用密码。退出 App 时随之结束；「一直开」下次打开 App 时恢复。

**1.2.0 新内容：黑屏留给 agent**（菜单 › 黑屏留给 agent，默认关）
- 人不在时把 Mac 留给软件 agent 用（截图、点按、挪窗口）：打开后约 10 秒屏幕变黑，agent 照常干活。也可以合上盖子（要同时开「合盖不睡」）。
- 有人碰键盘、触控板或鼠标，或者打开盖子，就马上锁屏（要密码），然后一切恢复原样。agent 发的输入不算。没确认锁上之前什么都不显示。
- 需要「输入监控」权限（系统设置 › 隐私与安全性）。它不会替人解锁已经锁屏的电脑。要密码的输入框开着时读不到按键，那时按键不会触发锁屏；碰触控板仍然会。

**首次打开**（免费开源，但没有 Apple 公证，所以第一次会被拦一下）：
1. 打开 DMG，把 ShutAwake 拖进「应用程序」。
2. 打开它，macOS 提示没有打开 ShutAwake，点「完成」。
3. 系统设置 › 隐私与安全性 › 往下拉到「安全性」› 点「仍要打开」并确认。
4. 点菜单栏的月亮 › 「开启合盖不睡」。第一次会提示免密设置，选「设置（推荐）」：输一次密码，以后不再问。（每次都要密码？菜单 › 「设置免密切换…」。）屏幕常亮从来不要密码。

Full instructions / 完整说明: [README](https://github.com/yizhouyu/shut-awake#readme)

**Download `ShutAwake.dmg` below.** Universal: Apple Silicon and Intel, macOS 13 or later.

**Close your MacBook and Claude keeps running.** ShutAwake is a small menu bar app that keeps a MacBook working with the lid closed (`pmset -a disablesleep 1`), always showing the real state. It also has **Keep screen on** (like Caffeine, no password).

**New in 1.2.0: computer use keeps working with the lid closed (Dark Screen for Agents)**
- Agents that use the screen (screenshots, clicks, moving windows) can keep working while the screen is black or the lid is closed. A virtual display keeps the desktop alive.
- **Turn it on:** menu › **Dark Screen for Agents** (off by default), with ShutAwake (lid) on as well. After about 10 s with nobody touching the Mac the screen goes black. You can also close the lid right away.
- **Needs Input Monitoring** (System Settings › Privacy & Security › Input Monitoring). The first time, ShutAwake takes you there: turn ShutAwake on, then choose the item again. It only sees *that* something was touched, never what was typed.
- **Any real touch locks first.** Touching the keyboard, trackpad or a mouse, or opening the lid, locks the screen (password needed), and only then does the screen come back. Clicks and keys an agent sends don't count. If macOS doesn't confirm the lock, the screen stays black and it keeps trying. It never unlocks a locked Mac, stores no password, and changes no lock or sleep settings.
- Tried on a MacBook Air (macOS 26): with the lid closed, an agent opened apps, clicked and took screenshots. Opening the lid showed the lock screen, not the desktop.

**Known limits**
- **Not long-tested yet.** The lid has been closed for minutes, not hours. While on, it keeps the screen saver and idle lock from starting, but long runs haven't been checked.
- **After an update, macOS may ask for Input Monitoring again** (the app is not notarized). If it refuses to start, turn ShutAwake off and on in Input Monitoring.
- **Force-killing:** if something kills the app, a helper process locks the screen first. But `killall -9 ShutAwake` kills both at once, and then nothing locks.
- While a password field is active, macOS hides key presses from every app, so typing then doesn't lock. The trackpad still does.
- It only makes the built-in screen black, so it won't start while another display is connected.
- Details and all caveats: [README › Dark Screen for Agents](https://github.com/yizhouyu/shut-awake#dark-screen-for-agents-new-in-120).

**First open** (the app is free and open source but not notarized by Apple, so macOS blocks it once):
1. Open the DMG and drag ShutAwake to Applications.
2. Open it. macOS says "“ShutAwake” Not Opened". Click **Done**.
3. System Settings › Privacy & Security › scroll to Security › **Open Anyway**, then confirm.
4. Click the moon in the menu bar › **Turn On**. The first time, choose **Set up (recommended)**: one password, and it never asks again. (Asks every time? Menu › **Set up password-free toggle…**.) Keep screen on and Dark Screen for Agents never ask for a password.

---

**合上电脑，Claude 还能接着跑。** ShutAwake 是一个很小的菜单栏 App：MacBook 合上盖子也继续跑（`pmset -a disablesleep 1`），永远显示真实状态。另外有「屏幕常亮」（和 Caffeine 一样，不用密码）。

**1.2.0 新内容：合上电脑，computer use 也能继续（黑屏留给 agent）**
- 要看屏幕干活的 agent（截图、点按、挪窗口），在屏幕黑着或合着盖时也能接着干。虚拟显示器让桌面继续跑。
- **怎么开：**菜单 › **黑屏留给 agent**（默认关），同时开着「合盖不睡」。约 10 秒没人碰，屏幕变黑；也可以选完马上合盖。
- **需要「输入监控」权限**（系统设置 › 隐私与安全性 › 输入监控）。第一次会带你到那一页：打开 ShutAwake，再选一次这个开关。它只知道*有没有*人碰，不记录按了什么。
- **真人一碰就先锁屏。**碰键盘、触控板、鼠标，或者打开盖子，都会先锁屏（要密码），然后屏幕才恢复。agent 发的点按和按键不算。macOS 没确认锁上时，屏幕保持黑着并一直重试。它不会替人解锁，不存密码，不改锁屏和睡眠设置。
- 在一台 MacBook Air（macOS 26）上试过：合着盖子，agent 能打开 App、点按、截图；开盖后直接是锁屏界面，看不到桌面。

**已知限制**
- **还没做过长时间测试。**合盖试过几分钟，没试过几个小时。开着时会挡住屏保和闲置锁屏，但长时间运行还没验证。
- **更新 App 后，macOS 可能要你重新给「输入监控」权限**（App 没有公证）。开不起来时，在「输入监控」里把 ShutAwake 关掉再打开。
- **强制结束：**App 被杀时，看守进程会先锁屏；但 `killall -9 ShutAwake` 会把两个进程一起杀掉，这时谁都锁不了。
- 有要密码的输入框开着时，macOS 不让任何 App 读到按键，那时打字不会触发锁屏；碰触控板仍然会。
- 只能让内建屏幕变黑，接着别的显示器时不开启。
- 详细说明：[README › 黑屏留给 agent](https://github.com/yizhouyu/shut-awake#黑屏留给-agent120-新增)。

**首次打开**（免费开源，但没有 Apple 公证，所以第一次会被拦一下）：
1. 打开 DMG，把 ShutAwake 拖进「应用程序」。
2. 打开它，macOS 提示没有打开 ShutAwake，点「完成」。
3. 系统设置 › 隐私与安全性 › 往下拉到「安全性」› 点「仍要打开」并确认。
4. 点菜单栏的月亮 › 「开启合盖不睡」。第一次会提示免密设置，选「设置（推荐）」：输一次密码，以后不再问。（每次都要密码？菜单 › 「设置免密切换…」。）屏幕常亮和黑屏留给 agent 都不要密码。

Full instructions / 完整说明: [README](https://github.com/yizhouyu/shut-awake#readme)

# ShutAwake

## [⬇️ Download ShutAwake (DMG)](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)
## [⬇️ 下载 ShutAwake（DMG）](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)

Free · Apple Silicon & Intel · macOS 13+ · [release notes](https://github.com/yizhouyu/shut-awake/releases/latest) · first open: [see Install](#install) · 首次打开：[看「安装」](#安装)

**The first time you turn it on, ShutAwake offers a one-time password setup. Choose Set up (recommended): one password, and it never asks again.** Asks every time? [See here](#asks-for-my-password-every-time).
**第一次开启时，ShutAwake 会提示一次性免密设置。选「设置（推荐）」：输一次密码，以后不再问。** 每次都要密码？[看这里](#每次开关都要输密码)。

**Close your MacBook and Claude keeps running.** A tiny native macOS menu bar app with independent switches, and it always shows the **real** system state:
- **ShutAwake** keeps a MacBook running **with the lid closed** (`pmset -a disablesleep 1`).
- **Keep screen on** stops the screen from dimming and sleeping while you're not touching the Mac — what Caffeine does — for good or for 30 min / 1 / 2 / 5 hours. No password.
- **Dark Screen for Agents** (new, off by default) keeps the Mac usable for a software agent with the screen black or the lid closed, and locks the screen the moment someone touches it or opens the lid. [Details](#dark-screen-for-agents-new-in-120).

Why not `caffeinate` or a keep-awake app? They can't stop a MacBook from sleeping when you close the lid on battery. ShutAwake flips the one switch that does (`pmset disablesleep`) and always shows its real state, so you don't leave it on by accident. For the open-lid case it now has the `caffeinate`-style switch too (Keep screen on), so one app does both.

**合上电脑，Claude 还能接着跑。**一个很小的 macOS 菜单栏 App，几个开关互不影响，菜单栏永远显示系统里**真实**的状态：
- **合盖不睡**：MacBook 合上盖子也继续跑（`pmset -a disablesleep 1`）。
- **屏幕常亮**：不碰电脑时屏幕也不变暗、不熄灭，就是 Caffeine 干的事；可以一直开，也可以开 30 分钟 / 1 / 2 / 5 小时。不用密码。
- **黑屏留给 agent**（新增，默认关）：屏幕黑着或合着盖，软件 agent 照样能用这台 Mac；有人一碰或一开盖就锁屏。[详细说明](#黑屏留给-agent120-新增)。

为什么不用 `caffeinate` 或防休眠 App？用电池时它们拦不住合盖睡眠。ShutAwake 切换的是真正管用的那个开关（`pmset disablesleep`），并且永远显示真实状态，不会忘了关。开着盖子时的「屏幕常亮」（`caffeinate` 那种）现在也在里面，一个 App 两件事都管。

[English](#english) · [中文说明](#中文说明)

| Menu bar: every state, light & dark | Menu |
|---|---|
| ![menu bar icons: both off, ShutAwake (lid), Keep screen on, both on, state unknown](docs/menubar-states-en.png) | ![menu with ShutAwake on and the Dark Screen for Agents item](docs/menu-agent-en-light.png) |
| ![菜单栏图标：都关、合盖不睡、屏幕常亮、两个都开、状态未知](docs/menubar-states-zh.png) | ![菜单：合盖不睡开着，下面有「黑屏留给 agent」](docs/menu-agent-zh-light.png) |

<sub>Both are drawn by the app itself: the menus from its real menu items (`ShutAwake --render-menu-preview <dir>`), the menu bar strips by its own icon code (`ShutAwake --render-preview <dir>`).</sub>

---

## English

### What it does

**The menu bar icon** is one small icon (no text, at most about 40 pt wide, so it doesn't vanish behind the notch). Two rules: **orange = ShutAwake (lid) is ON**, **a screen with a sun = Keep screen on is ON**.

| Icon | Meaning |
|---|---|
| outline moon 💤 | both off |
| orange capsule with a white sun | ShutAwake ON: the Mac keeps running with the lid closed |
| outline screen with a sun | Keep screen on ON (lid closes and sleeps normally) |
| orange capsule with a white screen | both on |
| ⚠ outline triangle | `pmset` can't be read — it never guesses (with Keep screen on: ⚠ plus the screen) |

Hover over it for both states in words (also what VoiceOver reads), e.g. "Keep screen on: ON (1 h 5 min left, ends 2:30 PM)".

**The two switches** are independent; turn on either or both.

| | ShutAwake (lid closed) | Keep screen on (lid open) |
|---|---|---|
| What it stops | the Mac sleeping when you **close the lid** (also idle sleep) | the screen dimming and turning off while you **don't touch** the Mac (and idle sleep with it) |
| How | `pmset -a disablesleep 1`, a system setting | an IOKit power assertion (`PreventUserIdleDisplaySleep`) held by the app, like `caffeinate -d` |
| Password | the one-time password-free setup | never |
| How long | until you turn it off (survives quitting and restarts of the app) | until you turn it off, or 30 min / 1 / 2 / 5 hours |
| Quitting the app | **stays as it is** | **stops** (macOS releases it). "Until I turn it off" comes back the next time the app opens; a timed one comes back only if its end time hasn't passed |

**Closing the lid always turns the screen off** — Keep screen on only matters while the lid is open. To leave a job running with the lid closed you need ShutAwake; to read or watch something without the screen going dark you need Keep screen on. (Keep screen on doesn't stop a lid-close sleep, and it doesn't stop you locking the screen or the screen saver password.)

- It shows the **real system state**: it re-reads the `SleepDisabled` line of `pmset -g` every 3 s, on wake, and whenever the menu opens (no line = OFF). Changes made in Terminal show up right away. Keep screen on shows ON only while macOS confirms the app's assertion exists; if macOS refuses it, the menu says OFF and why.
- Keep screen on: menu › **Keep Screen On ›** Until I turn it off / 30 minutes / 1 hour / 2 hours / 5 hours. While on, the menu shows the time left and when it ends, **Stop Keeping Screen On**, and **Change Duration ›** (starts again from now). It turns itself off at the end time. You can check it with `pmset -g assertions` (look for "ShutAwake: Keep screen on").
- Menu: both states, Turn On / Turn Off, **⚠️ "Asks for your password each time — Set up once…" while the password-free rule is missing**, power source and battery % (`pmset -g batt`), a **red "On battery — don't put it in a bag" warning while ON on battery**, auto turn-off below 20% for all switches (on by default), the lock / screen-off warning (on by default), Open at Login, whether the password-free rule is installed (with **Set up password-free toggle…** / **Remove password-free toggle…**), Quit.
- **Low-battery safety** (on by default, menu: "Auto turn off below 20% battery (all switches)"): on battery and below 20%, it turns **both** switches OFF (and locks and ends Dark Screen for Agents, see below) and posts a notification; the menu remembers "Last auto turn-off: time (battery %)". Keep screen on stops right away (no password involved), and can't be turned on again on battery below 20% while this is ticked — plug in, or untick it. For ShutAwake it only uses the password-free rule unattended and **never shows a password prompt**.
- **"Still ON" warning** (on by default, menu: "Warn me if I lock or the screen turns off while ON"): when the screen locks (⌃⌘Q, Apple menu › Lock Screen, Touch ID / power key) or the display goes dark (closing the lid, Apple menu › Sleep, the sleep key, idle display sleep) **while it is ON**, a voice says **"The laptop will stay awake. ShutAwake is still on."** and it posts a notification "ShutAwake is still ON — don't put it in a bag. Turn it off?" with a **Turn Off** button. One warning per lock; a new one replaces the old one. The voice is the part you notice when the lid is already closing; it plays on the lock screen and with the display off, and it works even if notifications are turned off.
- **Which voice**: the sentence is spoken by macOS at that moment (no recording ships with the app). It uses the best US English voice installed: Premium, then Enhanced, then the standard one (Samantha on a fresh Mac), skipping novelty voices. For a more natural voice, download e.g. **Ava (Premium)** or **Zoe (Premium)** in System Settings › Accessibility › Spoken Content › System Voice › Manage Voices; the app picks it up the next time it speaks, no restart needed. The volume is the Mac's output volume.
- **Quitting the app does not change ShutAwake (lid)** — if it was ON it stays ON, so the menu bar and the system never disagree. Turn it off first if you want it off. **Keep screen on stops when the app quits** and comes back when it opens again (see the table above).
- Using Caffeine too? You can quit it: Keep screen on does the same thing. Both can run side by side, but then the screen stays on as long as either one says so.
- Language follows the system (Chinese if your first preferred language is Chinese, otherwise English).

### Dark Screen for Agents (new in 1.2.0)

For leaving the Mac to a software agent (computer use: screenshots, clicks, moving windows) while you are away, for example driving it from your phone. Menu › **Dark Screen for Agents**; off by default.

<img src="docs/menu-agent-en-light.png" width="380" alt="The menu with the Dark Screen for Agents item"> <img src="docs/menu-agent-en-dark.png" width="380" alt="The same menu in dark mode">

<sub>Drawn offscreen by the app from its real menu items (`ShutAwake --render-menu-preview <dir>`), not a screen capture.</sub>

- About **10 s after you choose it, with nobody touching the Mac**, the built-in screen goes black: its colour table is set to black and the brightness to the lowest. Screenshots and clicks keep working, so agents see and use the real desktop. You can also **close the lid right away**: a virtual display keeps the desktop running. Turn **ShutAwake** on as well, otherwise closing the lid puts the Mac to sleep (the menu reminds you).
- **Touch the keyboard, the trackpad or a mouse, or open the lid, and it locks the screen at once** (like ⌃⌘Q: the password is needed), and only then puts brightness, colours and displays back. Clicks and keys an agent sends don't count: macOS marks every event a program sends with that program's process, and only real hardware input locks.
- It also **locks first and then restores** when the listener stops, the screen can't be made black, another display is connected, the Mac is about to sleep, the battery drops below 20% on battery (with the auto turn-off ticked), or the app quits, crashes, hangs or is killed. A small helper process stands guard: if the app dies it makes the screen black again at once and locks; if the app stops answering for 5 s it locks.
- **Nothing is shown before the lock is confirmed.** If macOS doesn't confirm it within 2 s, the screen stays black, the display is turned off, it keeps trying every 2 s, and a notification tells you. To get the screen back, lock by hand (⌃⌘Q or the power / Touch ID key) and unlock.
- It won't start while another display is connected (external, AirPlay, Sidecar): only the built-in screen can be made black.
- While it is on, the display is kept awake and the idle timer is reset once a minute, so the screen saver and idle display sleep don't lock the Mac by themselves. Your lock and sleep settings are not changed.
- It needs **Input Monitoring** (System Settings › Privacy & Security › Input Monitoring) to notice a touch. It only sees *that* something was touched, never what was typed. Without the permission, or if it doesn't see the click you just made to turn it on, it refuses to start and tells you where to fix it. After an update of the app, macOS may need that switch turned off and on again.
- **It never unlocks anything.** On a Mac that is already locked, agents still can't work; it doesn't store passwords, add login plugins, or change lock or sleep settings.
- **While a password field is active, macOS hides key presses from all apps** (Secure Input), so typing then doesn't lock it; touching the trackpad or a mouse still does.
- How long: until someone touches it or opens the lid; there is no timer, like ShutAwake itself. It is not turned back on when the app opens again: starting it needs a person at the Mac.
- Tried on a MacBook Air (macOS 26): with the lid closed an agent opened apps, clicked and took screenshots; opening the lid showed the lock screen, not the desktop. **Not long-tested yet:** the lid has been closed for minutes, not hours.
- Known limits: `killall -9 ShutAwake` kills the app and its helper together, so nothing can lock; macOS then puts the colours back by itself, and the brightness comes back the next time ShutAwake opens. Input that macOS makes in software on a person's behalf (Universal Control from an iPad, the Accessibility Keyboard, Voice Control) counts as a program, not as a touch: the screen stays black, but it doesn't lock. While it is black, menu items that would ask for the administrator password do nothing. Untested: HDR video on the black screen.
- It uses three private macOS functions, each looked up when needed: `SACLockScreenImmediate` to lock (missing → it won't start), `DisplayServicesSetBrightness` for the lowest brightness (missing → colour table only), and `CGVirtualDisplay` for the lid-closed part (missing → lid open only; the menu says so).

### Install

1. **[Download ShutAwake.dmg](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)**, open it and **drag ShutAwake onto Applications**.
2. **Open ShutAwake** from Applications (or Launchpad / Spotlight). macOS blocks it the first time:

   <img src="docs/gatekeeper-not-opened.png" width="260" alt="“ShutAwake” Not Opened — Apple could not verify “ShutAwake” is free of malware that may harm your Mac or compromise your privacy. [Move to Trash] [Done]">

   Click **Done** (not Move to Trash). This is expected: ShutAwake is free and open source but isn't notarized by Apple (that needs a paid developer account), so macOS can't vouch for it.
3. Open **System Settings › Privacy & Security**, scroll down to **Security**, find the line saying ShutAwake was blocked and click **Open Anyway**. Confirm with your password or Touch ID, and click **Open Anyway** once more if macOS asks. The button appears for about an hour after step 2; if it's gone, repeat step 2. You only do this once.
   - On current macOS (15 Sequoia and later), **right-click › Open no longer gets around the block** — use Privacy & Security.
   - Terminal alternative: `xattr -dr com.apple.quarantine /Applications/ShutAwake.app`, then open it normally.
4. A moon appears in the menu bar. Click it and choose **Turn On**. The first time, ShutAwake asks: *"Enter your password once so ShutAwake can turn on and off without asking again. It only allows these two pmset commands."* Choose **Set up (recommended)** and enter your administrator password **once**: it turns on and installs the password-free rule in the same step. After that, turning it on or off never asks again, and the low-battery auto turn-off works. (Clicked past it? Choose **Set up password-free toggle…** in the menu any time.) Tick **Open at Login** too if you want it to start automatically. **Keep Screen On ›** needs no password at all.

**What the password-free setup installs:** only `/etc/sudoers.d/shut-awake`, which lets **your user** run exactly these two fixed commands without a password, and nothing else:
```
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```
It is written by root through the standard macOS administrator prompt, syntax-checked with `visudo -cf` before it is put in place, and the whole configuration is checked with `visudo -c` afterwards; on failure it is removed again. No password is stored. The cost: any program running as your user can also run these two commands without a password. The worst it can do is turn lid-closed sleep on or off; it gets no other root access. **To remove it**, choose **Remove password-free toggle…** in the menu (asks for your password once).

You can skip the setup: choose **Just this once**. Then each toggle shows the macOS administrator password dialog, the **automatic low-battery turn-off** can't work (it never shows a prompt while unattended), and the menu shows **⚠️ Asks for your password each time — Set up once…** at the top. ShutAwake offers the setup once more after five more password toggles, then stops asking.

**Uninstall:** turn it OFF, quit it, choose Remove password-free toggle… first if you set it up, and drag `/Applications/ShutAwake.app` to the Trash.

### Build from source (developers)

Needs macOS 14.5 or later with the Swift 6 Command Line Tools (Xcode 16+ CLT; install with `xcode-select --install`). No full Xcode needed. The app it builds runs on macOS 13 or later.
```sh
git clone https://github.com/yizhouyu/shut-awake.git
cd shut-awake
sh scripts/build.sh            # universal build/ShutAwake.app (ARCHS=arm64 for a faster one-arch build)
cp -R build/ShutAwake.app /Applications/
open /Applications/ShutAwake.app
```
A local build has no quarantine flag, so macOS doesn't block it. The password-free rule can also be installed from Terminal: `sh /Applications/ShutAwake.app/Contents/Resources/install-sudoers.sh` (remove: `… --uninstall`).

### What macOS doesn't allow (and why the warning comes *after* the lock)

- **No app can stop or delay a lock.** ⌃⌘Q, the Lock Screen menu item, the Touch ID / power key and hot corners lock the screen first; apps only hear "the screen is locked" afterwards. The only way to catch ⌃⌘Q earlier would be a system-wide keyboard tap with Accessibility permission, and it would still miss every other way to lock. Not worth it.
- **No app can ask "are you sure?" before you sleep the Mac.** While ON (`disablesleep 1`) the Mac doesn't sleep at all: closing the lid, the sleep key and Apple menu › Sleep only turn the display off, and macOS just reports "screens did sleep". Even with sleep allowed, apps can only delay a *user* sleep briefly, never cancel or prompt.
- So the warning is a **spoken sentence + notification at the moment of lock / display off**. To get the most out of it, in System Settings › Notifications › ShutAwake: turn on **Allow notifications**, set the style to **Alerts** (called **Persistent** on macOS 26; stays on screen until you click it, also after unlocking) and **Show previews: Always** (otherwise the lock screen shows only "ShutAwake" without the text). The Turn Off button may ask you to unlock first.

### Tips

- On MacBooks with a notch, macOS hides menu bar items that don't fit next to it. ShutAwake's icon is now as narrow as any other (up to 1.0.2 the orange "ShutAwake ON" label was 145 pt wide and often got hidden). Still missing? ⌘-drag it further right.
- A closed MacBook that keeps running gets warm — **don't put it in a bag while ON**.
- Trust the menu bar: orange = ShutAwake ON, screen icon = Keep screen on ON, outline moon = both off.
- <a id="asks-for-my-password-every-time"></a>**Asks for my password every time?** The one-time password-free setup isn't done (people miss it, or chose *Just this once*). Click the moon and choose **Set up password-free toggle…** (or the ⚠️ line at the top of the menu), enter your password once, and it won't ask again. This works in every version.
- **"Login Item Added" shows up every time you open the lid or log in?** It is the same notification, not a new registration. macOS posts "Login Item Added — 'ShutAwake' will open automatically when you log in" once, when you first tick Open at Login. It uses the **Alert style, so it stays until you dismiss it**, and macOS shows it again after every unlock. Hover over it and click **✕ (Close)**, or clear it in Notification Center. It won't come back, and Open at Login keeps working. After you rebuild and replace the app, macOS may post it once more; dismiss it the same way.

### Upgrading from LidAwake

ShutAwake is the new name of LidAwake. macOS sees it as a new app (new bundle id `io.github.yizhouyu.shut-awake`), so use the upgrade script instead of just copying it over:

```sh
git clone https://github.com/yizhouyu/shut-awake.git   # or: git pull in your old lid-awake clone
cd shut-awake
sh scripts/build.sh
sh scripts/upgrade-from-lidawake.sh
```

No password needed. It:
- **keeps ON/OFF as it is** (the state lives in `pmset`; quitting the app never changes it);
- quits LidAwake, removes its **Open at Login** entry and `/Applications/LidAwake.app`, installs `/Applications/ShutAwake.app`, turns Open at Login on for it if it was on before, and opens it;
- leaves the **password-free rule** alone: `/etc/sudoers.d/lid-awake` grants the same two `pmset` commands and keeps working, and ShutAwake shows it as installed. Re-running `install-sudoers.sh` later renames it to `/etc/sudoers.d/shut-awake` (asks for your password once; optional).

ShutAwake copies your menu settings from LidAwake on its first launch. Then:
- **Allow notifications again**: click **Allow** on the "ShutAwake Notifications" prompt, or turn on Allow notifications in System Settings › Notifications › ShutAwake (and set Alerts / Show previews: Always as described above). The LidAwake entry there can be ignored.
- macOS posts "Login Item Added — ShutAwake"; dismiss it with ✕.

---

## 中文说明

### 它做什么

**菜单栏图标**只有一个小图标（没有文字，最宽约 40 pt，不会被刘海挡掉）。两条规则：**橙色 = 合盖不睡开着**，**带太阳的屏幕 = 屏幕常亮开着**。

| 图标 | 意思 |
|---|---|
| 空心月亮 💤 | 两个都关 |
| 橙色胶囊 + 白色太阳 | 合盖不睡开着：合上盖子 Mac 也继续跑 |
| 空心屏幕 + 太阳 | 屏幕常亮开着（合盖照常睡眠） |
| 橙色胶囊 + 白色屏幕 | 两个都开 |
| ⚠ 空心三角 | 读不到 `pmset`，绝不瞎猜（屏幕常亮也开着时是 ⚠ 加屏幕） |

鼠标停在图标上会用文字写出两个开关的状态（VoiceOver 读的也是这段），比如「屏幕常亮：开（还剩 1 小时 5 分，14:30 结束）」。

**两个开关**互不影响，可以只开一个，也可以都开。

| | 合盖不睡（合上盖子时） | 屏幕常亮（开着盖子时） |
|---|---|---|
| 管什么 | **合上盖子**时 Mac 不睡（闲置也不睡） | **不碰电脑**时屏幕不变暗、不熄灭（顺带也不闲置睡眠） |
| 怎么做到 | `pmset -a disablesleep 1`，系统设置 | App 持有的一个 IOKit 电源断言（`PreventUserIdleDisplaySleep`），和 `caffeinate -d` 一样 |
| 要不要密码 | 一次性免密设置 | 从来不要 |
| 开多久 | 直到你关掉（退出、重开 App 都不变） | 直到你关掉，或者 30 分钟 / 1 / 2 / 5 小时 |
| 退出 App | **保持原样** | **随之结束**（系统会释放）。「一直开」下次打开 App 时恢复；限时的只在还没到结束时间时恢复 |

**合上盖子屏幕本来就会黑**，屏幕常亮只管开着盖子的时候。想合着盖子让任务继续跑，要开「合盖不睡」；想看东西时屏幕别自己黑掉，要开「屏幕常亮」。（屏幕常亮拦不住合盖睡眠，也不影响你手动锁屏。）

- 显示的是**系统真实状态**：每 3 秒、唤醒时、每次打开菜单时都重新读 `pmset -g` 里的 `SleepDisabled` 行（没有这一行 = 关）。在终端里改了也会立刻反映出来。屏幕常亮只在 macOS 确认 App 的断言确实存在时才显示「开」；系统拒绝的话，菜单显示「关」并写明原因。
- 屏幕常亮：菜单 › **开启屏幕常亮 ›** 一直开（直到关掉）/ 30 分钟 / 1 小时 / 2 小时 / 5 小时。开着时菜单显示还剩多久、几点结束，以及 **关闭屏幕常亮** 和 **换个时长 ›**（从现在重新算）。到点自动关。可以用 `pmset -g assertions` 核对（找 "ShutAwake: Keep screen on"）。
- 菜单里有：两个开关的状态、开启 / 关闭、**没装免密规则时的「⚠️ 每次开关都要输密码 — 设置一次就好…」**、电源和电量（`pmset -g batt`）、**开着且在用电池时的红字警告「别把它放进包里」**、电量低于 20% 自动关闭两个开关（默认开）、锁屏 / 熄屏提醒（默认开）、登录时打开、免密规则是否已安装（以及「设置免密切换…」/「移除免密切换…」）、退出。
- **低电量保护**（默认开，菜单：「电量低于 20% 时自动关闭（所有开关）」）：用电池、电量低于 20% 时把**两个开关都关掉**（「黑屏留给 agent」则先锁屏再结束，见下文），并发系统通知；菜单里会记下「上次自动关闭：时间（电量）」。屏幕常亮马上就关（不涉及密码），而且勾着这一项时，用电池、低于 20% 就开不起来——插上电源，或者取消勾选。合盖不睡在无人值守时只用免密规则，**绝不弹密码框**。
- **「还开着」提醒**（默认开，菜单：「开着时锁屏或熄屏就提醒我」）：**开着的时候**锁屏（⌃⌘Q、苹果菜单 › 锁定屏幕、Touch ID / 电源键）或屏幕熄灭（合盖、苹果菜单 › 睡眠、睡眠键、闲置熄屏），会有语音说 **"The laptop will stay awake. ShutAwake is still on."**，并发一条通知「合盖不睡还开着——别放进包里。要关掉吗？」，带一个**「关闭合盖不睡」**按钮。每次锁屏只提醒一次，新的会替换旧的。合盖那一下能注意到的是这句语音；锁屏和熄屏时都会播，就算关了通知也会播。
- **用哪个声音**：这句话是 macOS 当场念的（App 里不带录音文件）。它挑本机装好的最好的美式英语声音：先 Premium，再 Enhanced，再标准声音（新 Mac 上是 Samantha），不用搞怪声音。想要更自然的声音，到「系统设置 › 辅助功能 › 朗读内容 › 系统声音 › 管理声音」下载比如 **Ava（Premium）** 或 **Zoe（Premium）**，下次播报就会自动用上，不用重启 App。音量就是 Mac 的输出音量。
- **退出 App 不会改变合盖不睡**——开着就还是开着。这样菜单栏和系统状态永远一致；想关就先点「关闭合盖不睡」再退出。**屏幕常亮会随 App 退出而结束**，下次打开 App 时按上面的表恢复。
- 也装了 Caffeine？可以退掉了：屏幕常亮做的是同一件事。两个一起开也没问题，只是任何一个开着屏幕都会常亮。
- 语言跟随系统（系统首选语言是中文就显示中文，否则英文）。

### 黑屏留给 agent（1.2.0 新增）

人不在电脑前、让软件 agent 接着用这台 Mac 时用（computer use：截图、点按、挪窗口），比如用手机远程让它干活。菜单 › **黑屏留给 agent**，默认关。

<img src="docs/menu-agent-zh-light.png" width="330" alt="带「黑屏留给 agent」的菜单"> <img src="docs/menu-agent-zh-dark.png" width="330" alt="深色模式下的同一个菜单">

<sub>由 App 按真实菜单项在屏幕外画出（`ShutAwake --render-menu-preview <dir>`），不是截屏。</sub>

- 选了以后**约 10 秒没人碰**，内建屏幕变黑：把屏幕的调色表设成全黑、亮度调到最低。截图和点按照常工作，agent 看到、用到的是真实桌面。也可以**选完马上合上盖子**：虚拟显示器让桌面继续跑。要同时开「合盖不睡」，不然合盖会睡眠（菜单里会提醒）。
- **有人碰键盘、触控板或鼠标，或者打开盖子，就马上锁屏**（和 ⌃⌘Q 一样，要密码才能进），锁上之后才把亮度、颜色和显示器恢复。agent 发的点按和按键不算：macOS 会给每个程序发出的事件标上是哪个程序发的，只有真的硬件输入才会锁屏。
- 下面这些情况也都是**先锁屏再恢复**：监听停了、屏幕没能变黑、接上了别的显示器、Mac 要睡眠、用电池且电量低于 20%（勾着自动关闭时）、App 退出、崩溃、卡住或被强行结束。有一个小的看守进程守着：App 死了，它马上把屏幕重新弄黑并锁屏；App 5 秒没有回应，它就锁屏。
- **没确认锁上之前，什么都不显示。**2 秒内 macOS 没确认锁上，屏幕保持黑着、关掉显示器、每 2 秒重试，并发通知。想让屏幕回来，自己锁一下（⌃⌘Q 或电源键 / Touch ID 键）再解锁就行。
- 接着别的显示器（外接、隔空播放、随航）时不开启：只有内建屏幕能变黑。
- 开着时会让显示器保持不睡，并且每分钟重置一次闲置计时，所以屏保和闲置关屏不会自己把电脑锁上。不改你的锁屏和睡眠设置。
- 要有**「输入监控」权限**（系统设置 › 隐私与安全性 › 输入监控）才能发现有人碰。它只知道*有没有*人碰，不记录按了什么。没有这个权限，或者没认出你打开它的那一下点击，就不开启，并告诉你去哪里打开。App 更新后，macOS 可能要你在那里把开关关掉再打开一次。
- **它不会替人解锁。**已经锁屏的电脑，agent 照样用不了；不存密码，不加登录插件，不改锁屏和睡眠设置。
- **有要密码的输入框开着时，macOS 不让任何 App 读到按键**（安全输入），那时按键不会触发锁屏；碰触控板或鼠标仍然会。
- 开多久：一直到有人碰或开盖为止，不计时，和「合盖不睡」一样。下次打开 App 不会自动恢复：开启时必须有人在电脑前。
- 在一台 MacBook Air（macOS 26）上试过：合着盖子，agent 能打开 App、点按、截图；开盖后直接是锁屏界面，看不到桌面。**还没做过长时间测试**：合盖试过几分钟，没试过几个小时。
- 已知的局限：`killall -9 ShutAwake` 会把 App 和看守进程一起杀掉，谁都来不及锁屏；这时 macOS 会自己把颜色恢复，亮度要等下次打开 ShutAwake 才恢复。macOS 替人用软件发出的输入（iPad 的「通用控制」、辅助功能键盘、语音控制）算程序，不算有人碰：屏幕仍是黑的，但不会锁屏。黑屏时，会要管理员密码的菜单项不起作用。没测过：黑屏时播放 HDR 视频。
- 用到三个 macOS 私有接口，都在用到时才去找：`SACLockScreenImmediate` 锁屏（找不到就不开启），`DisplayServicesSetBrightness` 调到最低亮度（找不到就只用调色表），`CGVirtualDisplay` 合盖后继续用（找不到就只能开着盖子用，菜单里会写明）。

### 安装

1. **[下载 ShutAwake.dmg](https://github.com/yizhouyu/shut-awake/releases/latest/download/ShutAwake.dmg)**，打开它，把 **ShutAwake 拖到「应用程序」**上。
2. 从「应用程序」（或启动台 / 聚焦搜索）**打开 ShutAwake**。第一次 macOS 会拦下来，弹出上面英文部分那张图里的提示（Apple 无法验证“ShutAwake”不含恶意软件……）。

   点 **「完成」**（别点「移到废纸篓」）。这是正常的：ShutAwake 免费开源，但没有经过 Apple 公证（那需要付费开发者账号），所以 macOS 没法替它担保。
3. 打开 **「系统设置 › 隐私与安全性」**，往下拉到 **「安全性」**，找到说 ShutAwake 已被阻止的那一行，点 **「仍要打开」**。用密码或触控 ID 确认，如果再弹一次就再点「仍要打开」。这个按钮在第 2 步之后大约一小时内才有；不见了就再做一次第 2 步。只需要做一次。
   - 在新版 macOS（15 Sequoia 及以后）上，**右键 › 打开 已经绕不过去了**，要走「隐私与安全性」。
   - 也可以用终端：`xattr -dr com.apple.quarantine /Applications/ShutAwake.app`，然后正常打开。
4. 菜单栏出现一个月亮。点它，选 **「开启合盖不睡」**。第一次会弹出提示：*「输一次密码，以后 ShutAwake 开 / 关都不用再输。它只允许这两条 pmset 命令。」* 选 **「设置（推荐）」**，输**一次**管理员密码：开启和安装免密规则一步完成。之后开 / 关都不会再要密码，低电量自动关闭也能用了。（不小心跳过了？随时在菜单里点「设置免密切换…」。）想开机自启就再勾「登录时打开」。**「开启屏幕常亮 ›」**完全不需要密码。

**免密设置装了什么：** 只有 `/etc/sudoers.d/shut-awake`，只允许**你这个用户**免密执行下面两条**完全固定**的命令，别的都不行：
```
/usr/bin/pmset -a disablesleep 0
/usr/bin/pmset -a disablesleep 1
```
它通过 macOS 标准的管理员密码框以 root 身份写入，放进去之前用 `visudo -cf` 检查语法，放好后再用 `visudo -c` 检查整体配置，失败就自动删掉回滚。不保存任何密码。代价：你这个账号下运行的任何程序也能免密执行这两条命令；最多只能开关合盖不睡，拿不到别的 root 权限。**想移除**，在菜单里点 **「移除免密切换…」**（要输一次密码）。

也可以不设置：选 **「只这一次」**。那样每次切换都会弹 macOS 管理员密码框，**低电量自动关闭**用不了（无人值守时它不会弹框），菜单顶上会一直显示 **「⚠️ 每次开关都要输密码 — 设置一次就好…」**。再用密码切换五次后它会再提示一次，之后就不再问了。

**卸载：** 先关掉合盖不睡并退出；设置过免密的话先点「移除免密切换…」；然后把 `/Applications/ShutAwake.app` 拖到废纸篓。

### 从源码构建（开发者）

需要 macOS 14.5 以上和 Swift 6 的 Command Line Tools（Xcode 16 及以上版本的 CLT，用 `xcode-select --install` 安装），不需要完整的 Xcode。编出来的 App 在 macOS 13 及以上都能运行。
```sh
git clone https://github.com/yizhouyu/shut-awake.git
cd shut-awake
sh scripts/build.sh            # 通用版 build/ShutAwake.app（ARCHS=arm64 只编一个架构，更快）
cp -R build/ShutAwake.app /Applications/
open /Applications/ShutAwake.app
```
自己编译的没有隔离标记（quarantine），macOS 不会拦。免密规则也可以在终端装：`sh /Applications/ShutAwake.app/Contents/Resources/install-sudoers.sh`（移除：`… --uninstall`）。

### macOS 不允许做的事（所以提醒是在锁屏*之后*）

- **任何 App 都拦不住锁屏，也不能让它晚一点。** ⌃⌘Q、「锁定屏幕」菜单、Touch ID / 电源键、触发角都是先锁屏，App 事后才收到「屏幕已锁定」。想提前截住 ⌃⌘Q 只能装一个需要「辅助功能」权限的全局键盘监听，而且其它锁屏方式还是拦不住，不值得。
- **任何 App 都不能在你让 Mac 睡眠之前弹「确定吗？」。** 开着时（`disablesleep 1`）Mac 根本不睡：合盖、睡眠键、苹果菜单 › 睡眠都只是关掉屏幕，系统只通知「屏幕已熄灭」。即使允许睡眠，App 对用户主动的睡眠也只能拖延几秒，不能取消、不能弹框。
- 所以提醒是**锁屏 / 熄屏那一刻的一句语音 + 通知**。想效果最好，去「系统设置 › 通知 › ShutAwake」：打开**允许通知**，样式选**提醒（Alerts，macOS 26 上叫 Persistent）**（不点掉就一直在，解锁后也还在），**显示预览选「始终」**（否则锁屏上只显示「ShutAwake」，看不到内容）。点「关闭合盖不睡」按钮时可能要先解锁。

### 小提示

- 有刘海的 MacBook 上，刘海旁边放不下的菜单栏图标会被 macOS 整个藏起来。现在 ShutAwake 的图标和普通图标一样窄（1.0.2 及以前开着时的橙色「合盖不睡 开」有 145 pt 宽，常常被藏掉）。还是找不到？按住 ⌘ 把它拖到靠右的位置。
- 合盖运行时机器会比较热，**开着时不要放进包里**——这正是菜单里那行红字的意思。
- 状态以菜单栏为准：橙色 = 合盖不睡开着，屏幕图标 = 屏幕常亮开着，空心月亮 = 两个都关。
- <a id="每次开关都要输密码"></a>**每次开关都要输密码？** 说明还没做一次性免密设置（很多人漏掉了，或者选了「只这一次」）。点菜单栏的月亮，选 **「设置免密切换…」**（或菜单顶上那行 ⚠️），输一次密码，以后就不会再问了。所有版本都适用。
- **「已添加登录项」通知每次开盖 / 登录都出现？** 那是同一条通知，不是重新添加。第一次勾「登录时打开」时 macOS 发一条「已添加登录项 /“ShutAwake”将在你登录时自动打开」。它是**提醒（Alert）样式，不点掉就不会消失**，每次解锁都会重新弹在屏幕右上角。把鼠标移到通知上点 **✕（关闭）**，或在通知中心里清掉，之后就不会再出现，「登录时打开」照常有效。重新构建并替换 App 后，macOS 可能会再发一次，同样关掉即可。

### 从 LidAwake 升级

ShutAwake 就是 LidAwake 改名后的版本。macOS 会把它当成一个新 App（新 bundle id `io.github.yizhouyu.shut-awake`），所以别直接拷过去，用升级脚本：

```sh
git clone https://github.com/yizhouyu/shut-awake.git   # 或者在旧的 lid-awake 目录里 git pull
cd shut-awake
sh scripts/build.sh
sh scripts/upgrade-from-lidawake.sh
```

不需要密码。它会：
- **保持现在的开 / 关不变**（状态存在 `pmset` 里，退出 App 不会改它）；
- 退出 LidAwake，删掉它的**登录时打开**和 `/Applications/LidAwake.app`，装好 `/Applications/ShutAwake.app`；原来开着登录时打开的，就给新 App 也打开，然后启动它；
- **免密规则不动**：`/etc/sudoers.d/lid-awake` 允许的还是那两条 `pmset` 命令，照常能用，ShutAwake 也会显示「已安装」。以后再运行一次 `install-sudoers.sh` 会把它改名成 `/etc/sudoers.d/shut-awake`（要输一次密码，可选）。

ShutAwake 第一次启动时会把 LidAwake 的菜单设置搬过来。之后：
- **重新允许通知**：在「“ShutAwake”通知」弹窗上点**允许**，或去「系统设置 › 通知 › ShutAwake」打开**允许通知**（样式和预览按上面说的设）。那里旧的 LidAwake 不用管。
- macOS 会发一条「已添加登录项 — ShutAwake」，点 ✕ 关掉即可。

---

## Development

```sh
sh scripts/build.sh     # -> build/ShutAwake.app (universal arm64 + x86_64, ad-hoc signed)
sh scripts/make-dmg.sh  # -> build/ShutAwake.dmg (the app + an Applications shortcut + a first-open note)
sh scripts/test.sh      # unit tests: pmset parsing, low-battery rule, lock-warning rule, voice choice, setup offer, sudoers rule/scripts (dry run), Keep screen on timing/restore/expiry, menu bar icon states, Dark Screen for Agents (input rule, self-check, lock before restore)
sh scripts/agent-dry-run.sh  # the real app headless with a fake lock: self-check, synthetic input, quit/crash/kill -9 paths
```

Releases: push a tag like `v1.2.0` and `.github/workflows/build.yml` builds the DMG on a macOS runner (version taken from the tag) and attaches it to the GitHub Release as `ShutAwake.dmg`, so the download link above always points at the newest one. Every PR and push to `main` runs the same tests and build and keeps the DMG as a workflow artifact. Release notes start from `packaging/release-notes.md`.

The DMG is only ad-hoc signed (`codesign -s -`), not Developer ID signed or notarized, which is why macOS blocks the first open. A universal build uses two `swift build --triple …` runs joined with `lipo`, because `swift build --arch arm64 --arch x86_64` needs Xcode.

- `Sources/ShutAwakeCore` — pure parsing of `pmset -g` / `pmset -g batt`, the low-battery rule and the once-per-lock warning rule (unit-tested, no AppKit).
- `Sources/ShutAwakeCore/ScreenOn.swift` — Keep screen on: durations, end time, saving / restoring across launches, and which menu bar icon each state gets (unit-tested).
- `Sources/ShutAwake` — the AppKit menu bar app (`ScreenAssertion.swift` holds the IOKit assertion).
- `Sources/ShutAwakeCore/Sudoers.swift` — the sudoers rule and the root script the menu's **Set up password-free toggle…** runs through `do shell script … with administrator privileges` (unit-tested, including a `visudo -cf` check of the rule).
- `scripts/install-sudoers.sh` — the same setup from Terminal (also bundled into the app's `Resources`).
- `scripts/upgrade-from-lidawake.sh` — moves an existing LidAwake install over to ShutAwake (see above).
- `Sources/ShutAwakeCore/AgentMode.swift` — Dark Screen for Agents: which input counts as a person, the checks before it starts, and the state machine that always locks before it restores (unit-tested, including a randomised check of that rule). `Sources/ShutAwake/AgentMode.swift` does the system calls; `Sources/CVirtualDisplay` wraps the private virtual-display classes.
- `scripts/agent-dry-run.sh` — runs the real app headless with a fake lock (nothing turns black, no virtual display, the screen is never locked): the self-check, synthetic input, lock failure, quit (SIGTERM / SIGHUP), crash, hang, `kill -9`, a watchdog that ignores `killall`, another display, and `kill -9` of the app started with `open`.

The lock warning listens for the `com.apple.screenIsLocked` / `screenIsUnlocked` distributed notifications and `NSWorkspace` `screensDidSleep` / `screensDidWake` / session switches. To try it without locking: `pmset displaysleepnow` (with a screen-lock delay set, this only turns the display off; move the mouse to wake it).

How toggling works: the app first runs `sudo -n /usr/bin/pmset -a disablesleep 0|1` (succeeds only with the sudoers rule, never prompts). If that fails and you clicked the menu yourself, it falls back to the macOS admin password dialog. While the rule is missing, it first offers the one-time setup (`SetupOffer`: the first password toggle, once more five password toggles after a "Just this once", then never); "Set up" runs the toggle and the checked install as one root script (`Sudoers.setAndInstallScript`), so there is one password prompt. `scripts/test.sh` runs that script for real against a temp directory with a fake `pmset`. After every change it re-reads `pmset -g`, so the menu bar only ever shows what the system reports.

Debug flags (none of them change power settings): `--render-preview <dir>` (also prints each icon's width), `--render-menu-preview <dir>` (the menu drawn offscreen, light and dark), `--agent-dry-run` (see above; with `--agent-dry-assume-human`, `-ignore-real`, `-fail-blackout`, `-fail-lock`, `-other-display`, `-no-tap`, `-crash-after <sec>`), `--write-iconset <dir>`, `--open-menu-after <sec>`, `--lang zh|en`, `--appearance dark|light`, `--read-only-lid` (refuses every pmset / sudoers change; Keep screen on still works — for test builds and screenshots).

Runs on macOS 13 or later. Building needs macOS 14.5+ with Swift 6 (`xcode-select --install`).

## License

MIT

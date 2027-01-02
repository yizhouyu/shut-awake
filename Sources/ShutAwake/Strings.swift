import Foundation
import ShutAwakeCore

/// UI text. Follows the system language: Chinese if the first preferred language is zh, else English.
enum L {
    static let zh: Bool = {
        // `--lang zh|en` overrides (handy for screenshots); otherwise the system's first preferred language.
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--lang"), i + 1 < args.count { return args[i + 1].hasPrefix("zh") }
        return (Locale.preferredLanguages.first ?? "en").hasPrefix("zh")
    }()

    static func t(_ zhText: String, _ enText: String) -> String { zh ? zhText : enText }

    // Menu bar item: tooltip (two lines) and VoiceOver label (one sentence), per look.
    static func tooltip(lid: SleepState, screen: String) -> String {
        let lidText: String
        switch lid {
        case .on: lidText = t("合盖不睡：开（合上盖子也继续运行）", "ShutAwake: ON (keeps running with the lid closed)")
        case .off: lidText = t("合盖不睡：关（合盖正常睡眠）", "ShutAwake: OFF (closing the lid sleeps normally)")
        case .unknown: lidText = t("合盖不睡：状态未知（读不到 pmset）", "ShutAwake: state unknown (could not read pmset)")
        }
        return lidText + "\n" + screen
    }
    static func accessibility(lid: SleepState, screen: String) -> String {
        let lidText: String
        switch lid {
        case .on: lidText = t("合盖不睡开着", "ShutAwake is on, the Mac keeps running with the lid closed")
        case .off: lidText = t("合盖不睡关着", "ShutAwake is off")
        case .unknown: lidText = t("合盖不睡状态未知", "ShutAwake state unknown")
        }
        return t("ShutAwake：\(lidText)；\(screen)", "ShutAwake: \(lidText); \(screen)")
    }

    /// Captions under each look in the README legend.
    static func lookCaption(_ look: MenuBarLook) -> String {
        switch look {
        case .allOff: return t("都关", "Both off")
        case .lidOnly: return t("合盖不睡", "ShutAwake (lid)")
        case .screenOnly: return t("屏幕常亮", "Keep screen on")
        case .both: return t("两个都开", "Both on")
        case .unknown, .unknownScreenOn: return t("状态未知", "State unknown")
        }
    }

    static var stateOn: String { t("● 合盖不睡：开 — 合上盖子也继续运行", "● ShutAwake: ON — keeps running with the lid closed") }
    static var stateOff: String { t("○ 合盖不睡：关 — 合盖会正常睡眠", "○ ShutAwake: OFF — closing the lid sleeps normally") }
    static var stateUnknown: String { t("? 读不到 pmset 状态（不猜）", "? Could not read pmset state (not guessing)") }

    static var turnOn: String { t("开启合盖不睡", "Turn On") }
    static var turnOff: String { t("关闭合盖不睡", "Turn Off") }

    static func power(_ b: BatteryInfo) -> String {
        let src: String
        switch b.source {
        case .ac: src = t("电源适配器", "AC power")
        case .battery: src = t("电池", "Battery")
        case .ups: src = t("UPS", "UPS")
        case .unknown: src = t("未知", "unknown")
        }
        guard let p = b.percent else { return t("电源：\(src)", "Power: \(src)") }
        let st = b.status.map { " (" + status($0) + ")" } ?? ""
        return t("电源：\(src) · 电量 \(p)%\(st)", "Power: \(src) · battery \(p)%\(st)")
    }

    private static func status(_ s: String) -> String {
        guard zh else { return s }
        switch s.lowercased() {
        case "charged": return "已充满"
        case "charging": return "充电中"
        case "discharging": return "放电中"
        case "finishing charge": return "即将充满"
        case "ac attached": return "已接电源，未充电"
        default: return s
        }
    }

    static var onBatteryWarning: String { t("⚠️ 正在用电池 — 别把它放进包里", "⚠️ On battery — don't put it in a bag") }

    static func autoOff(_ threshold: Int) -> String { t("电量低于 \(threshold)% 时自动关闭（所有开关）", "Auto turn off below \(threshold)% battery (all switches)") }
    static func lastAutoOff(_ time: String, _ percent: Int) -> String {
        t("上次自动关闭：\(time)（电量 \(percent)%）", "Last auto turn-off: \(time) (battery \(percent)%)")
    }

    static var warnOnAway: String { t("开着时锁屏或熄屏就提醒我", "Warn me if I lock or the screen turns off while ON") }
    static var awayTitle: String { t("合盖不睡还开着", "ShutAwake is still ON") }
    static func awayBody(_ b: BatteryInfo) -> String {
        let bat = (b.source == .battery && b.percent != nil)
            ? t("现在用电池（\(b.percent!)%）。", " On battery (\(b.percent!)%).") : ""
        return t("合上盖子 Mac 也不会睡，别放进包里。\(bat)要关掉吗？",
                 "Closing the lid won't sleep the Mac — don't put it in a bag.\(bat) Turn it off?")
    }
    static var awayActionTurnOff: String { t("关闭合盖不睡", "Turn Off") }
    static var awayActionKeepOn: String { t("保持开启", "Keep On") }

    static var openAtLogin: String { t("登录时打开", "Open at Login") }
    static var openAtLoginNeedsApproval: String { t("登录时打开（需在系统设置里允许）", "Open at Login (approve in System Settings)") }

    static var sudoersInstalled: String { t("免密切换：已安装", "Password-free toggle: installed") }
    static var sudoersMissing: String { t("免密切换：未安装（切换时会要密码）", "Password-free toggle: not installed (asks for password)") }
    static var setupSudoers: String { t("设置免密切换…", "Set up password-free toggle…") }
    static var removeSudoers: String { t("移除免密切换…", "Remove password-free toggle…") }
    static var setupPrompt: String {
        t("ShutAwake 要安装免密规则（/etc/sudoers.d/shut-awake），只允许你免密运行 pmset -a disablesleep 0 和 1。只问这一次。",
          "ShutAwake wants to install a password-free rule (/etc/sudoers.d/shut-awake) that lets you run only pmset -a disablesleep 0 and 1 without a password. It asks once.")
    }
    static var removePrompt: String {
        t("ShutAwake 要移除免密规则（/etc/sudoers.d/shut-awake）。之后每次切换都会要密码。",
          "ShutAwake wants to remove its password-free rule (/etc/sudoers.d/shut-awake). Toggling will ask for your password again.")
    }
    // First password toggle: offer the one-time setup before the admin prompt.
    static var offerTitle: String { t("以后开关不再要密码？", "Stop asking for your password?") }
    static var offerBody: String {
        t("输一次密码，以后 ShutAwake 开 / 关都不用再输。它只允许这两条 pmset 命令（pmset -a disablesleep 0 和 1）。\n\n设置好后，低电量自动关闭也才能用。",
          "Enter your password once so ShutAwake can turn on and off without asking again. It only allows these two pmset commands (pmset -a disablesleep 0 and 1).\n\nIt also lets the low-battery auto turn-off work.")
    }
    static var offerSetUp: String { t("设置（推荐）", "Set up (recommended)") }
    static var offerJustOnce: String { t("只这一次", "Just this once") }
    static func setAndInstallPrompt(on: Bool) -> String {
        on ? t("ShutAwake 要开启「合盖不睡」，并安装免密规则（/etc/sudoers.d/shut-awake），以后开关不再要密码。规则只允许 pmset -a disablesleep 0 和 1。",
               "ShutAwake wants to turn ON and install its password-free rule (/etc/sudoers.d/shut-awake), so it won't ask again. The rule allows only pmset -a disablesleep 0 and 1.")
           : t("ShutAwake 要关闭「合盖不睡」，并安装免密规则（/etc/sudoers.d/shut-awake），以后开关不再要密码。规则只允许 pmset -a disablesleep 0 和 1。",
               "ShutAwake wants to turn OFF and install its password-free rule (/etc/sudoers.d/shut-awake), so it won't ask again. The rule allows only pmset -a disablesleep 0 and 1.")
    }

    // Menu, while the rule is missing.
    static var setupNudge: String { t("⚠️ 每次开关都要输密码 — 设置一次就好…", "⚠️ Asks for your password each time — Set up once…") }
    static var setupNudgeNote: String { t("不设置的话，低电量自动关闭也用不了", "Without it, the low-battery auto turn-off can't work") }

    static var setupDoneTitle: String { t("免密切换已设置好", "Password-free toggle is set up") }
    static var setupDoneBody: String {
        t("以后开 / 关都不会再要密码，电量低时也能自动关闭。\n\n规则只允许 /usr/bin/pmset -a disablesleep 0 和 1。想移除就在菜单里点「移除免密切换…」。",
          "Turning it on or off won't ask for a password any more, and the low-battery auto turn-off works.\n\nThe rule allows only /usr/bin/pmset -a disablesleep 0 and 1. To remove it, choose \"Remove password-free toggle…\" in the menu.")
    }
    static var setupUnverifiedBody: String {
        t("规则文件装好了，但 sudo -n 还不接受它，所以切换时仍会要密码。",
          "The rule file is installed, but sudo -n does not accept it yet, so toggling will still ask for a password.")
    }
    static var setupFailedTitle: String { t("没能设置免密切换", "Could not set up the password-free toggle") }
    static var removeFailedTitle: String { t("没能移除免密切换", "Could not remove the password-free toggle") }
    static func unsafeUserName(_ name: String) -> String {
        t("用户名「\(name)」含有不常见的字符，不写进 sudoers。", "The user name '\(name)' has unusual characters, so it is not written into sudoers.")
    }

    // MARK: Keep screen on

    static var screenHeader: String { t("屏幕常亮", "Keep screen on") }
    static var screenTurnOn: String { t("开启屏幕常亮", "Keep Screen On") }
    static var screenTurnOff: String { t("关闭屏幕常亮", "Stop Keeping Screen On") }
    static var screenChange: String { t("换个时长", "Change Duration") }
    static var screenNote: String {
        t("只管开着盖子的时候；合上盖子屏幕本来就会黑", "Only while the lid is open; closing the lid turns the screen off anyway")
    }

    static func duration(_ d: ScreenOnDuration) -> String {
        switch d {
        case .always: return t("一直开（直到关掉）", "Until I turn it off")
        case .minutes30: return t("30 分钟", "30 minutes")
        case .hour1: return t("1 小时", "1 hour")
        case .hours2: return t("2 小时", "2 hours")
        case .hours5: return t("5 小时", "5 hours")
        }
    }

    /// "1 小时 5 分" / "1 h 5 min"
    static func minutes(_ m: Int) -> String {
        let h = m / 60, mm = m % 60
        if h == 0 { return t("\(mm) 分钟", "\(mm) min") }
        if mm == 0 { return t("\(h) 小时", "\(h) h") }
        return t("\(h) 小时 \(mm) 分", "\(h) h \(mm) min")
    }

    /// "14:30", "明天 01:30" / "2:30 PM", "tomorrow 1:30 AM"
    static func clock(_ d: Date, now: Date) -> String {
        let f = DateFormatter()
        f.locale = zh ? Locale(identifier: "zh_CN") : Locale.current   // English keeps the system's 12/24-hour choice
        f.dateStyle = .none
        f.timeStyle = .short
        let time = f.string(from: d)
        if Calendar.current.isDate(d, inSameDayAs: now) { return time }
        return t("明天 \(time)", "tomorrow \(time)")
    }

    /// The details after "Keep screen on: ON — ".
    static func screenDetail(_ s: ScreenOnSession, now: Date) -> String {
        guard let end = s.endsAt, let m = s.remainingMinutes(now: now) else {
            return t("一直开，直到关掉或退出 App", "until you turn it off or quit")
        }
        return t("还剩 \(minutes(m))，\(clock(end, now: now)) 结束", "\(minutes(m)) left, ends \(clock(end, now: now))")
    }

    static func screenStateOn(_ s: ScreenOnSession, now: Date) -> String {
        t("● 屏幕常亮：开 — \(screenDetail(s, now: now))", "● Keep screen on: ON — \(screenDetail(s, now: now))")
    }
    static var screenStateOff: String { t("○ 屏幕常亮：关 — 屏幕按系统设置熄灭", "○ Keep screen on: OFF — the screen dims as usual") }
    static func screenStateFailed(_ code: Int32) -> String {
        t("○ 屏幕常亮：关 — 没能开启（系统返回 \(hex(code))）", "○ Keep screen on: OFF — macOS refused (\(hex(code)))")
    }
    private static func hex(_ code: Int32) -> String { String(format: "0x%08x", UInt32(bitPattern: code)) }

    // For the menu bar tooltip / VoiceOver label.
    static func screenShort(_ s: ScreenOnSession?, now: Date) -> String {
        guard let s else { return t("屏幕常亮：关", "Keep screen on: OFF") }
        return t("屏幕常亮：开（\(screenDetail(s, now: now))）", "Keep screen on: ON (\(screenDetail(s, now: now)))")
    }

    static var screenFailedTitle: String { t("没能开启屏幕常亮", "Could not keep the screen on") }
    static func screenFailedBody(_ code: Int32) -> String {
        t("macOS 没有接受防止熄屏的请求（\(hex(code))）。屏幕常亮仍是关的。", "macOS did not accept the request to keep the display awake (\(hex(code))). Keep screen on is still OFF.")
    }
    static func screenLowBatteryTitle(_ p: Int) -> String {
        t("电量 \(p)%，低于 \(SafetyPolicy.defaultThreshold)%", "Battery \(p)%, below \(SafetyPolicy.defaultThreshold)%")
    }
    static var screenLowBatteryBody: String {
        t("「\(autoOff(SafetyPolicy.defaultThreshold))」开着，所以现在用电池时不开屏幕常亮。插上电源，或先在菜单里取消勾选那一项。",
          "\"\(autoOff(SafetyPolicy.defaultThreshold))\" is on, so Keep screen on won't start on battery now. Plug in, or untick that item in the menu first.")
    }

    static func notifScreenAutoOffTitle(_ p: Int) -> String { t("电量 \(p)%：已自动关闭屏幕常亮", "Battery \(p)%: Keep screen on turned OFF") }
    static var notifScreenAutoOffBody: String { t("屏幕会按系统设置熄灭。插上电源后可以再开。", "The screen dims and sleeps as usual again. Turn it back on after plugging in.") }
    static func notifBothAutoOffTitle(_ p: Int) -> String { t("电量 \(p)%：已自动关闭合盖不睡和屏幕常亮", "Battery \(p)%: ShutAwake and Keep screen on turned OFF") }
    static var notifBothAutoOffBody: String { t("合上盖子会正常睡眠，屏幕也会按系统设置熄灭。插上电源后可以再开。", "Closing the lid sleeps normally and the screen dims as usual again. Turn them back on after plugging in.") }

    // MARK: Dark screen for agents

    static var agentToggle: String { t("黑屏留给 agent", "Dark Screen for Agents") }
    static var agentNote: String {
        t("屏幕黑着，agent 照常用；有人碰键盘、触控板或开盖就锁屏", "Agents keep working on a black screen; a touch or opening the lid locks it")
    }
    static var agentArming: String {
        t("10 秒后变黑 — 别碰键盘和触控板；现在合上盖子也行", "Going black in 10 s — hands off; you can close the lid now")
    }
    static var agentNeedsLid: String {
        t("合盖后还要接着用，请同时开「合盖不睡」", "To keep working with the lid closed, turn ShutAwake on too")
    }
    static var agentNoVirtualDisplay: String {
        t("这台 Mac 建不了虚拟显示器：只能开着盖子用", "No virtual display on this Mac: works with the lid open only")
    }
    static var inputKeyboard: String { t("键盘", "keyboard") }
    static var inputTrackpad: String { t("触控板", "trackpad") }
    static var inputPointer: String { t("鼠标或触控板", "mouse or trackpad") }

    static func agentTrigger(_ tr: AgentTrigger) -> String {
        switch tr {
        case .humanInput(let kind): return t("有人碰了\(kind)", "someone used the \(kind)")
        case .lidOpened: return t("打开了盖子", "the lid was opened")
        case .listenerStopped: return t("没法再发现有人碰", "ShutAwake could no longer notice a touch")
        case .lowBattery(let p): return t("电量 \(p)%", "battery \(p)%")
        case .appQuitting: return t("退出了 App", "the app quit")
        case .blackoutFailed: return t("屏幕没能变黑", "the screen could not be made black")
        case .displayAdded: return t("接上了别的显示器", "another display was connected")
        case .watchdogStopped: return t("ShutAwake 的保护进程停了", "ShutAwake's safety helper stopped")
        case .systemSleep: return t("Mac 要睡眠", "the Mac was going to sleep")
        }
    }

    /// The menu line after the mode ended, e.g. "上次：14:02 有人碰了键盘，已锁屏".
    static func agentLast(_ time: String, _ o: AgentOutcome) -> String? {
        switch o {
        case .lockedAndRestored(let tr): return t("上次：\(time) \(agentTrigger(tr))，已锁屏", "Last: \(time), \(agentTrigger(tr)) — locked")
        case .lockFailed(let tr): return t("上次：\(time) \(agentTrigger(tr))，没能锁屏，保持黑屏", "Last: \(time), \(agentTrigger(tr)) — could not lock, kept black")
        case .endedByOtherLock: return t("上次：\(time) 屏幕被锁上，已结束", "Last: \(time), the screen was locked — ended")
        case .cancelled, .refused: return nil
        }
    }

    static func agentNotifTitle(_ o: AgentOutcome) -> String {
        switch o {
        case .lockFailed: return t("没能锁屏", "Could not lock the screen")
        default: return t("黑屏留给 agent：已锁屏", "Dark Screen for Agents: locked")
        }
    }
    static func agentNotifBody(_ o: AgentOutcome) -> String {
        switch o {
        case .lockFailed(let tr):
            return t("\(agentTrigger(tr))，但 macOS 没有锁屏。屏幕保持黑着、已关屏，还在重试。按 ⌃⌘Q 或电源键（Touch ID）锁一下，屏幕就会恢复。",
                     "\(agentTrigger(tr)), but macOS did not lock. The screen stays black with the display off, and it keeps trying. Lock by hand (⌃⌘Q or the power / Touch ID key) to get the screen back.")
        case .lockedAndRestored(let tr):
            return t("\(agentTrigger(tr))，所以锁了屏，屏幕已恢复。", "\(agentTrigger(tr)), so the screen was locked and restored.")
        default: return ""
        }
    }

    static func agentRefusalTitle(_ r: AgentRefusal) -> String {
        switch r {
        case .inputMonitoringMissing: return t("需要「输入监控」权限", "Input Monitoring is needed")
        default: return t("没有开启黑屏留给 agent", "Dark Screen for Agents did not start")
        }
    }
    static func agentRefusalBody(_ r: AgentRefusal) -> String {
        switch r {
        case .inputMonitoringMissing:
            return t("ShutAwake 要靠它发现有人碰了键盘或触控板，才能马上锁屏；它只看有没有人碰，不记录按了什么。\n\n点「打开设置」，在「输入监控」里打开 ShutAwake，再选一次这个开关。",
                     "ShutAwake uses it to notice a touch on the keyboard or trackpad so it can lock at once; it only sees that something was touched, never what was typed.\n\nClick Open Settings, turn on ShutAwake under Input Monitoring, then choose this item again.")
        case .listenerNotRunning:
            return t("「输入监控」开着，但 ShutAwake 现在听不到键盘和触控板。请在「系统设置 › 隐私与安全性 › 输入监控」里把 ShutAwake 关掉再打开，然后重试。",
                     "Input Monitoring is on, but ShutAwake can't hear the keyboard and trackpad right now. Turn ShutAwake off and on again in System Settings › Privacy & Security › Input Monitoring, then try again.")
        case .noHumanInputSeen:
            return t("没认出你刚才那一下点击，说明 ShutAwake 可能发现不了有人碰，所以为了安全没有开启。请在「系统设置 › 隐私与安全性 › 输入监控」里把 ShutAwake 关掉再打开，然后重试。",
                     "ShutAwake didn't see the click you just made, so it might not notice a touch either, and it stayed off to be safe. Turn ShutAwake off and on again in System Settings › Privacy & Security › Input Monitoring, then try again.")
        case .lockUnavailable:
            return t("这个 macOS 版本上找不到锁屏的方法，没法保证有人碰就锁屏，所以不能开启。",
                     "ShutAwake can't find a way to lock the screen on this version of macOS, so it can't promise to lock on a touch and won't start.")
        case .screenLocked:
            return t("屏幕现在锁着。解锁后再开。", "The screen is locked. Unlock it, then turn this on.")
        case .otherDisplay:
            return t("接着别的显示器（外接、隔空播放或随航）。只有内建屏幕能变黑，别的屏幕会照常显示桌面，所以没有开启。先断开它再开。",
                     "Another display is connected (external, AirPlay or Sidecar). Only the built-in screen can be made black; the other one would keep showing the desktop, so this stayed off. Disconnect it first.")
        case .lowBattery(let p):
            return t("电量 \(p)%，低于 \(SafetyPolicy.defaultThreshold)%。插上电源再开，或在菜单里取消勾选「\(autoOff(SafetyPolicy.defaultThreshold))」。",
                     "Battery \(p)%, below \(SafetyPolicy.defaultThreshold)%. Plug in first, or untick \"\(autoOff(SafetyPolicy.defaultThreshold))\" in the menu.")
        }
    }
    static var openSettings: String { t("打开设置", "Open Settings") }
    static var cancel: String { t("取消", "Cancel") }

    static var quitNote: String { t("退出 App：合盖不睡不变；屏幕常亮会停，下次打开时恢复", "Quitting keeps ShutAwake as it is; Keep screen on stops until reopened") }
    static var quit: String { t("退出 ShutAwake", "Quit ShutAwake") }

    static func adminPrompt(on: Bool) -> String {
        on ? t("ShutAwake 要开启「合盖不睡」（pmset -a disablesleep 1）。", "ShutAwake wants to turn ON: keep the Mac running with the lid closed (pmset -a disablesleep 1).")
           : t("ShutAwake 要关闭「合盖不睡」（pmset -a disablesleep 0）。", "ShutAwake wants to turn OFF: closing the lid sleeps normally (pmset -a disablesleep 0).")
    }

    static var toggleFailedTitle: String { t("没能切换", "Could not change the setting") }
    static func toggleFailedBody(_ detail: String) -> String {
        t("pmset 现在的状态仍以菜单栏显示为准。\n\n\(detail)", "The menu bar still shows the real pmset state.\n\n\(detail)")
    }

    static func notifAutoOffTitle(_ p: Int) -> String { t("电量 \(p)%：已自动关闭合盖不睡", "Battery \(p)%: ShutAwake turned OFF") }
    static var notifAutoOffBody: String { t("合上盖子会正常睡眠了。插上电源后可以再开。", "Closing the lid sleeps normally again. Turn it back on after plugging in.") }
    static func notifAutoOffFailedTitle(_ p: Int) -> String { t("电量 \(p)%：没能自动关闭合盖不睡", "Battery \(p)%: could not turn ShutAwake OFF") }
    static var notifAutoOffFailedBody: String { t("未安装免密规则，无人值守时不会弹密码框。请插上电源或手动关闭；在菜单里点「设置免密切换…」后就能自动关闭。", "The password-free rule is not installed and no password prompt is shown unattended. Plug in or turn it off manually; choose \"Set up password-free toggle…\" in the menu so this works next time.") }
}

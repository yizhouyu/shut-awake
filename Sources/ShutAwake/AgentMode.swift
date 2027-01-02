import AppKit
import CoreGraphics
import CVirtualDisplay
import IOKit
import IOKit.hid
import IOKit.ps
import IOKit.pwr_mgt
import ShutAwakeCore

// "Dark screen for agents" — the system side. The decisions live in ShutAwakeCore.AgentModeMachine.
//
// Private interfaces used (each looked up at run time; if one is missing the app still runs):
//   SACLockScreenImmediate   (login.framework)       lock now, same as ⌃⌘Q. Missing → the mode refuses to start.
//   DisplayServicesGet/SetBrightness (DisplayServices) lowest brightness while dark. Missing → gamma only.
//   CGVirtualDisplay*        (CoreGraphics)          keeps the desktop alive with the lid closed. Missing →
//                                                    the mode works with the lid open only (menu says so).
// Public: CGEventTap (listen-only), CGSetDisplayTransferByTable, IOPM assertions, CGSessionCopyCurrentDictionary.

enum AgentDry {
    /// `--agent-dry-run`: fake lock, nothing turns black, no virtual display, no display sleep.
    static let on = CommandLine.arguments.contains("--agent-dry-run")
    static let assumeHuman = on && CommandLine.arguments.contains("--agent-dry-assume-human")
    static let ignoreReal = on && CommandLine.arguments.contains("--agent-dry-ignore-real")
    static let failBlackout = on && CommandLine.arguments.contains("--agent-dry-fail-blackout")
    static let failLock = on && CommandLine.arguments.contains("--agent-dry-fail-lock")
    static let otherDisplay = on && CommandLine.arguments.contains("--agent-dry-other-display")
    /// Pretend the listener runs (when launched with `open`, the app has no Input Monitoring of its own).
    static let noTap = on && CommandLine.arguments.contains("--agent-dry-no-tap")
    nonisolated(unsafe) static var fakeLocked = false
}

/// Seconds since boot, not counting sleep: immune to clock changes (NTP, time zone, the owner's settings).
enum AgentClock {
    static func now() -> Date { Date(timeIntervalSinceReferenceDate: ProcessInfo.processInfo.systemUptime) }
}

enum PrivateAPI {
    typealias LockFn = @convention(c) () -> Int32
    typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    static let lockFn: LockFn? = {
        for path in ["/System/Library/PrivateFrameworks/login.framework/Versions/A/login",
                     "/System/Library/PrivateFrameworks/login.framework/login"] {
            if let h = dlopen(path, RTLD_NOW), let s = dlsym(h, "SACLockScreenImmediate") { return unsafeBitCast(s, to: LockFn.self) }
        }
        return nil
    }()
    nonisolated(unsafe) private static let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    static let getBrightness: GetBrightnessFn? = ds.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: GetBrightnessFn.self) }
    static let setBrightness: SetBrightnessFn? = ds.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: SetBrightnessFn.self) }

    static var lockAvailable: Bool { AgentDry.on || lockFn != nil }

    /// Async-signal-safe enough for the crash handler: one C call.
    static func lockNow() -> Int32 {
        if AgentDry.on { AgentDry.fakeLocked = !AgentDry.failLock; return 0 }
        return lockFn?() ?? -1
    }

    static func brightness(_ d: CGDirectDisplayID) -> Float? {
        var v: Float = -1
        guard let f = getBrightness, f(d, &v) == 0, v >= 0 else { return nil }
        return v
    }
}

enum SystemReading {
    static func lidClosed() -> Bool? {
        let svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard svc != 0 else { return nil }
        defer { IOObjectRelease(svc) }
        guard let v = IORegistryEntryCreateCFProperty(svc, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else { return nil }
        return (v as? Bool) ?? (v as? NSNumber)?.boolValue
    }

    static func screenLocked() -> Bool {
        if AgentDry.on { return AgentDry.fakeLocked }
        let d = CGSessionCopyCurrentDictionary() as? [String: Any] ?? [:]
        guard let v = d["CGSSessionScreenIsLocked"] else { return false }
        return (v as? Bool) ?? (v as? NSNumber)?.boolValue ?? true
    }

    static func onlineDisplays() -> [CGDirectDisplayID] {
        var n: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 32)
        CGGetOnlineDisplayList(32, &ids, &n)
        return Array(ids.prefix(Int(n)))
    }

    static func builtinDisplay() -> CGDirectDisplayID? {
        onlineDisplays().first { CGDisplayIsBuiltin($0) != 0 }
    }

    /// ShutAwake's own virtual display (vendor "SA", model 1), also before its id is known.
    static func isOurs(_ d: CGDirectDisplayID) -> Bool {
        CGDisplayVendorNumber(d) == AgentModeController.virtualVendor && CGDisplayModelNumber(d) == AgentModeController.virtualProduct
    }

    /// Every online display a person could look at: all but ShutAwake's virtual one.
    static func visibleDisplays() -> [CGDirectDisplayID] { onlineDisplays().filter { !isOurs($0) } }

    /// Any display other than the built-in one and ours (external, AirPlay, Sidecar, other virtual ones).
    static func otherDisplayOnline() -> Bool {
        if AgentDry.on { return AgentDry.otherDisplay }
        return visibleDisplays().contains { CGDisplayIsBuiltin($0) == 0 }
    }

    static var inputMonitoringGranted: Bool { IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted }

    /// Power source and charge straight from IOKit (cheap enough for the 5-per-second tick; pmset is not).
    static func battery() -> BatteryInfo {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return BatteryInfo(source: .unknown, percent: nil, status: nil) }
        let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        let source: PowerSource = type == kIOPMACPowerKey ? .ac : type == kIOPMBatteryPowerKey ? .battery : type == kIOPMUPSPowerKey ? .ups : .unknown
        var pct: Int?
        if let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] {
            for ps in list {
                if let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                   let cur = d[kIOPSCurrentCapacityKey] as? Int, let mx = d[kIOPSMaxCapacityKey] as? Int, mx > 0 { pct = cur * 100 / mx }
            }
        }
        return BatteryInfo(source: source, percent: pct, status: nil)
    }
}

// MARK: - Listening for a real person

/// Listen-only CGEventTap at the HID level. Sees built-in and external keyboards, trackpads and mice;
/// tells real hardware (source pid 0) from anything a process posted (see AgentInput).
@MainActor
final class HumanInputListener {
    var onHuman: ((String) -> Void)?
    private(set) var lastHuman: Date?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?

    var isRunning: Bool { AgentDry.noTap || (tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false) }

    /// macOS may disable a tap for a moment (timeout); turn it back on before calling it stopped.
    func ensureRunning() -> Bool {
        if let t = tap, !CGEvent.tapIsEnabled(tap: t) { CGEvent.tapEnable(tap: t, enable: true) }
        return isRunning
    }

    /// Never prompts: only starts when Input Monitoring is already granted.
    @discardableResult
    func start() -> Bool {
        if isRunning { return true }
        stop()
        guard SystemReading.inputMonitoringGranted else { return false }
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        let callback: CGEventTapCallBack = { _, type, event, info in
            guard let info else { return Unmanaged.passUnretained(event) }
            let raw = type.rawValue
            let pid = event.getIntegerValueField(.eventSourceUnixProcessID)
            MainActor.assumeIsolated {
                let me = Unmanaged<HumanInputListener>.fromOpaque(info).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let t = me.tap { CGEvent.tapEnable(tap: t, enable: true) }
                    NSLog("ShutAwake: agent mode — input listener re-enabled")
                    return
                }
                let human = AgentInput.isHuman(eventType: raw, sourcePID: pid)
                if AgentDry.on, pid != 0 { print("{\"event\":\"input\",\"type\":\(raw),\"pid\":\(pid),\"human\":\(human)}"); fflush(stdout) }
                guard human else { return }
                if AgentDry.ignoreReal { return }
                me.lastHuman = AgentClock.now()
                me.onHuman?(HumanInputListener.kind(raw))
            }
            return Unmanaged.passUnretained(event)
        }
        guard let t = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .listenOnly,
                                        eventsOfInterest: CGEventMask.max, callback: callback, userInfo: ctx) else { return false }
        tap = t
        let src = CFMachPortCreateRunLoopSource(nil, t, 0)
        source = src
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return isRunning
    }

    func stop() {
        if let t = tap { CGEvent.tapEnable(tap: t, enable: false); CFMachPortInvalidate(t) }
        if let s = source { CFRunLoopRemoveSource(CFRunLoopGetMain(), s, .commonModes) }
        tap = nil
        source = nil
    }

    static func kind(_ raw: UInt32) -> String {
        switch raw {
        case 10, 11, 12, 14: return L.inputKeyboard
        case 29, 30, 31, 32, 33, 34: return L.inputTrackpad
        default: return L.inputPointer
        }
    }
}

// MARK: - Black screen (gamma table + lowest brightness)

/// The brightness to put back, kept on disk while dark: if ShutAwake and its watchdog both die
/// (`killall -9 ShutAwake`), the next launch puts it back.
enum BrightnessMarker {
    private static let key = "agentSavedBrightness"
    static func save(_ b: Float) { if !AgentDry.on { UserDefaults.standard.set(b, forKey: key) } }
    static func clear() { if !AgentDry.on { UserDefaults.standard.removeObject(forKey: key) } }
    static var pending: Float? {
        guard !AgentDry.on, UserDefaults.standard.object(forKey: key) != nil else { return nil }
        return UserDefaults.standard.float(forKey: key)
    }
    /// Only while the mode is off. Leaves the marker when the built-in screen is not there (lid closed).
    static func restoreIfPending() {
        guard let b = pending else { return }
        if put(b) { clear(); NSLog("ShutAwake: agent mode — brightness put back") }
    }

    /// Sets the built-in screen's brightness and reads it back. False when the screen is off (lid closed).
    static func put(_ b: Float) -> Bool {
        guard let d = SystemReading.builtinDisplay(), let set = PrivateAPI.setBrightness, set(d, b) == 0,
              let now = PrivateAPI.brightness(d) else { return false }
        return abs(now - b) < 0.05
    }
}

enum Gamma {
    /// Sets the display's transfer table to all zeros and reads it back; true only when it reads as black.
    static func zero(_ d: CGDirectDisplayID) -> Bool {
        let z = [CGGammaValue](repeating: 0, count: 256)
        guard CGSetDisplayTransferByTable(d, 256, z, z, z) == .success else { return false }
        var r = [CGGammaValue](repeating: 1, count: 256), g = r, b = r
        var n: UInt32 = 0
        guard CGGetDisplayTransferByTable(d, 256, &r, &g, &b, &n) == .success, n > 0 else { return false }
        let m = max(r.prefix(Int(n)).max() ?? 1, g.prefix(Int(n)).max() ?? 1, b.prefix(Int(n)).max() ?? 1)
        return m < 0.02
    }
}

@MainActor
final class Blackout {
    /// Displays made black (the built-in one and any other a person could see).
    private(set) var displays: Set<CGDirectDisplayID> = []
    private(set) var savedBrightness: Float?
    private var dryOn = false

    var isOn: Bool { !displays.isEmpty || dryOn }

    /// True when every display a person could see now reads back as black. On false nothing stays changed.
    /// False too when there is none (lid closed): nothing to do until one appears.
    func apply() -> Bool {
        if AgentDry.on { dryOn = !AgentDry.failBlackout; return dryOn }
        let ds = SystemReading.visibleDisplays()
        guard !ds.isEmpty else { return false }
        for d in ds where !Gamma.zero(d) { CGDisplayRestoreColorSyncSettings(); return false }
        displays = Set(ds)
        if let b = SystemReading.builtinDisplay(), let v = PrivateAPI.brightness(b) {   // unknown: gamma alone, never a 0 we can't undo
            savedBrightness = v
            BrightnessMarker.save(v)
            _ = PrivateAPI.setBrightness?(b, 0)
        }
        return true
    }

    /// Every tick while dark. A display may have appeared (lid opened, monitor plugged in), changed id,
    /// or had its table reset (Night Shift, True Tone, another app). False = one is there and could not
    /// be made black again.
    func reassert() -> Bool {
        if AgentDry.on { return dryOn }
        guard !displays.isEmpty else { return true }
        let ds = SystemReading.visibleDisplays()
        displays.formUnion(ds)
        var ok = true
        for d in ds where !Gamma.zero(d) { ok = false }
        if savedBrightness != nil, let b = SystemReading.builtinDisplay(), let v = PrivateAPI.brightness(b), v > 0.01 {
            _ = PrivateAPI.setBrightness?(b, 0)
        }
        return ok
    }

    /// Only after the lock is confirmed.
    func restore() {
        dryOn = false
        guard !displays.isEmpty else { return }
        CGDisplayRestoreColorSyncSettings()
        // With the lid closed the panel is off and this fails: the marker stays, and the brightness is put
        // back when the built-in screen returns (display change), when the menu opens, or at the next launch.
        if let b = savedBrightness, BrightnessMarker.put(b) { BrightnessMarker.clear() }
        displays = []
        savedBrightness = nil
    }
}

// MARK: - Crash safety

enum AgentCrashState {
    nonisolated(unsafe) static var active = false

    /// On a crash: ask for the lock and die. Nothing is restored here — macOS puts the colours back when
    /// the process ends, and the watchdog makes the screen black again at once and restores only after
    /// the lock shows.
    static func installCrashHandlers() {
        for sig in [SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGABRT, SIGTRAP] {
            signal(sig) { s in
                if AgentCrashState.active {
                    _ = PrivateAPI.lockNow()
                    if AgentDry.on { let m = "{\"event\":\"crash_locked\"}\n"; _ = m.withCString { write(1, $0, strlen($0)) } }
                }
                signal(s, SIG_DFL)
                raise(s)
            }
        }
    }
}

/// A child process that stands guard while the mode is on. ShutAwake talks to it over its stdin:
///   "h"      heartbeat (every tick)
///   "b <v>"  the screen is black; brightness to put back is v
///   "c"      cleaned up after a confirmed lock: exit quietly
/// If the pipe closes without "c" (ShutAwake crashed, was killed, even kill -9, or quit before the lock
/// showed), it takes over: black screen again, lock, display off after 2 s, retry, and restore only once
/// the screen is locked. If heartbeats stop for 5 s (ShutAwake hung), it locks.
/// It ignores SIGTERM / SIGINT / SIGHUP, so `killall ShutAwake` can't quietly end it; only kill -9 can.
enum AgentWatchdog {
    final class Handle {
        let process: Process
        private let pipe: Pipe
        private var open = true
        init(process: Process, pipe: Pipe) {
            self.process = process
            self.pipe = pipe
            let fd = pipe.fileHandleForWriting.fileDescriptor
            _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)   // a stuck watchdog must never block the app
        }
        var isRunning: Bool { process.isRunning }
        /// A dead reader just makes the write fail (SIGPIPE is ignored).
        func send(_ line: String) {
            guard open else { return }
            let fd = pipe.fileHandleForWriting.fileDescriptor
            _ = (line + "\n").withCString { write(fd, $0, strlen($0)) }
        }
        func finish() { send("c"); open = false; try? pipe.fileHandleForWriting.close() }
    }

    static func spawn() -> Handle? {
        guard let exe = Bundle.main.executablePath else { return nil }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = ["--agent-watchdog", "\(getpid())"] + (AgentDry.on ? ["--agent-dry-run"] : [])
        let pipe = Pipe()
        p.standardInput = pipe
        do { try p.run() } catch { NSLog("ShutAwake: agent watchdog did not start: %@", "\(error)"); return nil }
        return Handle(process: p, pipe: pipe)
    }

    private static func say(_ event: String) {
        if AgentDry.on { print("{\"event\":\"\(event)\"}"); fflush(stdout) } else { NSLog("ShutAwake watchdog: %@", event) }
    }

    /// Signals that would end a process by default (besides the uncatchable SIGKILL / SIGSTOP and the
    /// crash signals). The app turns them into a normal quit (lock first); the watchdog ignores them.
    static let quitSignals: [Int32] = [SIGTERM, SIGINT, SIGHUP, SIGQUIT, SIGUSR1, SIGUSR2, SIGALRM, SIGVTALRM, SIGPROF, SIGXCPU, SIGXFSZ]

    /// `ShutAwake --agent-watchdog <pid>`.
    static func run(args: [String]) -> Never {
        for s in AgentWatchdog.quitSignals { signal(s, SIG_IGN) }
        signal(SIGPIPE, SIG_IGN)
        setsid()   // its own session: not ended with ShutAwake's process group
        let parent = pid_t(args.first.flatMap { Int32($0) } ?? 0)
        guard parent > 1 else { exit(2) }
        var brightness: Float? = BrightnessMarker.pending
        let kq = kqueue()
        var evs = [kevent(ident: UInt(parent), filter: Int16(EVFILT_PROC), flags: UInt16(EV_ADD), fflags: NOTE_EXIT, data: 0, udata: nil),
                   kevent(ident: 0, filter: Int16(EVFILT_READ), flags: UInt16(EV_ADD), fflags: 0, data: 0, udata: nil)]
        kevent(kq, &evs, 2, nil, 0, nil)
        if kill(parent, 0) != 0 { takeOver(brightness) }
        var lastBeat = ProcessInfo.processInfo.systemUptime
        var hangLockedAt: Double?
        var pending = ""
        var buf = [UInt8](repeating: 0, count: 4096)
        while true {
            var out = [kevent(), kevent()]
            var ts = timespec(tv_sec: 1, tv_nsec: 0)
            let n = kevent(kq, nil, 0, &out, 2, &ts)
            var parentGone = false
            for e in out.prefix(max(0, Int(n))) {
                if e.filter == Int16(EVFILT_PROC) { parentGone = true; continue }
                let r = read(0, &buf, buf.count)
                if r <= 0 { parentGone = true; continue }
                pending += String(decoding: buf.prefix(r), as: UTF8.self)
                while let nl = pending.firstIndex(of: "\n") {
                    let line = String(pending[..<nl])
                    pending.removeSubrange(...nl)
                    if line == "c" { exit(0) }
                    if line == "h" { lastBeat = ProcessInfo.processInfo.systemUptime; hangLockedAt = nil }
                    if line.hasPrefix("b "), let v = Float(line.dropFirst(2)), v >= 0 { brightness = v }
                }
            }
            if parentGone { takeOver(brightness) }
            // No heartbeat for 5 s: ShutAwake hangs (it still holds the black screen). Lock, and keep asking.
            let t = ProcessInfo.processInfo.systemUptime
            if t - lastBeat >= 5, !SystemReading.screenLocked(), t - (hangLockedAt ?? -100) >= AgentModeMachine.lockRetry {
                if hangLockedAt == nil { say("watchdog_hang_locked") }
                hangLockedAt = t
                _ = PrivateAPI.lockNow()
            }
        }
    }

    /// ShutAwake is gone without a clean finish.
    private static func takeOver(_ brightness: Float?) -> Never {
        if AgentDry.on {
            _ = PrivateAPI.lockNow()
            say("watchdog_locked_and_restored")
            exit(0)
        }
        let saved = brightness ?? BrightnessMarker.pending ?? SystemReading.builtinDisplay().flatMap { PrivateAPI.brightness($0) }
        func black() {
            for d in SystemReading.visibleDisplays() { _ = Gamma.zero(d) }   // macOS reset them when ShutAwake died
            if saved != nil, let b = SystemReading.builtinDisplay() { _ = PrivateAPI.setBrightness?(b, 0) }
        }
        black()
        _ = PrivateAPI.lockNow()
        let start = ProcessInfo.processInfo.systemUptime
        var lastLock = start, lockedSince: Double?, slept = false
        while true {
            usleep(200_000)
            let now = ProcessInfo.processInfo.systemUptime
            if SystemReading.screenLocked() {
                lockedSince = lockedSince ?? now
                if now - lockedSince! >= AgentModeMachine.lockSettle { break }
                continue
            }
            lockedSince = nil
            black()
            if !slept, now - start >= AgentModeMachine.lockTimeout { slept = true; Power.run("/usr/bin/pmset", ["displaysleepnow"]) }
            if now - lastLock >= AgentModeMachine.lockRetry { lastLock = now; _ = PrivateAPI.lockNow() }
        }
        CGDisplayRestoreColorSyncSettings()
        say("watchdog_locked_and_restored")
        // Brightness can only be set while the built-in screen is on: with the lid closed, wait for it.
        if let b = saved, PrivateAPI.setBrightness != nil {
            while SystemReading.builtinDisplay() == nil { sleep(1) }   // ends with the session at the latest
            for _ in 0..<5 { if BrightnessMarker.put(b) { BrightnessMarker.clear(); break }; sleep(1) }
        }
        exit(0)
    }
}

// MARK: - The controller

@MainActor
final class AgentModeController {
    nonisolated static let virtualVendor: UInt32 = 0x5341   // "SA"
    nonisolated static let virtualProduct: UInt32 = 1

    var onChange: (() -> Void)?
    /// Something the owner should know (menu line; also a notification when `notify` is true).
    var onOutcome: ((AgentOutcome, _ notify: Bool) -> Void)?
    /// Reads the low-battery rule (the menu's "Auto turn off below 20%" checkbox).
    var lowBatteryRuleOn: () -> Bool = { true }

    private(set) var machine = AgentModeMachine()
    let listener = HumanInputListener()
    private let blackout = Blackout()
    private var virtualDisplay: SAVirtualDisplay?
    private(set) var virtualDisplayFailed = false
    private var assertion = IOPMAssertionID(kIOPMNullAssertionID)
    private var activityID = IOPMAssertionID(kIOPMNullAssertionID)
    private var appNapActivity: NSObjectProtocol?
    private var watchdog: AgentWatchdog.Handle?
    private var ticker: Timer?
    private var lastActivity = Date.distantPast
    private var stopListenerWork: DispatchWorkItem?
    private var menuOpen = false

    init() {
        listener.onHuman = { [weak self] kind in self?.human(kind) }
        AgentCrashState.installCrashHandlers()
        signal(SIGPIPE, SIG_IGN)   // writing to a dead watchdog must not kill the app
        BrightnessMarker.restoreIfPending()
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.systemWillSleep() }
        }
        let ctx = Unmanaged.passUnretained(self).toOpaque()   // the controller lives as long as the app
        // The lid switch itself (often before the built-in screen is back): react at once.
        if let port = IONotificationPortCreate(kIOMainPortDefault) {
            let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
            var note: io_object_t = 0
            if root != 0, IOServiceAddInterestNotification(port, root, kIOGeneralInterest, { info, _, type, _ in
                guard let info, type == 0xE0034100 /* kIOPMMessageClamshellStateChange */ else { return }
                MainActor.assumeIsolated { Unmanaged<AgentModeController>.fromOpaque(info).takeUnretainedValue().displaysChanged() }
            }, ctx, &note) == KERN_SUCCESS {
                CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .commonModes)
            }
            if root != 0 { IOObjectRelease(root) }
        }
        CGDisplayRegisterReconfigurationCallback({ _, flags, info in
            guard let info, !flags.contains(.beginConfigurationFlag) else { return }
            let addr = UInt(bitPattern: info)
            @Sendable func run() {
                MainActor.assumeIsolated {
                    guard let p = UnsafeMutableRawPointer(bitPattern: addr) else { return }
                    Unmanaged<AgentModeController>.fromOpaque(p).takeUnretainedValue().displaysChanged()
                }
            }
            if Thread.isMainThread { run() } else { DispatchQueue.main.async { run() } }
        }, ctx)
    }

    var isOn: Bool { machine.isOn }
    var isArming: Bool { if case .arming = machine.phase { return true }; return false }
    /// Black, or waiting for the lock: nothing that could block the app (a password dialog) may run.
    var isDark: Bool { machine.isDark }

    // MARK: Menu hooks

    /// The menu opened: listen now so the click that turns the mode on is seen (the self-check needs it).
    func menuWillOpen() {
        menuOpen = true
        stopListenerWork?.cancel()
        listener.start()
        if !machine.isOn { BrightnessMarker.restoreIfPending() }
    }

    /// The menu closed: stop listening a little later unless the mode is on.
    func menuDidClose() {
        menuOpen = false
        stopListenerWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { if self?.machine.isOn == false { self?.listener.stop() } }
        }
        stopListenerWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: w)
    }

    /// The menu item was chosen. Reads the preflight a moment later, so the tap has delivered that click.
    func toggle() {
        if machine.isOn { perform(machine.turnOff(now: AgentClock.now())); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            MainActor.assumeIsolated { self?.turnOn() }
        }
    }

    func turnOn() {
        if !listener.isRunning { listener.start() }
        let now = AgentClock.now()
        let pf = AgentPreflight(
            inputMonitoringGranted: AgentDry.on || SystemReading.inputMonitoringGranted,
            listenerRunning: listener.isRunning,
            lockAvailable: PrivateAPI.lockAvailable,
            screenLocked: SystemReading.screenLocked(),
            battery: SystemReading.battery(),
            lowBatteryRuleOn: lowBatteryRuleOn(),
            otherDisplayOnline: SystemReading.otherDisplayOnline(),
            secondsSinceHumanInput: AgentDry.assumeHuman ? 0 : listener.lastHuman.map { now.timeIntervalSince($0) })
        perform(machine.turnOn(pf, now: now))
    }

    /// App is quitting: lock first and wait a few seconds for the system to confirm, then restore.
    /// If the lock hasn't shown by then, exit anyway without restoring: the watchdog takes over.
    func quitSynchronously() {
        guard machine.isOn else { return }
        perform(machine.quitting(now: AgentClock.now()))
        let deadline = AgentClock.now().addingTimeInterval(AgentModeMachine.lockTimeout + AgentModeMachine.lockSettle + 0.5)
        while machine.isOn && AgentClock.now() < deadline {
            usleep(50_000)
            tick()
        }
    }

    // MARK: Internals

    private func human(_ kind: String) {
        perform(machine.humanInput(kind, at: AgentClock.now()))
    }

    private func systemWillSleep() {
        perform(machine.systemWillSleep(now: AgentClock.now()))
    }

    /// A display came or went (lid opened, monitor plugged in): react now, not at the next tick.
    private func displaysChanged() {
        if machine.isOn { tick() } else { BrightnessMarker.restoreIfPending() }
    }

    private func reading() -> AgentModeMachine.Reading {
        .init(lidClosed: SystemReading.lidClosed(), screenLocked: SystemReading.screenLocked(),
              listenerRunning: listener.ensureRunning(), battery: SystemReading.battery(), lowBatteryRuleOn: lowBatteryRuleOn(),
              otherDisplayOnline: SystemReading.otherDisplayOnline(),
              watchdogRunning: watchdog?.isRunning ?? false)
    }

    private var lastDryTrace = Date.distantPast
    private func tick() {
        let now = AgentClock.now()
        guard machine.isOn else { return }
        watchdog?.send("h")
        if AgentDry.on, now.timeIntervalSince(lastDryTrace) >= 1 {
            lastDryTrace = now
            print("{\"event\":\"tick\",\"phase\":\"\(machine.phase)\",\"lastHuman\":\"\(machine.lastHumanInput.map { "\(now.timeIntervalSince($0))" } ?? "nil")\"}"); fflush(stdout)
        }
        // Dark: keep the built-in screen black before anything else — also when it just came back (lid opened).
        if machine.isDark {
            let ok = blackout.isOn ? blackout.reassert() : (SystemReading.visibleDisplays().isEmpty || AgentDry.on || blackOut())
            if !ok { perform(machine.blackoutResult(ok: false, now: now)) }
        }
        perform(machine.tick(reading(), now: now))
    }

    /// The name of the "user is active" assertion (`pmset -g assertions`); the dry run uses its own.
    static let activityName = AgentDry.on ? "ShutAwake (dry run): Dark screen for agents" : "ShutAwake: Dark screen for agents"

    /// Keeps the idle timers from starting the screen saver (which would lock after its delay) while
    /// arming or dark, by declaring user activity once a minute. macOS holds each declaration as a
    /// "UserIsActive" assertion for about the display-sleep time (10 min here), so the moment the mode
    /// leaves arming/dark — locking, ended, quitting — it is released, not left to time out.
    /// (If ShutAwake dies, powerd drops it with the process.)
    private func syncUserActivity(now: Date) {
        if machine.wantsUserActivity {
            guard now.timeIntervalSince(lastActivity) >= 60 else { return }
            lastActivity = now
            // The dry run declares a remote user: same assertion, but it doesn't turn the display on.
            IOPMAssertionDeclareUserActivity(Self.activityName as CFString, AgentDry.on ? kIOPMUserActiveRemote : kIOPMUserActiveLocal, &activityID)
        } else {
            releaseUserActivity()
        }
    }

    private func releaseUserActivity() {
        if activityID != IOPMAssertionID(kIOPMNullAssertionID) { IOPMAssertionRelease(activityID); activityID = IOPMAssertionID(kIOPMNullAssertionID) }
        lastActivity = .distantPast
    }

    @discardableResult
    private func blackOut() -> Bool {
        let ok = blackout.apply()
        if ok { watchdog?.send("b \(blackout.savedBrightness ?? -1)") }
        return ok
    }

    private func perform(_ actions: [AgentAction]) {
        for a in actions {
            log(a)
            switch a {
            case .createVirtualDisplay: begin()
            case .blackOut:
                perform(machine.blackoutResult(ok: blackOut(), now: AgentClock.now()))
            case .lock:
                if !blackout.isOn { blackOut() }   // black first (e.g. the lid just opened), then lock
                releaseDisplayAssertion()          // from now on the display may (and should) sleep
                _ = PrivateAPI.lockNow()
            case .displaySleep:
                if !AgentDry.on { Power.run("/usr/bin/pmset", ["displaysleepnow"]) }
            case .restore: end()
            case .report(let o):
                onOutcome?(o, Self.shouldNotify(o))
            }
        }
        syncUserActivity(now: AgentClock.now())
        onChange?()
    }

    /// Turned on and accepted: keep the displays awake, build the virtual display, start ticking.
    private func begin() {
        AgentCrashState.active = true
        watchdog = AgentWatchdog.spawn()   // not running → the first tick locks (watchdogStopped)
        appNapActivity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "Dark screen for agents")
        if !AgentDry.on {
            IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                        "ShutAwake: Dark screen for agents" as CFString, &assertion)
            let b = SystemReading.builtinDisplay()
            let size = b.map { CGDisplayBounds($0).size } ?? CGSize(width: 1728, height: 1117)
            virtualDisplay = SAVirtualDisplay.create(withName: "ShutAwake", widthPoints: UInt(size.width), heightPoints: UInt(size.height),
                                                     vendorID: Self.virtualVendor, productID: Self.virtualProduct)
            virtualDisplayFailed = virtualDisplay == nil
            if virtualDisplayFailed { NSLog("ShutAwake: agent mode — no virtual display; works with the lid open only") }
        }
        listener.start()
        lastActivity = .distantPast
        if ticker == nil {
            let t = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
            RunLoop.main.add(t, forMode: .common)
            ticker = t
        }
    }

    /// Undo everything. Only ever reached after the machine saw the lock (or a cancel before it went dark).
    private func end() {
        blackout.restore()
        virtualDisplay?.invalidate()
        virtualDisplay = nil
        releaseDisplayAssertion()
        releaseUserActivity()
        watchdog?.finish()
        watchdog = nil
        if let a = appNapActivity { ProcessInfo.processInfo.endActivity(a); appNapActivity = nil }
        ticker?.invalidate()
        ticker = nil
        AgentCrashState.active = false
        if AgentDry.on { AgentDry.fakeLocked = false }
        if !menuOpen && !AgentDry.on { listener.stop() }   // only listen while the menu is open or the mode is on
    }

    private func releaseDisplayAssertion() {
        if assertion != IOPMAssertionID(kIOPMNullAssertionID) { IOPMAssertionRelease(assertion); assertion = IOPMAssertionID(kIOPMNullAssertionID) }
    }

    /// A notification only when nobody caused the ending in person (they already see the lock screen).
    static func shouldNotify(_ o: AgentOutcome) -> Bool {
        switch o {
        case .lockFailed: return true
        case .lockedAndRestored(.lowBattery(_)), .lockedAndRestored(.listenerStopped), .lockedAndRestored(.blackoutFailed),
             .lockedAndRestored(.displayAdded), .lockedAndRestored(.watchdogStopped): return true
        default: return false
        }
    }

    private func log(_ a: AgentAction) {
        if AgentDry.on { print("{\"event\":\"\(a)\",\"t\":\(Date().timeIntervalSince1970)}"); fflush(stdout) }
        else { NSLog("ShutAwake: agent mode — %@", "\(a)") }
    }
}

import Foundation

// "Dark screen for agents": the Mac stays usable for software agents (screenshots, clicks, window moves)
// while the built-in screen is black, and also with the lid closed (a virtual display keeps the desktop
// alive). The moment a person touches a real keyboard / trackpad / mouse or opens the lid, it locks the
// screen, and only then restores brightness, colours and displays.
//
// This file is the pure, unit-tested part: which input counts as a person, the checks before it may start,
// and the state machine that guarantees "lock first, restore after" on every way out. The app target does
// the system calls (event tap, gamma table, brightness, virtual display, lock) as the machine tells it to.

/// Which events count as a real person.
///
/// The app listens with a listen-only CGEventTap at the HID level, which sees the built-in trackpad and
/// keyboard as well as external ones (IOHIDManager never receives the built-in trackpad on Apple Silicon).
/// macOS stamps every event a process posts (CGEventPost, at any tap, with any source state) with that
/// process's pid in `kCGEventSourceUnixProcessID`; only hardware events carry 0. Events posted straight to
/// an app (CGEventPostToPid / SLEventPostToPid, used by agents in the background) never pass the HID tap.
public enum AgentInput {
    /// CGEventType raw values a person produces: mouse buttons and motion, drags, keys and modifiers,
    /// special keys (NX_SYSDEFINED), scroll, and trackpad gestures.
    public static let humanEventTypes: Set<UInt32> = [1, 2, 3, 4, 5, 6, 7, 10, 11, 12, 14, 22, 25, 26, 27, 29, 30, 31, 32, 33, 34]

    public static func isHuman(eventType: UInt32, sourcePID: Int64) -> Bool {
        sourcePID == 0 && humanEventTypes.contains(eventType)
    }
}

/// Why the mode will not start. Checked in this order; the first that applies is shown.
public enum AgentRefusal: Equatable, Sendable {
    /// No Input Monitoring permission: the app could not notice a person, so it must not go dark.
    case inputMonitoringMissing
    /// The permission is there but the listener is not running (tap could not be created or was disabled).
    case listenerNotRunning
    /// The macOS lock function was not found.
    case lockUnavailable
    /// The screen is locked already (the mode never unlocks anything).
    case screenLocked
    /// On battery below the auto turn-off threshold (only while that rule is ticked).
    case lowBattery(Int)
    /// Another display is connected (external, AirPlay, Sidecar): only the built-in screen can be made black.
    case otherDisplay
    /// The click that asked for the mode was not seen as a real person's input: the listener may be blind.
    case noHumanInputSeen
}

/// What the app knows at the moment the owner turns the mode on.
public struct AgentPreflight: Equatable, Sendable {
    public var inputMonitoringGranted: Bool
    public var listenerRunning: Bool
    public var lockAvailable: Bool
    public var screenLocked: Bool
    public var battery: BatteryInfo
    public var lowBatteryRuleOn: Bool
    public var otherDisplayOnline: Bool
    /// Seconds since the listener last saw real input; nil = never.
    public var secondsSinceHumanInput: Double?

    /// The turning-on click itself must have been seen this recently.
    public static let humanInputWindow: Double = 3

    public init(inputMonitoringGranted: Bool, listenerRunning: Bool, lockAvailable: Bool, screenLocked: Bool,
                battery: BatteryInfo, lowBatteryRuleOn: Bool, otherDisplayOnline: Bool = false, secondsSinceHumanInput: Double?) {
        self.inputMonitoringGranted = inputMonitoringGranted
        self.listenerRunning = listenerRunning
        self.lockAvailable = lockAvailable
        self.screenLocked = screenLocked
        self.battery = battery
        self.lowBatteryRuleOn = lowBatteryRuleOn
        self.otherDisplayOnline = otherDisplayOnline
        self.secondsSinceHumanInput = secondsSinceHumanInput
    }

    public var refusal: AgentRefusal? {
        if !inputMonitoringGranted { return .inputMonitoringMissing }
        if !listenerRunning { return .listenerNotRunning }
        if !lockAvailable { return .lockUnavailable }
        if screenLocked { return .screenLocked }
        if lowBatteryRuleOn && SafetyPolicy.isLow(battery) { return .lowBattery(battery.percent ?? 0) }
        if otherDisplayOnline { return .otherDisplay }
        guard let s = secondsSinceHumanInput, s >= 0, s <= Self.humanInputWindow else { return .noHumanInputSeen }
        return nil
    }
}

/// Why the mode ended with a lock.
public enum AgentTrigger: Equatable, Sendable {
    case humanInput(String)   // what kind of input, e.g. "trackpad"
    case lidOpened
    case listenerStopped
    case lowBattery(Int)
    case appQuitting
    case blackoutFailed
    /// A display was connected while on (it would show the desktop).
    case displayAdded
    /// The helper process that locks if ShutAwake dies is gone.
    case watchdogStopped
    /// The Mac is going to sleep (it would wake without ShutAwake being able to react first).
    case systemSleep
}

public enum AgentPhase: Equatable, Sendable {
    case off
    /// Turned on; waiting for `quietSeconds` without real input before going dark. The virtual display exists.
    case arming(since: Date)
    /// Dark (or lid closed). Any trigger locks.
    case active
    /// Lock requested; still black. Waiting for the system to confirm before restoring anything —
    /// however long it takes: after `lockTimeout` the display is also turned off and the lock is retried.
    case locking(AgentTrigger, since: Date)
}

/// What the app must do, in order.
public enum AgentAction: Equatable, Sendable {
    case createVirtualDisplay
    /// Make the built-in screen black (gamma table + lowest brightness); report back with `blackoutResult`.
    case blackOut
    /// Lock now (SACLockScreenImmediate); then report `lockConfirmed` / keep calling `tick`.
    case lock(AgentTrigger)
    /// Undo everything: colours, brightness, virtual display, display assertion.
    case restore
    /// The lock did not happen in time: turn the display off (`pmset displaysleepnow`). Nothing is restored.
    case displaySleep
    /// Tell the owner (notification + menu line).
    case report(AgentOutcome)
}

public enum AgentOutcome: Equatable, Sendable {
    case refused(AgentRefusal)
    case lockedAndRestored(AgentTrigger)
    /// Not locked after `lockTimeout`: the display is off, the screen stays black, the lock is retried.
    /// Still on; a `lockedAndRestored` follows once the screen is locked (by the retry or by the owner).
    case lockFailed(AgentTrigger)
    /// Locked by something else (Touch ID / power key / ⌃⌘Q) while on: restored, nothing else needed.
    case endedByOtherLock
    /// Turned off before it went dark (menu click while arming): nothing was dark, nothing to lock.
    case cancelled
}

/// The state machine. Pure: time and system readings come in, actions go out.
///
/// Invariant (tested): from `arming` or `active`, `.restore` only comes with a reading that shows the
/// screen locked (by us or by something else, steadily for `lockSettle`), or when the owner cancels while
/// arming (the screen was never dark; the cancelling click proves a person is there). A lock that never
/// comes keeps the screen black; the owner can lock by hand (⌃⌘Q, power key) to get it back.
public struct AgentModeMachine: Equatable, Sendable {
    public static let quietSeconds: Double = 10
    /// After going dark, ignore input this long: changing brightness can produce system events.
    public static let graceSeconds: Double = 1.5
    /// How long to wait for the system to confirm the lock before also turning the display off.
    public static let lockTimeout: Double = 2
    /// After that, ask for the lock again this often.
    public static let lockRetry: Double = 2
    /// The lock must read as locked this long before restoring (so the lock screen is drawn first).
    public static let lockSettle: Double = 0.5

    public private(set) var phase: AgentPhase = .off
    public private(set) var lastHumanInput: Date?
    private var graceUntil: Date?
    private var lidWasClosed: Bool?
    private var lockedSince: Date?
    private var lastLockRequest: Date?
    private var lockFailureReported = false
    private var otherLockSince: Date?
    private var lastDisplaySleep: Date?

    public init() {}

    public var isOn: Bool { phase != .off }
    /// Declare user activity (keeps the screen saver and idle lock away) only while arming or dark;
    /// while locking the display should sleep, and once off nothing of the mode may linger.
    public var wantsUserActivity: Bool {
        switch phase {
        case .arming, .active: return true
        case .off, .locking: return false
        }
    }
    public var isDark: Bool { if case .active = phase { return true }; if case .locking = phase { return true }; return false }

    /// Real input seen by the listener.
    public mutating func humanInput(_ kind: String, at now: Date) -> [AgentAction] {
        lastHumanInput = now
        guard case .active = phase else { return [] }   // arming: it only restarts the quiet period
        if let g = graceUntil, now < g { return [] }
        return startLock(.humanInput(kind), now: now)
    }

    /// The owner chose the menu item. `preflight` is read right after the click.
    public mutating func turnOn(_ preflight: AgentPreflight, now: Date) -> [AgentAction] {
        guard phase == .off else { return [] }
        if let r = preflight.refusal { return [.report(.refused(r))] }
        phase = .arming(since: now)
        return [.createVirtualDisplay]
    }

    /// The menu item was chosen again: cancels while arming; once dark, it locks (an agent can click menus too).
    public mutating func turnOff(now: Date) -> [AgentAction] {
        switch phase {
        case .arming:
            phase = .off
            return [.restore, .report(.cancelled)]
        case .active:
            return startLock(.humanInput("menu"), now: now)
        default:
            return []
        }
    }

    public struct Reading: Equatable, Sendable {
        public var lidClosed: Bool?
        public var screenLocked: Bool
        public var listenerRunning: Bool
        public var battery: BatteryInfo
        public var lowBatteryRuleOn: Bool
        /// A display other than the built-in one and ShutAwake's own virtual one is online.
        public var otherDisplayOnline: Bool
        public var watchdogRunning: Bool
        public init(lidClosed: Bool?, screenLocked: Bool, listenerRunning: Bool, battery: BatteryInfo, lowBatteryRuleOn: Bool,
                    otherDisplayOnline: Bool = false, watchdogRunning: Bool = true) {
            self.lidClosed = lidClosed
            self.screenLocked = screenLocked
            self.listenerRunning = listenerRunning
            self.battery = battery
            self.lowBatteryRuleOn = lowBatteryRuleOn
            self.otherDisplayOnline = otherDisplayOnline
            self.watchdogRunning = watchdogRunning
        }
    }

    /// Called about 5 times a second while the mode is on.
    public mutating func tick(_ r: Reading, now: Date) -> [AgentAction] {
        switch phase {
        case .off:
            return []
        case .arming(let since):
            if r.screenLocked { return lockedByOther(now) }
            otherLockSince = nil
            if let t = safetyTrigger(r) { return startLock(t, now: now) }
            let quietSince = max(since, lastHumanInput ?? since)
            guard now.timeIntervalSince(quietSince) >= Self.quietSeconds else { return [] }
            phase = .active
            lidWasClosed = r.lidClosed
            graceUntil = now.addingTimeInterval(Self.graceSeconds)
            // Lid already closed: nothing to black out; opening it will lock.
            return r.lidClosed == true ? [] : [.blackOut]
        case .active:
            if r.screenLocked { return lockedByOther(now) }
            otherLockSince = nil
            if lidWasClosed == true && r.lidClosed == false { return startLock(.lidOpened, now: now) }
            if r.lidClosed != nil { lidWasClosed = r.lidClosed }
            if let t = safetyTrigger(r) { return startLock(t, now: now) }
            return []
        case .locking(let trigger, let since):
            if r.screenLocked {
                let s = lockedSince ?? now
                lockedSince = s
                guard now.timeIntervalSince(s) >= Self.lockSettle else { return [] }
                phase = .off
                return [.restore, .report(.lockedAndRestored(trigger))]
            }
            lockedSince = nil
            guard now.timeIntervalSince(since) >= Self.lockTimeout else { return [] }
            var out: [AgentAction] = []
            if !lockFailureReported {
                lockFailureReported = true
                lastDisplaySleep = now
                out += [.displaySleep, .report(.lockFailed(trigger))]
            }
            if now.timeIntervalSince(lastLockRequest ?? since) >= Self.lockRetry {
                lastLockRequest = now
                out.append(.lock(trigger))
            }
            return out
        }
    }

    /// Locked by Touch ID / power key / ⌃⌘Q: restore once it has read as locked for `lockSettle`.
    private mutating func lockedByOther(_ now: Date) -> [AgentAction] {
        let s = otherLockSince ?? now
        otherLockSince = s
        guard now.timeIntervalSince(s) >= Self.lockSettle else { return [] }
        phase = .off
        otherLockSince = nil
        return [.restore, .report(.endedByOtherLock)]
    }

    /// Anything that makes it unsafe to stay on, in the order reported.
    private func safetyTrigger(_ r: Reading) -> AgentTrigger? {
        if !r.listenerRunning { return .listenerStopped }
        if !r.watchdogRunning { return .watchdogStopped }
        if r.otherDisplayOnline { return .displayAdded }
        if r.lowBatteryRuleOn && SafetyPolicy.isLow(r.battery) { return .lowBattery(r.battery.percent ?? 0) }
        return nil
    }

    /// The Mac is about to sleep (NSWorkspace.willSleepNotification): lock now.
    public mutating func systemWillSleep(now: Date) -> [AgentAction] {
        switch phase {
        case .arming, .active: return startLock(.systemSleep, now: now)
        default: return []
        }
    }

    /// The app went dark, or could not (gamma table did not read back as 0, now or when re-applied):
    /// turn the display off at once (at most every `lockRetry`) and lock.
    public mutating func blackoutResult(ok: Bool, now: Date) -> [AgentAction] {
        guard !ok else { return [] }
        switch phase {
        case .active, .locking:
            var out: [AgentAction] = []
            if now.timeIntervalSince(lastDisplaySleep ?? .distantPast) >= Self.lockRetry { lastDisplaySleep = now; out.append(.displaySleep) }
            if case .active = phase { out += startLock(.blackoutFailed, now: now) }
            return out
        default:
            return []
        }
    }

    /// Quitting (menu Quit, logout, SIGTERM): lock first. The app then waits a few seconds calling `tick`;
    /// if it must exit before the lock is confirmed, the watchdog process takes over the black screen.
    public mutating func quitting(now: Date) -> [AgentAction] {
        switch phase {
        case .arming, .active: return startLock(.appQuitting, now: now)
        default: return []
        }
    }

    private mutating func startLock(_ t: AgentTrigger, now: Date) -> [AgentAction] {
        if case .locking = phase { return [] }
        phase = .locking(t, since: now)
        lockedSince = nil
        otherLockSince = nil
        lastLockRequest = now
        lockFailureReported = false
        return [.lock(t)]
    }
}

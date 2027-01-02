import Foundation
import Testing
@testable import ShutAwakeCore

@Suite struct AgentInputTests {
    @Test func hardwareEventsCountAsAPerson() {
        // mouse down/up/move, drags, keys, modifiers, special keys, scroll, gestures — all with source pid 0
        for t: UInt32 in [1, 2, 5, 6, 10, 11, 12, 14, 22, 29, 30, 31] {
            #expect(AgentInput.isHuman(eventType: t, sourcePID: 0), "type \(t)")
        }
    }

    @Test func postedEventsNeverCount() {
        // Whatever a process posts carries its pid: cua-driver, our own tests, any agent.
        for t in AgentInput.humanEventTypes {
            #expect(!AgentInput.isHuman(eventType: t, sourcePID: 23842))
            #expect(!AgentInput.isHuman(eventType: t, sourcePID: 1))
        }
    }

    @Test func otherEventTypesNeverCount() {
        // null events, tap-disabled notices and unknown types, even from pid 0
        for t: UInt32 in [0, 8, 9, 13, 15, 16, 21, 0xFFFF_FFFE, 0xFFFF_FFFF] {
            #expect(!AgentInput.isHuman(eventType: t, sourcePID: 0), "type \(t)")
        }
    }
}

@Suite struct AgentPreflightTests {
    let ac = BatteryInfo(source: .ac, percent: 100, status: "charged")
    func ok() -> AgentPreflight {
        AgentPreflight(inputMonitoringGranted: true, listenerRunning: true, lockAvailable: true, screenLocked: false,
                       battery: ac, lowBatteryRuleOn: true, secondsSinceHumanInput: 0.4)
    }

    @Test func allGoodStarts() { #expect(ok().refusal == nil) }

    @Test func eachCheckRefuses() {
        var p = ok(); p.inputMonitoringGranted = false; #expect(p.refusal == .inputMonitoringMissing)
        p = ok(); p.listenerRunning = false; #expect(p.refusal == .listenerNotRunning)
        p = ok(); p.lockAvailable = false; #expect(p.refusal == .lockUnavailable)
        p = ok(); p.screenLocked = true; #expect(p.refusal == .screenLocked)
        p = ok(); p.battery = BatteryInfo(source: .battery, percent: 12, status: "discharging"); #expect(p.refusal == .lowBattery(12))
        p = ok(); p.otherDisplayOnline = true; #expect(p.refusal == .otherDisplay)
        p = ok(); p.secondsSinceHumanInput = nil; #expect(p.refusal == .noHumanInputSeen)
    }

    @Test func theClickMustBeRecent() {
        var p = ok()
        p.secondsSinceHumanInput = AgentPreflight.humanInputWindow; #expect(p.refusal == nil)
        p.secondsSinceHumanInput = AgentPreflight.humanInputWindow + 0.1; #expect(p.refusal == .noHumanInputSeen)
        p.secondsSinceHumanInput = -1; #expect(p.refusal == .noHumanInputSeen)   // clock went backwards: don't trust it
    }

    @Test func lowBatteryOnlyWhileTheRuleIsTicked() {
        var p = ok()
        p.battery = BatteryInfo(source: .battery, percent: 12, status: "discharging")
        p.lowBatteryRuleOn = false
        #expect(p.refusal == nil)
        p.battery = BatteryInfo(source: .ac, percent: 12, status: "charging")
        p.lowBatteryRuleOn = true
        #expect(p.refusal == nil)   // plugged in is never low
    }

    @Test func permissionIsReportedBeforeAnythingElse() {
        var p = ok()
        p.inputMonitoringGranted = false; p.listenerRunning = false; p.screenLocked = true; p.secondsSinceHumanInput = nil
        #expect(p.refusal == .inputMonitoringMissing)
    }
}

@Suite struct AgentModeMachineTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let ac = BatteryInfo(source: .ac, percent: 100, status: "charged")
    var okPreflight: AgentPreflight {
        AgentPreflight(inputMonitoringGranted: true, listenerRunning: true, lockAvailable: true, screenLocked: false,
                       battery: ac, lowBatteryRuleOn: true, secondsSinceHumanInput: 0.2)
    }
    func r(lid: Bool? = false, locked: Bool = false, listener: Bool = true, battery: BatteryInfo? = nil, rule: Bool = true,
           other: Bool = false, watchdog: Bool = true) -> AgentModeMachine.Reading {
        .init(lidClosed: lid, screenLocked: locked, listenerRunning: listener, battery: battery ?? ac, lowBatteryRuleOn: rule,
              otherDisplayOnline: other, watchdogRunning: watchdog)
    }
    let settle = AgentModeMachine.lockSettle
    func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }

    /// On, armed (dark) with the lid open, past the grace period.
    func dark(lid: Bool = false) -> AgentModeMachine {
        var m = AgentModeMachine()
        _ = m.turnOn(okPreflight, now: t0)
        _ = m.tick(r(lid: lid), now: at(10))
        return m
    }

    @Test func refusedStaysOff() {
        var m = AgentModeMachine()
        var p = okPreflight; p.secondsSinceHumanInput = nil
        #expect(m.turnOn(p, now: t0) == [.report(.refused(.noHumanInputSeen))])
        #expect(m.phase == .off)
    }

    @Test func turningOnBuildsTheVirtualDisplayAtOnce() {
        // Closing the lid right away must work, so the display exists from the first moment.
        var m = AgentModeMachine()
        #expect(m.turnOn(okPreflight, now: t0) == [.createVirtualDisplay])
        #expect(m.phase == .arming(since: t0))
        #expect(m.turnOn(okPreflight, now: t0) == [])   // a second request changes nothing
    }

    @Test func goesBlackAfterTenQuietSeconds() {
        var m = AgentModeMachine()
        _ = m.turnOn(okPreflight, now: t0)
        #expect(m.tick(r(), now: at(9.9)) == [])
        #expect(m.tick(r(), now: at(10)) == [.blackOut])
        #expect(m.phase == .active)
    }

    @Test func aTouchWhileArmingRestartsTheCountdown() {
        var m = AgentModeMachine()
        _ = m.turnOn(okPreflight, now: t0)
        #expect(m.humanInput("trackpad", at: at(6)) == [])   // never locks before it is dark
        #expect(m.tick(r(), now: at(12)) == [])
        #expect(m.tick(r(), now: at(16)) == [.blackOut])
    }

    @Test func lidClosedBeforeItWentBlackNeedsNoBlackout() {
        var m = AgentModeMachine()
        _ = m.turnOn(okPreflight, now: t0)
        #expect(m.tick(r(lid: true), now: at(10)) == [])
        #expect(m.phase == .active)
        #expect(m.tick(r(lid: true), now: at(3600)) == [])   // an hour closed: nothing happens by itself
        #expect(m.tick(r(lid: false), now: at(3601)) == [.lock(.lidOpened)])
    }

    @Test func touchLocksThenRestores() {
        var m = dark()
        #expect(m.humanInput("keyboard", at: at(20)) == [.lock(.humanInput("keyboard"))])
        #expect(m.humanInput("keyboard", at: at(20.1)) == [])   // one lock request only
        #expect(m.tick(r(locked: false), now: at(20.2)) == [])   // not restored before the lock shows
        #expect(m.tick(r(locked: true), now: at(20.3)) == [])    // the lock screen is drawn first
        #expect(m.tick(r(locked: true), now: at(20.3 + settle)) == [.restore, .report(.lockedAndRestored(.humanInput("keyboard")))])
        #expect(m.phase == .off)
    }

    @Test func aLockThatFlickersIsNotTrusted() {
        var m = dark()
        _ = m.humanInput("trackpad", at: at(20))
        #expect(m.tick(r(locked: true), now: at(20.2)) == [])
        #expect(m.tick(r(locked: false), now: at(20.4)) == [])
        #expect(m.tick(r(locked: true), now: at(20.6)) == [])   // settling starts again
        #expect(m.tick(r(locked: true), now: at(20.6 + settle - 0.01)) == [])
        #expect(m.tick(r(locked: true), now: at(20.6 + settle)) == [.restore, .report(.lockedAndRestored(.humanInput("trackpad")))])
    }

    @Test func ownBrightnessChangeIsIgnoredBriefly() {
        var m = dark()   // went black at 10 s
        #expect(m.humanInput("special key", at: at(10 + AgentModeMachine.graceSeconds - 0.1)) == [])
        #expect(m.humanInput("trackpad", at: at(10 + AgentModeMachine.graceSeconds)) == [.lock(.humanInput("trackpad"))])
    }

    @Test func openingTheLidLocks() {
        var m = dark()
        #expect(m.tick(r(lid: true), now: at(20)) == [])
        #expect(m.tick(r(lid: true), now: at(4000)) == [])
        #expect(m.tick(r(lid: false), now: at(4001)) == [.lock(.lidOpened)])
    }

    @Test func unknownLidReadingIsNotAnOpening() {
        var m = dark(lid: true)
        #expect(m.tick(r(lid: nil), now: at(20)) == [])
        #expect(m.tick(r(lid: false), now: at(21)) == [.lock(.lidOpened)])
    }

    @Test func listenerStoppingLocks() {
        var m = dark()
        #expect(m.tick(r(listener: false), now: at(20)) == [.lock(.listenerStopped)])
        var a = AgentModeMachine()
        _ = a.turnOn(okPreflight, now: t0)
        #expect(a.tick(r(listener: false), now: at(2)) == [.lock(.listenerStopped)])   // also while arming
    }

    @Test func lowBatteryLocksWhileTheRuleIsTicked() {
        let low = BatteryInfo(source: .battery, percent: 19, status: "discharging")
        var m = dark()
        #expect(m.tick(r(battery: low, rule: false), now: at(20)) == [])
        #expect(m.tick(r(battery: low, rule: true), now: at(21)) == [.lock(.lowBattery(19))])
    }

    @Test func lockNotConfirmedStaysBlackTurnsTheDisplayOffAndRetries() {
        var m = dark()
        let t = AgentTrigger.humanInput("trackpad")
        _ = m.humanInput("trackpad", at: at(20))
        #expect(m.tick(r(locked: false), now: at(21.9)) == [])
        #expect(m.tick(r(locked: false), now: at(22)) == [.displaySleep, .report(.lockFailed(t)), .lock(t)])
        #expect(m.tick(r(locked: false), now: at(23)) == [])
        #expect(m.tick(r(locked: false), now: at(24)) == [.lock(t)])
        // However long it takes, nothing is restored until the screen is locked.
        var now = 24.0
        while now < 3600 {
            now += 0.2
            let acts = m.tick(r(locked: false), now: at(now))
            #expect(acts.allSatisfy { $0 == .lock(t) }, "\(acts)")
        }
        #expect(m.isDark)
        #expect(m.humanInput("keyboard", at: at(now)) == [])     // still waiting for that lock
        #expect(m.quitting(now: at(now)) == [])
        #expect(m.turnOff(now: at(50)) == [])
        // The owner locks by hand (⌃⌘Q / power key): now it comes back.
        #expect(m.tick(r(locked: true), now: at(now + 1)) == [])
        #expect(m.tick(r(locked: true), now: at(now + 1 + settle)) == [.restore, .report(.lockedAndRestored(t))])
    }

    @Test func otherDisplayLocks() {
        var m = dark()
        #expect(m.tick(r(other: true), now: at(20)) == [.lock(.displayAdded)])
        var a = AgentModeMachine()
        _ = a.turnOn(okPreflight, now: t0)
        #expect(a.tick(r(other: true), now: at(2)) == [.lock(.displayAdded)])
    }

    @Test func watchdogGoneLocks() {
        var m = dark()
        #expect(m.tick(r(watchdog: false), now: at(20)) == [.lock(.watchdogStopped)])
    }

    @Test func systemSleepLocks() {
        var m = dark(lid: true)
        #expect(m.systemWillSleep(now: at(20)) == [.lock(.systemSleep)])
        var a = AgentModeMachine()
        _ = a.turnOn(okPreflight, now: t0)
        #expect(a.systemWillSleep(now: at(2)) == [.lock(.systemSleep)])
        var off = AgentModeMachine()
        #expect(off.systemWillSleep(now: t0) == [])
    }

    @Test func blackoutFailureLocksThenRestores() {
        var m = dark()
        #expect(m.blackoutResult(ok: true, now: at(10)) == [])
        #expect(m.blackoutResult(ok: false, now: at(10)) == [.displaySleep, .lock(.blackoutFailed)])   // off at once
        #expect(m.blackoutResult(ok: false, now: at(10.2)) == [])          // not every tick
        #expect(m.blackoutResult(ok: false, now: at(12.2)) == [.displaySleep])
        #expect(m.tick(r(locked: true), now: at(10.5)) == [])
        #expect(m.tick(r(locked: true), now: at(10.5 + settle)) == [.restore, .report(.lockedAndRestored(.blackoutFailed))])
    }

    @Test func quittingLocksFirst() {
        var m = dark()
        #expect(m.quitting(now: at(30)) == [.lock(.appQuitting)])
        #expect(m.tick(r(locked: true), now: at(30.2)) == [])
        #expect(m.tick(r(locked: true), now: at(30.2 + settle)) == [.restore, .report(.lockedAndRestored(.appQuitting))])
        var a = AgentModeMachine()
        _ = a.turnOn(okPreflight, now: t0)
        #expect(a.quitting(now: at(3)) == [.lock(.appQuitting)])     // arming too: the owner may have left already
        var off = AgentModeMachine()
        #expect(off.quitting(now: t0) == [])
    }

    @Test func cancelWhileArmingRestoresWithoutLocking() {
        // Only reachable by a click in the menu before it went black: a person is there, nothing was dark.
        var m = AgentModeMachine()
        _ = m.turnOn(okPreflight, now: t0)
        #expect(m.turnOff(now: at(50)) == [.restore, .report(.cancelled)])
        #expect(m.phase == .off)
    }

    @Test func menuClickWhileDarkLocks() {
        var m = dark()
        #expect(m.turnOff(now: at(50)) == [.lock(.humanInput("menu"))])
        // and its lock times out like any other (same clock as the ticks)
        #expect(m.tick(r(locked: false), now: at(52)) == [.displaySleep, .report(.lockFailed(.humanInput("menu"))), .lock(.humanInput("menu"))])
    }

    @Test func lockedBySomethingElseJustRestores() {
        var m = dark()
        #expect(m.tick(r(locked: true), now: at(20)) == [])   // the lock screen is drawn first
        #expect(m.tick(r(locked: true), now: at(20 + settle)) == [.restore, .report(.endedByOtherLock)])
        var a = AgentModeMachine()
        _ = a.turnOn(okPreflight, now: t0)
        #expect(a.tick(r(locked: true), now: at(2)) == [])
        #expect(a.tick(r(locked: false), now: at(2.2)) == [])
        #expect(a.tick(r(locked: true), now: at(2.4)) == [])
        #expect(a.tick(r(locked: true), now: at(2.4 + settle)) == [.restore, .report(.endedByOtherLock)])
    }

    @Test func userActivityOnlyWhileArmingOrDark() {
        // The "user is active" assertion must go the moment the mode locks or ends, not time out later.
        var m = AgentModeMachine()
        #expect(!m.wantsUserActivity)
        _ = m.turnOn(okPreflight, now: t0)
        #expect(m.wantsUserActivity)                        // arming
        _ = m.tick(r(), now: at(10))
        #expect(m.wantsUserActivity)                        // dark
        _ = m.humanInput("trackpad", at: at(20))
        #expect(!m.wantsUserActivity)                       // locking: let the display sleep
        _ = m.tick(r(locked: true), now: at(20.2))
        _ = m.tick(r(locked: true), now: at(20.2 + settle))
        #expect(m.phase == .off && !m.wantsUserActivity)    // ended after the lock
        // cancelled while arming, locked by something else, quitting
        var c = AgentModeMachine(); _ = c.turnOn(okPreflight, now: t0); _ = c.turnOff(now: at(1))
        #expect(!c.wantsUserActivity)
        var o = dark(); _ = o.tick(r(locked: true), now: at(20)); _ = o.tick(r(locked: true), now: at(20 + settle))
        #expect(!o.wantsUserActivity)
        var q = dark(); _ = q.quitting(now: at(30))
        #expect(!q.wantsUserActivity)
    }

    @Test func offIgnoresEverything() {
        var m = AgentModeMachine()
        #expect(m.humanInput("keyboard", at: t0) == [])
        #expect(m.tick(r(lid: false, locked: true, listener: false), now: t0) == [])
        #expect(m.blackoutResult(ok: false, now: t0) == [])
        #expect(m.turnOff(now: at(50)) == [])
    }

    /// Random sequences of everything that can happen. The invariant: once the mode is on, `.restore`
    /// only comes (a) in the same step as a reading that shows the screen locked, or (b) as a cancel
    /// before it went dark. A lock that times out turns the display off and never restores by itself.
    @Test func neverRestoresWithoutALock() {
        var rng = SplitMix(seed: 20270102)
        var seen = (locked: 0, lockFailed: 0, cancel: 0)
        for _ in 0..<3000 {
            var m = AgentModeMachine()
            var now = t0
            var lid: Bool? = false
            var locked = false
            var lockRequested = false
            for _ in 0..<40 {
                now = now.addingTimeInterval(Double(rng.next() % 4000) / 1000)   // 0–4 s
                let before = m.phase
                var acts: [AgentAction] = []
                var readingLocked = false
                switch rng.next() % 11 {
                case 0: acts = m.turnOn(okPreflight, now: now)
                case 1: acts = m.humanInput("trackpad", at: now)
                case 2: lid = [true, false, nil][Int(rng.next() % 3)]; acts = m.tick(r(lid: lid, locked: locked), now: now); readingLocked = locked
                case 3: acts = m.tick(r(lid: lid, locked: locked, listener: rng.next() % 5 != 0), now: now); readingLocked = locked
                case 4: acts = m.blackoutResult(ok: rng.next() % 3 != 0, now: now)
                case 5: acts = m.quitting(now: now)
                case 6: acts = m.turnOff(now: now)
                case 7: if lockRequested && rng.next() % 2 == 0 { locked = true }; acts = m.tick(r(lid: lid, locked: locked), now: now); readingLocked = locked
                case 8: acts = m.systemWillSleep(now: now)
                case 9: acts = m.tick(r(lid: lid, locked: locked, other: rng.next() % 4 == 0, watchdog: rng.next() % 6 != 0), now: now); readingLocked = locked
                default: acts = m.tick(r(lid: lid, locked: locked, battery: BatteryInfo(source: .battery, percent: 10, status: nil)), now: now); readingLocked = locked
                }
                switch m.phase {
                case .off, .locking: #expect(!m.wantsUserActivity, "\(m.phase)")
                case .arming, .active: #expect(m.wantsUserActivity, "\(m.phase)")
                }
                if acts.contains(where: { if case .report(.lockFailed) = $0 { return true }; return false }) {
                    seen.lockFailed += 1
                    #expect(acts.first == .displaySleep && !acts.contains(.restore), "\(acts)")
                }
                for a in acts {
                    if case .lock = a { lockRequested = true }
                    guard a == .restore else { continue }
                    let cancelBeforeDark: Bool = { if case .arming = before { return acts.contains(.report(.cancelled)) }; return false }()
                    let lockedNow = readingLocked
                    #expect(lockedNow || cancelBeforeDark, "restore without lock: \(before) → \(acts)")
                    if lockedNow { seen.locked += 1 } else if cancelBeforeDark { seen.cancel += 1 }
                    lockRequested = false
                    locked = false
                }
            }
        }
        // Each way of ending really happened, so the check above is not passing for lack of cases.
        #expect(seen.locked > 50 && seen.lockFailed > 50 && seen.cancel > 50, "\(seen)")
    }
}

/// Small deterministic generator, so a failure can be replayed.
struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

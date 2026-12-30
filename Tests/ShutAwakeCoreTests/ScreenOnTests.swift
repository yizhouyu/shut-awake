import Foundation
import Testing
@testable import ShutAwakeCore

@Suite struct ScreenOnTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: Timing

    @Test func durations() {
        #expect(ScreenOnDuration.always.seconds == nil)
        #expect(ScreenOnDuration.minutes30.seconds == 1800)
        #expect(ScreenOnDuration.hour1.seconds == 3600)
        #expect(ScreenOnDuration.hours2.seconds == 7200)
        #expect(ScreenOnDuration.hours5.seconds == 18000)
        #expect(ScreenOnDuration.allCases.count == 5)
    }

    @Test func alwaysNeverExpires() {
        let s = ScreenOnSession.start(.always, now: now)
        #expect(s.isIndefinite)
        #expect(s.endsAt == nil)
        #expect(!s.isExpired(now: now.addingTimeInterval(365 * 86400)))
        #expect(s.remaining(now: now) == nil)
        #expect(s.remainingMinutes(now: now) == nil)
    }

    @Test func timedSessionEndsOnTime() {
        let s = ScreenOnSession.start(.hour1, now: now)
        #expect(s.endsAt == now.addingTimeInterval(3600))
        #expect(!s.isExpired(now: now))
        #expect(!s.isExpired(now: now.addingTimeInterval(3599)))
        #expect(s.isExpired(now: now.addingTimeInterval(3600)))
        #expect(s.isExpired(now: now.addingTimeInterval(9999)))
    }

    @Test func remainingCountsDownAndRoundsUp() {
        let s = ScreenOnSession.start(.minutes30, now: now)
        #expect(s.remaining(now: now) == 1800)
        #expect(s.remainingMinutes(now: now) == 30)
        #expect(s.remainingMinutes(now: now.addingTimeInterval(1)) == 30)        // 29:59 left → "30 min"
        #expect(s.remainingMinutes(now: now.addingTimeInterval(60)) == 29)
        #expect(s.remainingMinutes(now: now.addingTimeInterval(1799)) == 1)      // last second still "1 min"
        #expect(s.remainingMinutes(now: now.addingTimeInterval(1800)) == 0)
        #expect(s.remaining(now: now.addingTimeInterval(5000)) == 0)            // never negative
    }

    // MARK: Saving and restoring

    @Test func alwaysIsRestored() {
        let s = ScreenOnSession.start(.always, now: now)
        #expect(s.saved == "always")
        #expect(ScreenOnSession(saved: s.saved, now: now.addingTimeInterval(86400 * 30)) == s)
    }

    @Test func timedIsRestoredWithTheSameEndTime() {
        let s = ScreenOnSession.start(.hours2, now: now)
        #expect(s.saved == "until:\(Int(now.timeIntervalSince1970) + 7200)")
        // Reopened an hour later: same end time, one hour left.
        let later = now.addingTimeInterval(3600)
        let r = ScreenOnSession(saved: s.saved, now: later)
        #expect(r?.endsAt == s.endsAt)
        #expect(r?.remaining(now: later) == 3600)
    }

    @Test func expiredIsNotRestored() {
        let s = ScreenOnSession.start(.minutes30, now: now)
        #expect(ScreenOnSession(saved: s.saved, now: now.addingTimeInterval(1800)) == nil)   // exactly at the end
        #expect(ScreenOnSession(saved: s.saved, now: now.addingTimeInterval(86400)) == nil)
        #expect(ScreenOnSession(saved: s.saved, now: now.addingTimeInterval(1799)) != nil)
    }

    @Test func nothingOrGarbageIsOff() {
        for bad: String? in [nil, "", "on", "until:", "until:abc", "until:nan", "until:inf", "Always", "until: 123"] {
            #expect(ScreenOnSession(saved: bad, now: now) == nil, "\(String(describing: bad))")
        }
    }

    @Test func fractionalEndTimeRoundsUpWhenSaved() {
        let s = ScreenOnSession(endsAt: Date(timeIntervalSince1970: 100.2))
        #expect(s.saved == "until:101")
    }

    // MARK: Low battery

    let low = BatteryInfo(source: .battery, percent: 15, status: "discharging")
    let ok = BatteryInfo(source: .battery, percent: 20, status: "discharging")
    let lowOnAC = BatteryInfo(source: .ac, percent: 5, status: "charging")
    let unknown = BatteryInfo(source: .unknown, percent: nil, status: nil)

    @Test func screenTurnsOffOnLowBattery() {
        #expect(SafetyPolicy.shouldAutoTurnOffScreen(screenOn: true, battery: low))
    }

    @Test func screenStaysOnOtherwise() {
        #expect(!SafetyPolicy.shouldAutoTurnOffScreen(screenOn: false, battery: low))
        #expect(!SafetyPolicy.shouldAutoTurnOffScreen(screenOn: true, battery: ok))        // 20% is not below 20%
        #expect(!SafetyPolicy.shouldAutoTurnOffScreen(screenOn: true, battery: lowOnAC))   // plugged in
        #expect(!SafetyPolicy.shouldAutoTurnOffScreen(screenOn: true, battery: unknown))   // no battery / unreadable
    }

    @Test func screenRuleIsIndependentOfTheLid() {
        // The lid rule needs the lid ON; the screen rule doesn't care about the lid at all.
        #expect(!SafetyPolicy.shouldAutoTurnOff(state: .off, battery: low))
        #expect(SafetyPolicy.shouldAutoTurnOffScreen(screenOn: true, battery: low))
        #expect(SafetyPolicy.shouldAutoTurnOff(state: .on, battery: low))
    }

    @Test func customThreshold() {
        #expect(SafetyPolicy.shouldAutoTurnOffScreen(screenOn: true, battery: ok, threshold: 30))
        #expect(!SafetyPolicy.isLow(low, threshold: 10))
    }

    // MARK: Menu bar look

    @Test func lookForEveryState() {
        #expect(MenuBarLook(lid: .off, screenOn: false) == .allOff)
        #expect(MenuBarLook(lid: .on, screenOn: false) == .lidOnly)
        #expect(MenuBarLook(lid: .off, screenOn: true) == .screenOnly)
        #expect(MenuBarLook(lid: .on, screenOn: true) == .both)
        #expect(MenuBarLook(lid: .unknown, screenOn: false) == .unknown)
        #expect(MenuBarLook(lid: .unknown, screenOn: true) == .unknownScreenOn)
    }

    @Test func orangeWheneverTheLidIsOn() {
        for look in MenuBarLook.allCases {
            #expect(look.isOrange == (look == .lidOnly || look == .both), "\(look)")
        }
    }

    @Test func screenMarkWheneverScreenIsOn() {
        for lid in [SleepState.on, .off, .unknown] {
            #expect(MenuBarLook(lid: lid, screenOn: true).showsScreenOn)
            #expect(!MenuBarLook(lid: lid, screenOn: false).showsScreenOn)
        }
    }

    @Test func everyStateLooksDifferent() {
        var seen = Set<String>()
        for lid in [SleepState.on, .off, .unknown] {
            for screen in [true, false] { seen.insert("\(MenuBarLook(lid: lid, screenOn: screen))") }
        }
        #expect(seen.count == 6)
    }
}

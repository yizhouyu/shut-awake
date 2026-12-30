import Foundation

/// How long "Keep screen on" stays on once started.
public enum ScreenOnDuration: Equatable, Sendable, CaseIterable {
    case always
    case minutes30
    case hour1
    case hours2
    case hours5

    /// nil = until turned off (or the app quits).
    public var seconds: TimeInterval? {
        switch self {
        case .always: return nil
        case .minutes30: return 30 * 60
        case .hour1: return 60 * 60
        case .hours2: return 2 * 60 * 60
        case .hours5: return 5 * 60 * 60
        }
    }
}

/// A "Keep screen on" request: on until `endsAt`, or until turned off when `endsAt` is nil.
///
/// The app holds an IOKit `PreventUserIdleDisplaySleep` assertion while a session is active.
/// The assertion dies with the process, so quitting always ends it; the session is saved so that
/// "always" comes back when the app opens again and a timed one comes back only until its end time.
public struct ScreenOnSession: Equatable, Sendable {
    public var endsAt: Date?

    public init(endsAt: Date?) {
        self.endsAt = endsAt
    }

    public static func start(_ duration: ScreenOnDuration, now: Date) -> ScreenOnSession {
        ScreenOnSession(endsAt: duration.seconds.map { now.addingTimeInterval($0) })
    }

    public var isIndefinite: Bool { endsAt == nil }

    /// True once the end time is reached (an indefinite session never expires).
    public func isExpired(now: Date) -> Bool {
        guard let endsAt else { return false }
        return now >= endsAt
    }

    /// Seconds left, nil for an indefinite session, never negative.
    public func remaining(now: Date) -> TimeInterval? {
        endsAt.map { max(0, $0.timeIntervalSince(now)) }
    }

    /// Whole minutes left, rounded up (so "1 min" shows until the very end), nil when indefinite.
    public func remainingMinutes(now: Date) -> Int? {
        remaining(now: now).map { Int(($0 / 60).rounded(.up)) }
    }

    // MARK: Saving across app launches

    /// The value stored in UserDefaults: "always", or "until:<seconds since 1970>".
    public var saved: String {
        guard let endsAt else { return "always" }
        return "until:\(Int(endsAt.timeIntervalSince1970.rounded(.up)))"
    }

    /// The session to resume on launch, or nil (= off) when nothing was saved, the value is not
    /// understood, or a timed session has already ended.
    public init?(saved: String?, now: Date) {
        guard let saved else { return nil }
        if saved == "always" {
            self.init(endsAt: nil)
            return
        }
        guard saved.hasPrefix("until:"), let t = Double(saved.dropFirst("until:".count)), t.isFinite else { return nil }
        let end = Date(timeIntervalSince1970: t)
        guard now < end else { return nil }
        self.init(endsAt: end)
    }
}

/// What the menu bar icon shows: one small icon, never text (at most 38 pt wide in the menu bar).
public enum MenuBarLook: Equatable, Sendable, CaseIterable {
    /// Both switches off: outline moon.
    case allOff
    /// Only "ShutAwake" (lid-closed sleep disabled): small orange pill with a white sun.
    case lidOnly
    /// Only "Keep screen on": outline display with rays.
    case screenOnly
    /// Both on: orange pill with a white sun and a white display.
    case both
    /// pmset could not be read; the lid state is unknown and the screen switch is off.
    case unknown
    /// pmset could not be read and "Keep screen on" is on.
    case unknownScreenOn

    public init(lid: SleepState, screenOn: Bool) {
        switch (lid, screenOn) {
        case (.off, false): self = .allOff
        case (.on, false): self = .lidOnly
        case (.off, true): self = .screenOnly
        case (.on, true): self = .both
        case (.unknown, false): self = .unknown
        case (.unknown, true): self = .unknownScreenOn
        }
    }

    /// The orange (non-template) look, kept as a safety cue whenever lid-closed sleep is disabled.
    public var isOrange: Bool { self == .lidOnly || self == .both }
    public var showsScreenOn: Bool { self == .screenOnly || self == .both || self == .unknownScreenOn }
}

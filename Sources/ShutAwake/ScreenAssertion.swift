import Foundation
import IOKit.pwr_mgt

/// "Keep screen on": one IOKit `PreventUserIdleDisplaySleep` assertion held by this process.
/// No password, no helper process. macOS releases it by itself when the app quits or crashes.
@MainActor
final class ScreenAssertion {
    static let name = "ShutAwake: Keep screen on"
    private var id: IOPMAssertionID = IOPMAssertionID(kIOPMNullAssertionID)

    /// Creates the assertion if it is not already held. Returns nil on success, else the IOKit error.
    func acquire() -> IOReturn? {
        if isHeld { return nil }
        var newID = IOPMAssertionID(kIOPMNullAssertionID)
        let r = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                                            IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                            Self.name as CFString, &newID)
        guard r == kIOReturnSuccess, newID != IOPMAssertionID(kIOPMNullAssertionID) else {
            NSLog("ShutAwake: could not create the display assertion (0x%08x)", r)
            return r == kIOReturnSuccess ? kIOReturnError : r
        }
        id = newID
        guard isHeld else {            // created but the system doesn't list it: don't pretend
            release()
            return kIOReturnError
        }
        NSLog("ShutAwake: keep screen on — assertion %u created", id)
        return nil
    }

    func release() {
        guard id != IOPMAssertionID(kIOPMNullAssertionID) else { return }
        let r = IOPMAssertionRelease(id)
        NSLog("ShutAwake: keep screen on — assertion %u released (0x%08x)", id, r)
        id = IOPMAssertionID(kIOPMNullAssertionID)
    }

    /// Asks the power manager whether our assertion still exists and is on — the real state, not a flag.
    var isHeld: Bool {
        guard id != IOPMAssertionID(kIOPMNullAssertionID),
              let props = IOPMAssertionCopyProperties(id)?.takeRetainedValue() as? [String: Any] else { return false }
        let level = (props[kIOPMAssertionLevelKey] as? NSNumber)?.uint32Value ?? UInt32(kIOPMAssertionLevelOff)
        let type = props[kIOPMAssertionTypeKey] as? String
        return level == UInt32(kIOPMAssertionLevelOn) && type == (kIOPMAssertionTypePreventUserIdleDisplaySleep as String)
    }

    /// Drops our ID if the system no longer has the assertion (so the next acquire starts fresh).
    func forgetIfGone() {
        if id != IOPMAssertionID(kIOPMNullAssertionID) && !isHeld {
            NSLog("ShutAwake: keep screen on — assertion %u is gone", id)
            id = IOPMAssertionID(kIOPMNullAssertionID)
        }
    }
}

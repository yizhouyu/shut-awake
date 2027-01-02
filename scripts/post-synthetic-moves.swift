// Posts synthetic pointer moves to where the pointer already is (nothing moves, nothing is clicked, no keys),
// the ways agents do: CGEventPost at the HID tap (as foreground clicks do), at the session tap, and
// postToPid (as background clicks do). Used by scripts/agent-dry-run.sh.
import CoreGraphics
import Foundation
let here = CGEvent(source: nil)!.location
let target = CommandLine.arguments.count > 1 ? pid_t(Int32(CommandLine.arguments[1]) ?? 0) : 0
var n = 0
for _ in 0..<3 {
    for (src, tap) in [(CGEventSource(stateID: .hidSystemState), CGEventTapLocation.cghidEventTap),
                       (CGEventSource(stateID: .combinedSessionState), .cgSessionEventTap), (nil, .cghidEventTap)] {
        CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: here, mouseButton: .left)?.post(tap: tap)
        n += 1
        usleep(150_000)
    }
    if target > 0 {
        CGEvent(mouseEventSource: CGEventSource(stateID: .hidSystemState), mouseType: .mouseMoved, mouseCursorPosition: here, mouseButton: .left)?.postToPid(target)
        n += 1
    }
    usleep(300_000)
}
print("posted \(n) synthetic moves")

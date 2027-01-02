import AppKit
import CVirtualDisplay
import ServiceManagement

// Command-line helpers used by scripts/build.sh, the upgrade script and README screenshots. They never touch pmset settings.
//   ShutAwake --render-preview <dir>   menu bar item previews (every look, light/dark) as PNG; prints their widths
//   ShutAwake --write-iconset <dir>    app icon PNGs for iconutil
//   ShutAwake --open-menu-after <sec>  normal launch, then pops the menu open (for screenshots)
//   ShutAwake --lang zh|en             force the UI language (default: system)
//   ShutAwake --read-only-lid          never change pmset or sudoers (test builds, screenshots); Keep screen on still works
//   ShutAwake --appearance dark|light  force the app's own appearance (menu only; the menu bar follows the system)
//   ShutAwake --render-menu-preview <dir> [--lang zh|en]
//                                      draws the menu offscreen (light + dark PNG); no menu bar item, no changes
//   ShutAwake --agent-dry-run [--agent-dry-assume-human] [--agent-dry-ignore-real] [--agent-dry-fail-blackout]
//             [--agent-dry-fail-lock] [--agent-dry-other-display] [--agent-dry-no-tap] [--agent-dry-crash-after <sec>]
//                                      headless test of "Dark screen for agents": a fake lock, nothing turns
//                                      black, no virtual display; prints each step as a JSON line
//   ShutAwake --agent-watchdog <pid>    (internal) guards the black screen while <pid> runs; see AgentWatchdog
//   ShutAwake --login-item status|register|unregister
//                                      Open at Login for this bundle, then exit; prints the status before
//                                      the change (used by scripts/upgrade-from-lidawake.sh)
let args = CommandLine.arguments

func arg(after flag: String) -> String? {
    guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
    return args[i + 1]
}

if args.contains("--agent-watchdog") {
    AgentWatchdog.run(args: Array(args.drop(while: { $0 != "--agent-watchdog" }).dropFirst()))
}

if let dir = arg(after: "--render-menu-preview") {
    MainActor.assumeIsolated {
        _ = NSApplication.shared
        do { try MenuPreview.render(to: URL(fileURLWithPath: dir)) } catch { print(error); exit(1) }
    }
    exit(0)
}

if AgentDry.on {
    MainActor.assumeIsolated {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        print("{\"event\":\"capabilities\",\"lock\":\(PrivateAPI.lockFn != nil),\"brightness\":\(PrivateAPI.setBrightness != nil && PrivateAPI.getBrightness != nil),\"virtualDisplay\":\(SAVirtualDisplay.isAvailable()),\"inputMonitoring\":\(SystemReading.inputMonitoringGranted)}")
        let c = AgentModeController()
        c.lowBatteryRuleOn = { true }
        c.onOutcome = { o, notify in print("{\"event\":\"outcome\",\"outcome\":\"\(o)\",\"notify\":\(notify)}"); fflush(stdout) }
        DryRun.keep(c)
        for sig in AgentWatchdog.quitSignals {
            signal(sig, SIG_IGN)
            let term = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            term.setEventHandler { MainActor.assumeIsolated { c.quitSynchronously(); print("{\"event\":\"exit\"}"); exit(0) } }
            term.resume()
            DryRun.keep(term)
        }
        if let s = arg(after: "--agent-dry-crash-after"), let sec = Double(s) {
            DispatchQueue.main.asyncAfter(deadline: .now() + sec) { fatalError("agent dry-run crash test") }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { MainActor.assumeIsolated { c.turnOn() } }
        app.run()
    }
    exit(0)
}

if let dir = arg(after: "--render-preview") {
    MainActor.assumeIsolated {
        _ = NSApplication.shared
        do { try Icons.renderPreviews(to: URL(fileURLWithPath: dir)) } catch { print(error); exit(1) }
    }
    exit(0)
}
if let dir = arg(after: "--write-iconset") {
    MainActor.assumeIsolated {
        _ = NSApplication.shared
        do { try Icons.writeIconset(to: URL(fileURLWithPath: dir)) } catch { print(error); exit(1) }
    }
    exit(0)
}

if let action = arg(after: "--login-item") {
    let svc = SMAppService.mainApp
    let before: String
    switch svc.status {
    case .enabled: before = "enabled"
    case .requiresApproval: before = "requiresApproval"
    case .notRegistered: before = "notRegistered"
    case .notFound: before = "notFound"
    @unknown default: before = "unknown"
    }
    print(before)
    do {
        switch action {
        case "status": break
        case "register": if svc.status != .enabled { try svc.register() }
        case "unregister": if svc.status == .enabled || svc.status == .requiresApproval { try svc.unregister() }
        default: FileHandle.standardError.write(Data("unknown --login-item action \(action)\n".utf8)); exit(2)
        }
    } catch {
        FileHandle.standardError.write(Data("\(error)\n".utf8))
        exit(1)
    }
    exit(0)
}

@MainActor
enum DryRun {
    static var objects: [AnyObject] = []
    static func keep(_ o: AnyObject) { objects.append(o) }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: StatusController?
    private var termSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        switch arg(after: "--appearance") {
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        default: break
        }
        let c = StatusController()
        controller = c
        // SIGTERM / SIGINT / SIGHUP and the other default-terminating signals (`kill`, `killall`, Ctrl-C,
        // some logouts) quit through the normal path,
        // so "Dark screen for agents" locks first.
        for sig in AgentWatchdog.quitSignals {
            signal(sig, SIG_IGN)
            let t = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            t.setEventHandler { NSApp.terminate(nil) }
            t.resume()
            termSources.append(t)
        }
        if let s = arg(after: "--open-menu-after"), let sec = Double(s) {
            DispatchQueue.main.asyncAfter(deadline: .now() + sec) { c.openMenu() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.willQuit()   // Keep screen on ends with the app; the lid setting (pmset) is left as it is
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}

import AppKit
import SwiftUI

/// Command-line arguments for development:
///   --scan <folder>        starts scanning that folder on launch
///   --snapshot <file>      saves a PNG of the app's own window (no screen recording
///                          permission needed, since the window is ours) and quits
///   --delay <seconds>      waits before capturing (default 2 s after the scan ends)
///   --appearance light|dark|system forces the appearance (without saving the preference)
///   --health <0…1>         forces the disk usage fraction (to see the palette)
///   --goal <id>            opens on that tab (home, map, cleanup, large, apps, clutter, security)
///   --run                  starts the --goal scan (in the UI nothing runs without the user)
///   --popover memory|cpu|network  opens that Overview card's popover (the capture includes all app windows)
///   --menubar render      with --snapshot, draws the menu bar panel off-screen (no click needed; it is
///                          the same view, without the popover window around it)
///   --menubar wait        with --snapshot, waits for the menu bar item's popover to be opened
///                          (click the icon; the app can't click its own icon on macOS 26+,
///                          which lives in a system scene) and captures only it, --delay after opening
///   --closewindow <s>      closes the main window after s seconds (tests that the app stays alive)
///
/// Flags WITHOUT a value (--nowait, --run) always go last: AppKit reads the
/// arguments as key/value pairs (NSArgumentDomain) and a lone flag in the middle
/// shifts the following pairs, which prevents the window from being created.
///   --nowait               captures after --delay even with a scan in progress
///   --hover <x,y>          moves the cursor to that point in the window before capturing
///   --verbose              logs each round of readings to stderr, and when they start and stop
///   --star-prompt          shows the GitHub star request now (normally once a day from the second day)
///   --collapsed            Cleanup opens with every group closed, so a screenshot shows no file paths
///   --agent-review         with --snapshot, renders the "Ask a Coding Agent" sheet with example items (no real paths)
///   --app-management       shows the "Allow Legroom to Remove Apps" alert with example items (moves nothing)
///   --fda-guide           shows the "Let Legroom Measure Every Folder" explanation (opens nothing)
///   --update-banner        shows the "update available" banner with a made-up next version (installs nothing)
///   --demo                 the whole app shows made-up data (DemoData), for the site's screenshots:
///                          the Overview (disk, memory, CPU, Wi-Fi, "Freed by Legroom", goals), the Map
///                          and Cleanup. No scan, no live readings, no real volumes, saved scans or
///                          totals, no Full Disk Access check, nothing published to the widget or Siri,
///                          and Move to Trash, Quit, Clean Memory and the speed test do nothing.
///                          Opens on the Overview; pick another screen with --goal (e.g. cleanup).
///                          Names follow the app language (-AppleLanguages "(pt-BR)").
///                          E.g. Legroom -AppleLanguages "(en)" -AppleLocale en_US --appearance dark
///                               --goal cleanup --snapshot /tmp/cleanup.png --demo
///   --demo-map             the same as --demo, opening on the Map
///                          E.g. Legroom -AppleLanguages "(pt-BR)" --snapshot /tmp/map.png --demo-map
enum DebugLaunch {
    static let verbose = CommandLine.arguments.contains("--verbose")
    /// `--collapsed`: Cleanup opens with every group closed (for public screenshots).
    static let collapsed = CommandLine.arguments.contains("--collapsed")
    /// `--agent-review`: with --snapshot, renders the "Ask a Coding Agent" sheet with example items.
    static let agentReview = CommandLine.arguments.contains("--agent-review")
    /// `--update-banner`: shows the update banner with a made-up version, for screenshots.
    static let updateBanner = CommandLine.arguments.contains("--update-banner")
    /// `--demo-map`: demo mode, opening on the Map.
    static let demoMap = CommandLine.arguments.contains("--demo-map")
    /// `--demo` (or `--demo-map`): every screen shows made-up data and nothing reads,
    /// scans or moves real files (public screenshots). Never set in normal use.
    static let demo = demoMap || CommandLine.arguments.contains("--demo")
    static func verboseLog(_ s: @autoclosure () -> String) { if verbose { log(s()) } }

    /// Called in the App's init, before any view: registers `--appearance`
    /// in the UserDefaults argument domain, which @AppStorage reads before
    /// the saved value, without overwriting the user's preference.
    static func early() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--appearance"), i + 1 < args.count,
              AppearanceMode(rawValue: args[i + 1]) != nil else { return }
        var domain = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        domain[AppearanceMode.key] = args[i + 1]
        UserDefaults.standard.setVolatileDomain(domain, forName: UserDefaults.argumentDomain)
    }

    @MainActor static func handle(state: AppState) {
        let args = CommandLine.arguments
        if args.contains("--snapshot") { log("handle: \(args.dropFirst().joined(separator: " "))") }
        func value(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        if let h = value("--health"), let f = Double(h) { state.healthOverride = f }
        if args.contains("--app-management") {
            state.appManagementBlock = .init(items: ["~/Library/Containers/com.example.app", "~/Library/Group Containers/ABCDE12345.com.example.app"],
                                             otherFailures: [])
        }
        if args.contains("--fda-guide") { state.showFullDiskAccessGuide = true }
        if demo {
            state.loadDemo(portuguese: SavedMapInfo.currentLanguage.hasPrefix("pt"))
            state.selectGoal(demoMap ? .map : .home)
        }
        let goalFlag = value("--goal").flatMap { Goal(rawValue: $0) }
        state.debugOpenMetric = value("--popover")
        let snapshot = value("--snapshot")
        let delay = Double(value("--delay") ?? "") ?? 2
        let noWait = args.contains("--nowait")
        let hover: CGPoint? = value("--hover").flatMap { v in
            let parts = v.split(separator: ",").compactMap { Double($0) }
            return parts.count == 2 ? CGPoint(x: parts[0], y: parts[1]) : nil
        }
        if let path = value("--scan") {
            let url = URL(fileURLWithPath: path)
            state.select(.folder(url, label: url.lastPathComponent))
            state.startScan()
        }
        if let secs = value("--closewindow").flatMap(Double.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + secs) {
                mainWindow?.performClose(nil)
                log("main window closed; app still alive")
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { log("3 s later: app still alive (visible windows: \(NSApp.windows.filter(\.isVisible).count))") }
            }
        }
        // --uninstall <app>: opens the uninstall review (moves nothing; only shows it)
        let uninstall = value("--uninstall")
        if let path = uninstall {
            let url = URL(fileURLWithPath: path)
            let node = FileNode(name: path, isDirectory: true, isHidden: false)
            node.allocatedSize = AppLeftovers.allocatedSize(url)
            state.startUninstall([node])
            // --confirm: actually uninstalls through the same path as the button (everything goes to the Trash)
            if args.contains("--confirm") {
                Task { @MainActor in
                    while state.pendingUninstall?.searching == true { try? await Task.sleep(for: .milliseconds(200)) }
                    log("uninstalling: \(state.pendingUninstall?.selected.count ?? 0) leftovers, \(Format.bytes(state.pendingUninstall?.selectedBytes ?? 0))")
                    state.confirmUninstall()
                    try? await Task.sleep(for: .seconds(8))
                    log("notice: \(state.trashNotice ?? "-") | error: \(state.errorMessage ?? "-")")
                    NSApp.terminate(nil)
                }
            }
            Task.detached {
                for l in AppLeftovers.find(for: [url]) { log("leftover: \(l.suggested ? "[x]" : "[ ]") \(l.kind.rawValue) | \(Format.bytes(l.bytes)) | \(l.url.path)") }
            }
        }
        // --turn-off <plist>: turns off one startup item through the same code as the button
        if let plist = value("--turn-off") {
            Task { @MainActor in
                let item = SecurityCheck.inspect(plist: URL(fileURLWithPath: plist), domain: .user)
                log("inspect: \(String(describing: item?.verdict))")
                if let item { log("turned off: \(await SecurityCheck.turnOff(item))") }
                exit(0)
            }
        }
        // --keyboard-lock-test: reports the Accessibility permission; if granted, locks for
        // 2 s, posts synthetic key presses, logs how many were blocked, captures the panel, unlocks
        if args.contains("--keyboard-lock-test") {
            let trusted = KeyboardLock.hasPermission(prompt: false)
            log("keyboard lock: accessibility permission = \(trusted)")
            guard trusted else { exit(0) }
            KeyboardLock.shared.lock()
            log("keyboard lock: locked = \(KeyboardLock.shared.isLocked)")
            for i in 0..<5 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3 + Double(i) * 0.1) {
                    // F18 (keycode 79): does nothing anywhere if it ever got through
                    CGEvent(keyboardEventSource: nil, virtualKey: 79, keyDown: true)?.post(tap: .cghidEventTap)
                    CGEvent(keyboardEventSource: nil, virtualKey: 79, keyDown: false)?.post(tap: .cghidEventTap)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                log("keyboard lock: blocked \(KeyboardLock.shared.blocked) of 5 key presses")
                if let path = value("--snapshot"), let w = NSApp.windows.first(where: { $0 is NSPanel && $0.isVisible }),
                   let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) {
                    try? NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                    log("panel captured: \(path)")
                }
                KeyboardLock.shared.unlock()
                log("keyboard lock: unlocked = \(!KeyboardLock.shared.isLocked)")
                exit(0)
            }
            return
        }
        // --dump-checkup: runs the Check-up and logs each startup item's verdict (no UI)
        if args.contains("--dump-checkup") {
            Task.detached {
                let r = SecurityCheck.run()
                for d in r.defenses { log("defense \(d.kind.rawValue): \(d.state) \(d.detail ?? "")") }
                if let s = r.appleScan { log("apple scan: \(s.date) scanners=\(s.scanners) findings=\(s.findings.map(\.family))") }
                for i in r.startup {
                    let reasons: String = { if case .review(let x) = i.verdict { return x.map(\.text).joined(separator: ", ") } else { return "" } }()
                    log("item \(i.label) [\(i.domain.rawValue)] verdict=\(i.verdict) \(reasons) notes=\(i.notes.map(\.text)) program=\(i.program ?? "-") app=\(i.ownerApp?.lastPathComponent ?? "-")")
                }
                exit(0)
            }
        }
        let menubar = value("--menubar")
        // --settings: opens the Settings window (to reproduce problems in it)
        if args.contains("--settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                log("settings opened")
            }
        }
        if let goalFlag {
            log("selecting goal \(goalFlag.rawValue)")
            state.selectGoal(goalFlag)
            log("goal selected")
            // --run: starts the goal's scan (development only; in the UI nothing runs on its own)
            if args.contains("--run") {
                if state.selectedSource == nil { state.refreshVolumes() }
                if goalFlag == .map { state.startScan() } else { state.runGoal(goalFlag) }
            }
        }
        guard let snapshot else { return }
        log("snapshot scheduled: \(snapshot) delay=\(delay) nowait=\(noWait)")
        // window centered on screen, so popovers fit in the capture
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            NSApp.windows.first(where: { $0.isVisible && $0.frame.height > 200 })?.center()
        }
        Task { @MainActor in
            // waits for the scan to finish (up to 10 min) and a bit more for the layout to settle
            let deadline = Date().addingTimeInterval(600)
            if !noWait {
                while (state.isScanning || !state.goalScanning.isEmpty || state.restoringMap) && Date() < deadline { try? await Task.sleep(for: .milliseconds(200)) }
            }
            if menubar == "wait" {
                log("waiting for the menu bar popover to open (click the icon)")
                let limit = Date().addingTimeInterval(120)
                while !(MenuBarPanel.hostWindow?.isVisible ?? false) && Date() < limit { try? await Task.sleep(for: .milliseconds(200)) }
            }
            try? await Task.sleep(for: .seconds(delay))
            if let hover { moveCursor(toWindowPoint: hover); try? await Task.sleep(for: .milliseconds(900)) }
            log("capturing (scanning=\(state.isScanning), error=\(state.errorMessage ?? "-"))")
            if menubar == "render" {
                let scheme = AppearanceMode(rawValue: value("--appearance") ?? "")?.colorScheme ?? .light
                let r = ImageRenderer(content: MenuBarPanel().environment(state).environment(\.colorScheme, scheme).environment(\.controlActiveState, .key))
                r.scale = 2
                if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: snapshot))
                }
            } else if menubar != nil {
                // only the menu bar popover (the icon lives in a system scene and isn't included in the capture)
                capture(windows: [MenuBarPanel.hostWindow].compactMap { $0 }.filter(\.isVisible), to: snapshot)
            } else if agentReview {
                // example items only: a public screenshot must not show the home folder's paths
                let home = "/Users/example/Library"
                let day: TimeInterval = 86_400
                let items = [
                    AgentReview.Item(path: "\(home)/Caches/com.example.browser", bytes: 1_240_000_000, modified: Date().addingTimeInterval(-40 * day),
                                     category: "App caches", needsReview: false, note: "Apps rebuild these when needed."),
                    AgentReview.Item(path: "\(home)/Developer/Xcode/DerivedData/MyApp-abc123", bytes: 3_800_000_000, modified: Date().addingTimeInterval(-3 * day),
                                     category: "Xcode DerivedData", needsReview: false, note: "Build products Xcode recreates."),
                    AgentReview.Item(path: "\(home)/Developer/Xcode/Archives/2026-11-20", bytes: 620_000_000, modified: Date().addingTimeInterval(-14 * day),
                                     category: "Xcode archives", needsReview: true, note: "Builds you shipped; keep the ones you may need to symbolicate."),
                ]
                let request = AgentReviewRequest(items: items, ids: Dictionary(uniqueKeysWithValues: items.map { ($0.path, UUID()) }))
                let sample = "Most of this is safe. Keep the archive: it is the build you shipped on Nov 20.\n\n```legroom-keep\n\(home)/Developer/Xcode/Archives/2026-11-20\n```"
                let scheme = AppearanceMode(rawValue: value("--appearance") ?? "")?.colorScheme ?? .light
                let r = ImageRenderer(content: AgentReviewSheet(request: request, keep: { _ in }, flat: true, sampleAnswer: sample)
                    .environment(\.colorScheme, scheme).environment(\.controlActiveState, .key))
                r.scale = 2
                if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: snapshot))
                }
            } else if uninstall != nil {
                while state.pendingUninstall?.searching == true { try? await Task.sleep(for: .milliseconds(200)) }
                try? await Task.sleep(for: .seconds(1))
                // the SwiftUI sheet isn't included in window captures; render the review directly
                let r = ImageRenderer(content: UninstallSheet(flat: true).environment(state).environment(\.colorScheme, .light).environment(\.controlActiveState, .key))
                r.scale = 2
                if let img = r.nsImage, let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: snapshot))
                }
                state.pendingUninstall = nil
            } else {
                captureMainWindow(to: snapshot)
            }
            log("quitting")
            let saveDeadline = Date().addingTimeInterval(30)
            while MapStore.isSaving && Date() < saveDeadline { try? await Task.sleep(for: .milliseconds(100)) }
            NSApp.terminate(nil)
            exit(0)
        }
    }

    static func log(_ s: String) { FileHandle.standardError.write(("[legroom] " + s + "\n").data(using: .utf8)!) }

    /// Moves the real cursor (HID event) to a point in the window, measured
    /// from the top-left corner, to capture hover states.
    @MainActor static func moveCursor(toWindowPoint p: CGPoint) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.frame.height > 200 }),
              let screen = window.screen ?? NSScreen.main else { return }
        let f = window.frame
        // CoreGraphics screen coordinates have their origin at the top left
        let global = CGPoint(x: f.minX + p.x, y: screen.frame.maxY - f.maxY + p.y)
        if let e = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: global, mouseButton: .left) {
            e.post(tap: .cghidEventTap)
        }
        CGWarpMouseCursorPosition(global)
        if let e = CGEvent(mouseEventSource: nil, mouseType: .mouseMoved, mouseCursorPosition: CGPoint(x: global.x + 1, y: global.y), mouseButton: .left) {
            e.post(tap: .cghidEventTap)
        }
        // Besides the HID event, delivers a synthetic mouseMoved straight to the window,
        // so SwiftUI tracking areas react even without accessibility
        // permission.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        let local = NSPoint(x: p.x, y: window.contentLayoutRect.height - p.y + (window.frame.height - window.contentLayoutRect.height) * 0)
        for dx in [0.0, 1.0, 2.0] {
            if let ev = NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: local.x + dx, y: local.y), modifierFlags: [],
                                           timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                           context: nil, eventNumber: 0, clickCount: 0, pressure: 0) {
                window.sendEvent(ev)
            }
        }
    }

    @MainActor static var mainWindow: NSWindow? {
        NSApp.windows.first { ($0.identifier?.rawValue ?? "").hasPrefix(LegroomApp.mainWindowID) && $0.isVisible }
    }

    @MainActor static func captureMainWindow(to path: String) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.frame.height > 200 }) else { return }
        // all of the app's visible windows (including popovers), except the menu bar icon
        let visible = NSApp.windows.filter { $0.isVisible && $0.alphaValue > 0 && $0 !== MenuBarPanel.hostWindow
            && !String(describing: type(of: $0)).contains("StatusBar") }
        capture(windows: visible, around: window, to: path)
    }

    /// Captures these windows of the app itself, cropped to the union of their frames.
    @MainActor static func capture(windows visible: [NSWindow], around base: NSWindow? = nil, to path: String) {
        // the menu bar icon (NSStatusItemScene, macOS 26+) has a window number outside the CGWindowID range
        let visible = visible.filter { $0.windowNumber > 0 && $0.windowNumber <= Int(UInt32.max) }
        guard let window = base ?? visible.first else { log("nothing to capture"); return }
        let ids = visible.map { CGWindowID($0.windowNumber) } as [CGWindowID]
        let union = visible.reduce(window.frame) { $0.union($1.frame) }
        guard let screen = NSScreen.screens.first ?? window.screen else { return }
        // CoreGraphics uses an origin at the top of the main screen
        let cgBounds = CGRect(x: union.minX, y: screen.frame.maxY - union.maxY, width: union.width, height: union.height)
        // CoreGraphics expects the IDs stored directly as pointers in the CFArray
        var ptrs: [UnsafeRawPointer?] = ids.map { UnsafeRawPointer(bitPattern: UInt($0)) }
        guard let array = CFArrayCreate(nil, &ptrs, ptrs.count, nil),
              let cg = CGImage(windowListFromArrayScreenBounds: cgBounds, windowArray: array, imageOption: [.boundsIgnoreFraming, .bestResolution]) else {
            log("capture failed (\(ids.count) windows)"); return
        }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: URL(fileURLWithPath: path))
    }
}


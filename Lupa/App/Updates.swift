import AppKit
import Combine
import Sparkle
import SwiftUI

/// In-app updates with Sparkle.
///
/// The feed is `appcast.xml` at the root of the GitHub repository (SUFeedURL in
/// Info.plist); each entry points to the notarized DMG of a GitHub Release and is
/// signed with an EdDSA key that only the maintainer has (SUPublicEDKey).
///
/// Nothing happens without the user agreeing: on the second launch Sparkle asks
/// whether to check for updates automatically, and the choice can be changed in
/// Settings. "Check for Updates…" in the app menu checks on demand.
///
/// When a scheduled check finds an update, Sparkle doesn't open its window: a small
/// banner in the main window says so (gentle reminders, `UserDriverDelegate`), and
/// "Update and Restart" brings Sparkle's window in for that update. If Sparkle already
/// downloaded it in the background, the same button installs it and relaunches.
///
/// Debug builds don't start the updater (they'd offer to replace the development
/// copy); `--check-updates` turns it on for testing. `--update-banner` shows the
/// banner with a made-up version (screenshots; the button installs nothing).
@MainActor
final class Updates: ObservableObject {
    static let shared = Updates()

    let controller: SPUStandardUpdaterController
    @Published private(set) var canCheck = false
    @Published private(set) var banner = UpdateBannerState()
    /// Sparkle's "install now and relaunch" block for an update downloaded in the background.
    private var installNow: (() -> Void)?
    /// `--update-banner`: the banner is for show only.
    private let demo = DebugLaunch.updateBanner
    private var bag: Set<AnyCancellable> = []

    var updater: SPUUpdater { controller.updater }

    private init() {
        controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: delegate, userDriverDelegate: userDriverDelegate)
        delegate.owner = self
        userDriverDelegate.owner = self
        updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.canCheck = $0 }
            .store(in: &bag)
        if demo {
            let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
            banner.found(version: UpdateBannerState.demoVersion(after: current))
        }
    }

    /// Starts Sparkle's scheduler. Called a moment after launch: on the second launch
    /// Sparkle asks its question, and with that window already up the main one never opened.
    func start() {
        #if DEBUG
        guard CommandLine.arguments.contains("--check-updates") else { return }
        controller.startUpdater()
        // probe the feed silently and log the result (no UI)
        updater.checkForUpdateInformation()
        #else
        guard !CommandLine.arguments.contains("--snapshot") else { return }
        controller.startUpdater()
        #endif
    }

    private let delegate = UpdaterDelegate()
    private let userDriverDelegate = UserDriverDelegate()

    /// "Check for Updates…". While an update downloaded in the background is held for
    /// the banner, Sparkle's session stays open (no new check can start), so the menu
    /// offers to install that one instead, like Sparkle's own "ready to install" alert.
    func checkForUpdates() {
        if case .ready(let version) = banner.phase, installNow != nil {
            Trail.note("updates: on-demand check while \(version) is ready; asking to install")
            confirmReadyInstall(version: version)
            return
        }
        Trail.note("updates: checking on demand")
        controller.checkForUpdates(nil)
    }

    var canCheckOrInstall: Bool { canCheck || (banner.isReady && installNow != nil) }

    /// "Update and Restart" on the banner.
    func updateFromBanner() {
        if demo {
            Trail.note("updates: banner button pressed (demo, nothing to install)")
            banner.dismiss()
            return
        }
        if let installNow {
            Trail.note("updates: installing \(banner.version ?? "?") from the banner; Sparkle relaunches the app")
            installNow()
        } else {
            // Sparkle's window for this update, with its Install / Install and Relaunch flow
            Trail.note("updates: banner opens Sparkle's window for \(banner.version ?? "?")")
            updater.checkForUpdates()
        }
    }

    /// × on the banner: hidden until the next launch (Sparkle keeps its own schedule).
    func dismissBanner() {
        Trail.note("updates: banner dismissed until next launch")
        banner.dismiss()
    }

    private func confirmReadyInstall(version: String) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Legroom \(version) is ready to install.")
        alert.informativeText = String(localized: "It was downloaded in the background and installs when Legroom quits. Update now to restart right away.")
        alert.addButton(withTitle: String(localized: "Update and Restart"))
        alert.addButton(withTitle: String(localized: "Not Now"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { updateFromBanner() }
    }

    // MARK: Sparkle callbacks (main thread)

    fileprivate func scheduledUpdateFound(_ version: String) {
        Trail.note("updates: \(version) found by a scheduled check; showing the banner instead of Sparkle's window")
        banner.found(version: version)
    }

    fileprivate func sparkleTookOver(_ why: String) {
        guard !banner.isReady, banner.phase != .hidden else { return }
        Trail.note("updates: banner hidden (\(why))")
        banner.sparkleTookOver()
    }

    fileprivate func readyToInstall(_ version: String, block: @escaping () -> Void) {
        Trail.note("updates: \(version) downloaded in the background; banner offers to install it now")
        installNow = block
        banner.readyToInstall(version: version)
    }

    /// Mirrors Sparkle's own setting (stored in the app's defaults).
    var automaticallyChecks: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue; objectWillChange.send() }
    }
}

/// Logs what Sparkle decides. In Debug, LEGROOM_FEED_URL points it at a test feed.
final class UpdaterDelegate: NSObject, SPUUpdaterDelegate {
    weak var owner: Updates?

    func feedURLString(for updater: SPUUpdater) -> String? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["LEGROOM_FEED_URL"]
        #else
        return nil
        #endif
    }
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        Trail.note("updates: found \(item.displayVersionString) (\(item.versionString))")
    }
    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) {
        Trail.note("updates: up to date (\((error as NSError).code))")
    }
    func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) {
        Trail.note("updates: aborted: \(error.localizedDescription)")
    }
    /// Downloaded in the background (automatic downloads on): keep Sparkle's block so the
    /// banner can install now and relaunch. Sparkle still installs on quit if it's never used.
    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock immediateInstallHandler: @escaping () -> Void) -> Bool {
        guard let owner else { return false }
        let version = item.displayVersionString
        MainActor.assumeIsolated { owner.readyToInstall(version, block: immediateInstallHandler) }
        return true
    }
}

/// Gentle reminders: scheduled checks show the banner instead of Sparkle's window.
/// Checks the user starts ("Check for Updates…") are always shown by Sparkle, as before.
final class UserDriverDelegate: NSObject, SPUStandardUserDriverDelegate {
    weak var owner: Updates?

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }
    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        // Sparkle shows user-initiated checks itself (handleShowingUpdate is true then)
        guard !handleShowingUpdate, let owner else { return }
        let version = update.displayVersionString
        MainActor.assumeIsolated { owner.scheduledUpdateFound(version) }
    }
    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        guard let owner else { return }
        MainActor.assumeIsolated { owner.sparkleTookOver("Sparkle's window has the user's attention") }
    }
    func standardUserDriverWillFinishUpdateSession() {
        guard let owner else { return }
        MainActor.assumeIsolated { owner.sparkleTookOver("Sparkle's update session ended") }
    }
}

/// "Check for Updates…" for the app menu.
struct CheckForUpdatesButton: View {
    @ObservedObject var updates = Updates.shared
    var body: some View {
        Button("Check for Updates…") { updates.checkForUpdates() }
            .disabled(!updates.canCheckOrInstall)
    }
}

import Foundation

/// What the in-app update banner shows. Only state, no Sparkle and no UI, so the
/// test target can compile it on its own.
///
/// - `available`: a scheduled check found an update and Sparkle let us show it
///   gently (no window of its own). The button brings Sparkle's update window
///   into focus, with its usual Install / Install and Relaunch flow.
/// - `ready`: Sparkle already downloaded the update in the background and handed
///   us the block that installs it and relaunches. The button runs that block.
///
/// Dismissing (×) hides the banner until the next launch, whatever happens next.
struct UpdateBannerState: Equatable {
    enum Phase: Equatable {
        case hidden
        case available(version: String)
        case ready(version: String)
    }

    private(set) var phase: Phase = .hidden
    private(set) var dismissed = false

    /// What is on screen: nothing once dismissed.
    var shown: Phase { dismissed ? .hidden : phase }

    var version: String? {
        switch shown {
        case .hidden: return nil
        case .available(let v), .ready(let v): return v
        }
    }

    var isReady: Bool { if case .ready = phase { return true } else { return false } }

    /// A scheduled check found an update. A download that is already ready wins.
    mutating func found(version: String) {
        if isReady { return }
        phase = .available(version: version)
    }

    /// The update is downloaded and can be installed right now.
    mutating func readyToInstall(version: String) {
        phase = .ready(version: version)
    }

    /// Sparkle's own window got the user's attention, or its session ended
    /// (skipped, dismissed, error): the reminder is no longer needed. A ready
    /// download stays, because it still installs on quit and the block still works.
    mutating func sparkleTookOver() {
        if case .available = phase { phase = .hidden }
    }

    /// × on the banner: hidden until the next launch.
    mutating func dismiss() { dismissed = true }

    /// The version a `--update-banner` screenshot shows: the next patch after `current`.
    static func demoVersion(after current: String) -> String {
        var parts = current.split(separator: ".").map(String.init)
        guard let last = parts.last, let n = Int(last) else { return current + ".1" }
        parts[parts.count - 1] = String(n + 1)
        return parts.joined(separator: ".")
    }
}

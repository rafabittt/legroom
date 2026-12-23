import AppKit

/// Asks for a star on GitHub, at most three times in all and 30 days apart. Legroom can't see whether
/// someone starred the repository (that would need their GitHub sign-in), so it
/// stops asking once they press "Star on GitHub" or "I Already Did".
/// The first day of use is left alone.
enum StarPrompt {
    static let repository = URL(string: "https://github.com/rafabittt/legroom")!

    private static let firstSeenKey = "starPrompt.firstSeen"
    private static let lastShownKey = "starPrompt.lastShown"
    private static let timesShownKey = "starPrompt.timesShown"
    private static let doneKey = "starPrompt.done"
    /// `--star-prompt` (last on the command line): shows it now, ignoring the rules.
    private static let forced = CommandLine.arguments.contains("--star-prompt")
    /// Only for `--star-prompt`; normally the date of the last time is what stops repeats.
    @MainActor private static var shownThisRun = false

    @MainActor
    static func showIfDue() {
        guard forced ? !shownThisRun : isDue() else { return }
        // A moment after the window appears, so it doesn't pop up over an empty screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard forced ? !shownThisRun : isDue() else { return }
            // Another question is open (Sparkle's): one at a time, this one waits for next time.
            guard !Updates.shared.updater.sessionInProgress else { return }
            shownThisRun = true
            show()
        }
    }

    private static func isDue(now: Date = .now) -> Bool {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: doneKey) { return false }
        if CommandLine.arguments.contains("--snapshot") { return false }
        guard let firstSeen = defaults.object(forKey: firstSeenKey) as? Date else {
            defaults.set(now, forKey: firstSeenKey)
            return false
        }
        let lastShown = defaults.object(forKey: lastShownKey) as? Date
        return StarPromptSchedule.isDue(firstSeen: firstSeen, lastShown: lastShown,
                                        timesShown: StarPromptSchedule.timesShown(saved: defaults.object(forKey: timesShownKey) as? Int,
                                                                                                  firstSeen: firstSeen, lastShown: lastShown),
                                        now: now)
    }

    @MainActor
    private static func show() {
        let defaults = UserDefaults.standard
        let before = StarPromptSchedule.timesShown(saved: defaults.object(forKey: timesShownKey) as? Int,
                                                   firstSeen: defaults.object(forKey: firstSeenKey) as? Date,
                                                   lastShown: defaults.object(forKey: lastShownKey) as? Date)
        defaults.set(before + 1, forKey: timesShownKey)
        defaults.set(Date.now, forKey: lastShownKey)

        let alert = NSAlert()
        alert.messageText = String(localized: "Enjoying Legroom?")
        alert.informativeText = String(localized: "Legroom is free and open source. A star on GitHub helps more people find it.")
        alert.addButton(withTitle: String(localized: "Star on GitHub"))
        alert.addButton(withTitle: String(localized: "Not Now"))
        alert.addButton(withTitle: String(localized: "I Already Did"))

        let handle: (NSApplication.ModalResponse) -> Void = { response in
            switch response {
            case .alertFirstButtonReturn:
                UserDefaults.standard.set(true, forKey: doneKey)
                NSWorkspace.shared.open(repository)
            case .alertThirdButtonReturn:
                UserDefaults.standard.set(true, forKey: doneKey)
            default:
                break   // Not Now: asks again in 30 days, three times in all
            }
        }

        if let window = NSApp.mainWindow ?? NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }),
           window.attachedSheet == nil {
            alert.beginSheetModal(for: window, completionHandler: handle)
        } else {
            NSApp.activate()
            handle(alert.runModal())
        }
    }
}

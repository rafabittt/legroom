import Foundation

/// Moves to the Trash what belongs to the system (root), such as apps installed by
/// a .pkg in /Applications/<folder>. Legroom never asks for or stores a password: Finder
/// asks, in macOS's own authorization window, just like dragging to the Trash.
/// The item lands in the Trash with "Put Back" working.
enum TrashMover {
    static func isPermissionError(_ error: Error) -> Bool {
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain, [NSFileWriteNoPermissionError, NSFileReadNoPermissionError].contains(ns.code) { return true }
        if let u = ns.userInfo[NSUnderlyingErrorKey] as? NSError, u.domain == NSPOSIXErrorDomain, [Int(EACCES), Int(EPERM)].contains(u.code) { return true }
        return ns.domain == NSPOSIXErrorDomain && [Int(EACCES), Int(EPERM)].contains(ns.code)
    }

    /// Pane of System Settings › Privacy & Security › App Management.
    static let appManagementSettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!

    /// macOS lets an app move other apps, and their data folders in ~/Library/Containers and
    /// ~/Library/Group Containers, only with the App Management permission. Without it the
    /// move fails even though the files belong to the person, and macOS shows "Legroom was
    /// prevented from modifying apps on your Mac". Finder can't do it for us either (it fails
    /// with "Operation not permitted"), and no administrator password helps.
    /// Called only after a move failed with a permission error.
    static func needsAppManagement(_ path: String, home: String = NSHomeDirectory(), ownedByUser: Bool) -> Bool {
        let p = TrashGuard.normalized(path)
        let library = TrashGuard.normalized(home) + "/Library/"
        if ["Containers/", "Group Containers/"].contains(where: { p.hasPrefix(library + $0) }) { return true }
        // an app the person owns can be moved without a password, so the block came from macOS
        return ownedByUser && p.hasSuffix(".app")
    }

    static func isOwnedByUser(_ url: URL) -> Bool {
        let owner = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.ownerAccountID] as? NSNumber
        return owner?.uint32Value == getuid()
    }

    /// What may be handed to Finder. Finder follows a link and would move its target instead,
    /// so links never go; the rest is checked again because time passed since the first check.
    /// `identities` is what was read at each of them, when known.
    static func finderTargets(_ urls: [URL], identities: [URL: FileIdentity] = [:], home: String = NSHomeDirectory()) -> [URL] {
        urls.compactMap { url in
            guard TrashGuard.refusal(for: url, wasLink: false, identity: identities[url], home: home) == nil,
                  let real = TrashGuard.realLocation(url.path) else { return nil }
            return URL(fileURLWithPath: real)
        }
    }

    /// Asks Finder to move everything at once (a single password prompt).
    /// Returns when Finder finishes or the person cancels.
    static func trashWithFinder(_ requested: [URL], identities: [URL: FileIdentity] = [:]) async {
        let urls = finderTargets(requested, identities: identities)
        guard !urls.isEmpty else { return }
        let script = """
        on run argv
            set targets to {}
            repeat with p in argv
                set end of targets to (POSIX file (p as text) as alias)
            end repeat
            with timeout of 600 seconds
                tell application "Finder" to delete targets
            end timeout
        end run
        """
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            // the paths go in as arguments (argv), never inside the script text, so no file name can change the script
            p.arguments = ["-e", script] + urls.map(\.path)
            p.environment = SystemTool.environment
            p.standardOutput = FileHandle.nullDevice
            let err = Pipe()
            p.standardError = err
            p.terminationHandler = { proc in
                let msg = String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                if proc.terminationStatus != 0 { Trail.note("Finder didn't move: \(msg.trimmingCharacters(in: .whitespacesAndNewlines))") }
                c.resume()
            }
            do { try p.run() } catch { c.resume() }
        }
    }
}

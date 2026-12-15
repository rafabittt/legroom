import Foundation

/// Whether Legroom has Full Disk Access. With no public API to ask, it tries
/// opening files macOS only lets you read with that access (the system's
/// permissions database and the Safari folder). Nothing is read beyond opening them.
enum FullDiskAccess {
    static var granted: Bool {
        let probes = [
            "/Library/Application Support/com.apple.TCC/TCC.db",
            NSHomeDirectory() + "/Library/Application Support/com.apple.TCC/TCC.db",
            NSHomeDirectory() + "/Library/Safari",
        ]
        for path in probes where FileManager.default.fileExists(atPath: path) {
            let fd = open(path, O_RDONLY)
            if fd >= 0 { close(fd); return true }
            if errno == EPERM || errno == EACCES { continue }
        }
        return false
    }

    /// Where to send the user to grant it. macOS 27.3 dropped the link straight to
    /// the Full Disk Access list (Privacy_AllFiles), so from 27.3 on Legroom opens
    /// Privacy & Security and the explanation tells the user where to go from there.
    static func settingsURL(for version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> URL {
        if hasDirectLink(version) {
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
        }
        return URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")!
    }

    /// Before macOS 27.3, Settings opens straight on the Full Disk Access list.
    static func hasDirectLink(_ version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> Bool {
        (version.majorVersion, version.minorVersion) < (27, 3)
    }

    /// The explanation shown before opening Settings. From macOS 27.3 the user can
    /// also allow only some folders, which Legroom handles: it measures what it can open.
    static var guideMessage: String {
        var text = String(localized: "Legroom needs Full Disk Access to measure folders macOS keeps private, like Mail, Messages and other apps' data. Without it, those folders show as No Access and the map leaves them out.")
        text += "\n\n"
        if hasDirectLink() {
            text += String(localized: "In System Settings, turn on Legroom in the Full Disk Access list. If Legroom isn't there, click + and choose it in Applications. Then come back and scan again.")
        } else {
            text += String(localized: "In System Settings › Privacy & Security, open Full Disk Access and choose Legroom from the list. You can allow every folder, or only the ones you want measured. Then come back and scan again.")
        }
        return text
    }
}

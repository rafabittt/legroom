import Foundation

/// Which file or folder it is, whatever its name: the volume and the number the file system gave it.
/// Another item that takes the same path has another number. Editing a file in place keeps it;
/// programs that save by replacing the file give it a new one.
struct FileIdentity: Equatable {
    /// nil when unknown: macOS may number the volumes differently after a restart,
    /// so a saved scan only keeps the inode.
    var device: Int32?
    var inode: UInt64

    init(device: Int32?, inode: UInt64) {
        self.device = device
        self.inode = inode
    }

    init(_ st: stat) { self.init(device: st.st_dev, inode: UInt64(st.st_ino)) }

    /// What is at `path` now (a link itself, not its target), or nil if nothing is.
    init?(path: String) {
        var st = stat()
        guard lstat(path, &st) == 0 else { return nil }
        self.init(st)
    }

    func isSameItem(as other: FileIdentity) -> Bool {
        guard inode == other.inode else { return false }
        guard let device, let theirs = other.device else { return true }
        return device == theirs
    }
}

/// The last check before anything goes to the Trash. Whatever screen asked for it,
/// Legroom never moves the system, a volume, the home folder itself or the folders
/// macOS keeps in it (Desktop, Documents, Library…), and it never acts on a path
/// that changed since the scan (gone, or replaced by a link or by another item).
enum TrashGuard {
    enum Refusal: Equatable {
        case protected      // system area, volume root, home folder or one of its standard folders
        case missing        // no longer there
        case becameLink     // was a file or folder at scan time, is now a symbolic link
        case replaced       // another file or folder took its place since it was read
    }

    /// Folders never moved, at any depth below them.
    static let protectedTrees = ["/System", "/bin", "/sbin", "/usr/bin", "/usr/sbin", "/usr/lib", "/usr/libexec", "/usr/share",
                                 "/private/var/db", "/Library/Apple"]

    /// Folders never moved themselves (what's inside them can be).
    static func protectedExactly(home: String) -> Set<String> {
        let inHome = ["Desktop", "Documents", "Downloads", "Library", "Movies", "Music", "Pictures", "Public", "Applications",
                      "Library/Application Support", "Library/Caches", "Library/Containers", "Library/Group Containers",
                      "Library/Preferences", "Library/LaunchAgents", "Library/Logs", "Library/Mail", "Library/Mobile Documents",
                      ".Trash"].map { home + "/" + $0 }
        return Set(["/", "/Applications", "/Library", "/Users", "/Volumes", "/private", "/private/var", "/private/tmp", "/usr", "/usr/local",
                    "/opt", "/cores", "/etc", "/tmp", "/var", "/System/Volumes/Data", home] + inHome)
    }

    /// Why `url` must not be moved, or nil if it may.
    /// `wasLink` is what the scan saw (nil when unknown): a path that turned into a link since then is refused.
    /// `identity` is the item that was read (nil when unknown): a different one at the same path is refused.
    static func refusal(for url: URL, wasLink: Bool? = nil, identity: FileIdentity? = nil, home: String = NSHomeDirectory()) -> Refusal? {
        let path = normalized(url.path)
        if isProtected(path, home: normalized(home)) { return .protected }
        // a folder on the way may be a link: what counts is where the item really is
        if let real = realLocation(path), isProtected(real, home: normalized(home)) || isProtected(real, home: resolved(home) ?? home) { return .protected }
        var st = stat()
        guard lstat(path, &st) == 0 else { return .missing }
        if wasLink == false, (st.st_mode & S_IFMT) == S_IFLNK { return .becameLink }
        if let identity, !identity.isSameItem(as: FileIdentity(st)) { return .replaced }
        if isVolumeRoot(path) { return .protected }
        return nil
    }

    static func isProtected(_ path: String, home: String) -> Bool {
        if protectedExactly(home: home).contains(path) { return true }
        return protectedTrees.contains { path == $0 || path.hasPrefix($0 + "/") }
    }

    /// For the screens: true when asking to move this path would always end in a refusal.
    static func neverMoves(_ path: String, home: String = NSHomeDirectory()) -> Bool {
        isProtected(normalized(path), home: normalized(home))
    }

    /// Standard form for comparing: no trailing slash, no "." or "..", no double slashes.
    /// Links in the path are not resolved on purpose: the Trash moves the link itself, not its target.
    static func normalized(_ path: String) -> String {
        var parts: [Substring] = []
        for part in path.split(separator: "/", omittingEmptySubsequences: true) {
            if part == "." { continue }
            if part == ".." { _ = parts.popLast(); continue }
            parts.append(part)
        }
        return "/" + parts.joined(separator: "/")
    }

    /// Where the item itself is, with the links in the folders above it followed (the item's own link is not).
    static func realLocation(_ path: String) -> String? {
        let url = URL(fileURLWithPath: normalized(path))
        guard url.path != "/", let parent = resolved(url.deletingLastPathComponent().path) else { return nil }
        return normalized(parent + "/" + url.lastPathComponent)
    }

    static func isLink(_ path: String) -> Bool {
        var st = stat()
        return lstat(path, &st) == 0 && (st.st_mode & S_IFMT) == S_IFLNK
    }

    /// Unlike `fileExists`, also true for a link whose target is gone.
    static func exists(_ path: String) -> Bool {
        var st = stat()
        return lstat(path, &st) == 0
    }

    private static func resolved(_ path: String) -> String? {
        guard let real = realpath(path, nil) else { return nil }
        defer { free(real) }
        return String(cString: real)
    }

    private static func isVolumeRoot(_ path: String) -> Bool {
        let url = URL(fileURLWithPath: path)
        guard let volume = try? url.resourceValues(forKeys: [.volumeURLKey]).volume else { return false }
        return normalized(volume.path) == path
    }
}

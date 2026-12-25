import Foundation
import Testing

@Suite("What may go to the Trash")
struct TrashGuardTests {
    let home = "/Users/someone"

    @Test("System areas, volumes and the home's own folders are never moved",
          arguments: ["/", "/System", "/System/Library/CoreServices", "/usr/bin/true", "/bin", "/Applications", "/Library",
                      "/Users", "/Volumes", "/private/var/db/receipts", "/Users/someone", "/Users/someone/Documents",
                      "/Users/someone/Library", "/Users/someone/Library/Caches", "/Users/someone/.Trash"])
    func protected(path: String) {
        #expect(TrashGuard.neverMoves(path, home: home))
    }

    @Test("What Legroom normally offers stays allowed",
          arguments: ["/Applications/Nod.app", "/Users/someone/Library/Caches/com.spotify.client",
                      "/Users/someone/Library/Application Support/Nod", "/Users/someone/Downloads/old.dmg",
                      "/Users/someone/Library/LaunchAgents/com.example.helper.plist", "/usr/local/Cellar/old",
                      "/Library/LaunchDaemons/com.example.daemon.plist"])
    func allowed(path: String) {
        #expect(!TrashGuard.neverMoves(path, home: home))
    }

    @Test("Tricks in the path don't get around the rules",
          arguments: ["/Users/someone/Downloads/..", "/Users/someone//Documents/", "/Applications/Nod.app/../..",
                      "/System/./Library", "/Users/someone/Library/Caches/"])
    func normalizedTricks(path: String) {
        #expect(TrashGuard.neverMoves(path, home: home))
    }

    @Test func missingFileIsRefused() {
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        #expect(TrashGuard.refusal(for: url, home: home) == .missing)
    }

    @Test func fileThatBecameALinkIsRefused() throws {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let link = dir.appendingPathComponent("cache")
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "/System")
        #expect(TrashGuard.refusal(for: link, wasLink: false, home: home) == .becameLink)
        // a link that was already a link at scan time is fine: the Trash moves the link, not /System
        #expect(TrashGuard.refusal(for: link, wasLink: true, home: home) == nil)
    }

    @Test func ordinaryTemporaryFileIsAllowed() throws {
        let file = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try Data("x".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(TrashGuard.refusal(for: file, wasLink: false, home: home) == nil)
    }

    /// A folder with one file and one subfolder, both read by the scanner.
    private func scanned() throws -> (dir: URL, tree: FileNode) {
        let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("folder"), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: dir.appendingPathComponent("file"))
        return (dir, try FTSScanner(root: dir, token: CancelToken(), onProgress: { _ in }).run())
    }

    @Test func whatTheScanSawIsAllowedWhileItIsStillThere() throws {
        let (dir, tree) = try scanned()
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(tree.children.count == 2)
        for node in [tree] + tree.children {
            #expect(node.identity != nil && node.identity == FileIdentity(path: node.path))
            #expect(TrashGuard.refusal(for: node.url, wasLink: false, identity: node.identity, home: home) == nil)
        }
        // edited in place: still the same file
        let handle = try FileHandle(forWritingTo: dir.appendingPathComponent("file"))
        try handle.write(contentsOf: Data("new content".utf8))
        try handle.close()
        let file = try #require(tree.children.first { !$0.isDirectory })
        #expect(TrashGuard.refusal(for: file.url, identity: file.identity, home: home) == nil)
    }

    @Test("Another item that took the same path is refused", arguments: ["file", "folder"])
    func replacedItemIsRefused(name: String) throws {
        let fm = FileManager.default
        let (dir, tree) = try scanned()
        defer { try? fm.removeItem(at: dir) }
        let node = try #require(tree.children.first { $0.name == name })
        let read = try #require(node.identity)
        // the original steps aside, so the new one can't get the same number
        try fm.moveItem(at: node.url, to: dir.appendingPathComponent("aside"))
        if node.isDirectory {
            try fm.createDirectory(at: node.url, withIntermediateDirectories: false)
        } else {
            try Data("old".utf8).write(to: node.url)
        }
        #expect(TrashGuard.refusal(for: node.url, wasLink: false, identity: node.identity, home: home) == .replaced)
        #expect(TrashMover.finderTargets([node.url], home: home).count == 1)
        #expect(TrashMover.finderTargets([node.url], identities: [node.url: read], home: home).isEmpty)
    }

    @Test func volumeOnlyCountsWhenBothAreKnown() {
        let read = FileIdentity(device: 1, inode: 7)
        #expect(!read.isSameItem(as: FileIdentity(device: 2, inode: 7)))
        #expect(read.isSameItem(as: FileIdentity(device: nil, inode: 7)))
        #expect(!read.isSameItem(as: FileIdentity(device: nil, inode: 8)))
    }
}

@Suite("Running macOS tools")
struct SystemToolTests {
    @Test func runsASystemToolWithItsOutput() throws {
        let result = try #require(SystemTool.run("/bin/echo", ["hello"]))
        #expect(result.succeeded)
        #expect(result.output == "hello\n")
    }

    @Test("Only tools inside the system folders run",
          arguments: ["/tmp/evil", "/Users/someone/bin/tool", "/usr/local/bin/brew", "/bin/../tmp/evil", "relative/tool"])
    func refusesOtherPaths(path: String) {
        #expect(SystemTool.run(path, []) == nil)
    }

    @Test func argumentsAreNotAShellLine() throws {
        let result = try #require(SystemTool.run("/bin/echo", ["$(whoami); rm -rf ~"]))
        #expect(result.output == "$(whoami); rm -rf ~\n")
    }

    @Test func environmentIsMinimal() throws {
        let result = try #require(SystemTool.run("/usr/bin/env", []))
        let names = Set(result.output.split(separator: "\n").compactMap { $0.split(separator: "=").first.map(String.init) })
        #expect(names == ["PATH", "LANG", "LC_ALL"])
    }

    @Test func stopsAToolThatHangs() throws {
        let started = Date()
        let result = try #require(SystemTool.run("/bin/sleep", ["30"], timeout: 1))
        #expect(!result.succeeded)
        #expect(Date().timeIntervalSince(started) < 5)
    }
}

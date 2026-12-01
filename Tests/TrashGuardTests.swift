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
        #expect(TrashGuard.isProtected(TrashGuard.normalized(path), home: home))
    }

    @Test("What Legroom normally offers stays allowed",
          arguments: ["/Applications/Nod.app", "/Users/someone/Library/Caches/com.spotify.client",
                      "/Users/someone/Library/Application Support/Nod", "/Users/someone/Downloads/old.dmg",
                      "/Users/someone/Library/LaunchAgents/com.example.helper.plist", "/usr/local/Cellar/old",
                      "/Library/LaunchDaemons/com.example.daemon.plist"])
    func allowed(path: String) {
        #expect(!TrashGuard.isProtected(TrashGuard.normalized(path), home: home))
    }

    @Test("Tricks in the path don't get around the rules",
          arguments: ["/Users/someone/Downloads/..", "/Users/someone//Documents/", "/Applications/Nod.app/../..",
                      "/System/./Library", "/Users/someone/Library/Caches/"])
    func normalizedTricks(path: String) {
        #expect(TrashGuard.isProtected(TrashGuard.normalized(path), home: home))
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

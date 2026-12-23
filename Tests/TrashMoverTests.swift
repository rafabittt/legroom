import Foundation
import Testing

@Suite("When a refused move needs App Management")
struct TrashMoverTests {
    let home = "/Users/someone"

    @Test("Other apps' data folders always need it, whoever owns them",
          arguments: ["/Users/someone/Library/Containers/com.example.app",
                      "/Users/someone/Library/Group Containers/ABCDE12345.com.example.app",
                      "/Users/someone/Library/Containers/com.example.app/Data/Library/Caches",
                      "/Users/someone//Library/Containers/com.example.app/"])
    func dataFolders(path: String) {
        #expect(TrashMover.needsAppManagement(path, home: home, ownedByUser: false))
    }

    @Test("An app the person owns needs it; one owned by the system needs a password instead")
    func apps() {
        #expect(TrashMover.needsAppManagement("/Applications/Example.app", home: home, ownedByUser: true))
        #expect(!TrashMover.needsAppManagement("/Applications/Example.app", home: home, ownedByUser: false))
    }

    @Test("Other refused items keep going through Finder",
          arguments: ["/Users/someone/Library/Application Support/Example",
                      "/Library/LaunchDaemons/com.example.daemon.plist",
                      "/Users/someone/Library/ContainersBackup/x",
                      "/Users/other/Library/Containers/com.example.tool"])
    func others(path: String) {
        #expect(!TrashMover.needsAppManagement(path, home: home, ownedByUser: true))
    }

    @Test("Finder only gets real items: a link, a missing file or a protected folder never goes")
    func finderTargets() throws {
        let fm = FileManager.default
        let dir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        let fakeHome = dir.appendingPathComponent("home")
        try fm.createDirectory(at: fakeHome.appendingPathComponent("Documents"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let file = dir.appendingPathComponent("real"), link = dir.appendingPathComponent("link")
        try Data("x".utf8).write(to: file)
        try fm.createSymbolicLink(at: link, withDestinationURL: fakeHome.appendingPathComponent("Documents"))
        // reaches the protected folder through a folder that is a link
        let door = dir.appendingPathComponent("door")
        try fm.createSymbolicLink(at: door, withDestinationURL: fakeHome)

        let sent = TrashMover.finderTargets([file, link, dir.appendingPathComponent("gone"), door.appendingPathComponent("Documents"),
                                             fakeHome.appendingPathComponent("Documents")], home: fakeHome.path)
        #expect(sent.map(\.lastPathComponent) == ["real"])
        #expect(TrashGuard.refusal(for: door.appendingPathComponent("Documents"), home: fakeHome.path) == .protected)
    }

    @Test func brokenLinkStillCountsAsThere() throws {
        let link = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "/nowhere-legroom")
        defer { try? FileManager.default.removeItem(at: link) }
        #expect(TrashGuard.exists(link.path) && TrashGuard.isLink(link.path))
    }
}

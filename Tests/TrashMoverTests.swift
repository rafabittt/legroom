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
}

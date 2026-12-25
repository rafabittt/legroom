import Foundation
import Testing

@Suite("The saved Map")
struct MapStoreTests {
    private func tree() -> FileNode {
        let root = FileNode(name: "/Users/someone", isDirectory: true, isHidden: false)
        let folder = FileNode(name: "Downloads", isDirectory: true, isHidden: false, parent: root)
        let a = FileNode(name: "a.dmg", isDirectory: false, isHidden: false, allocatedSize: 4096, logicalSize: 4000,
                         fileCount: 1, modified: Date(timeIntervalSince1970: 1_700_000_000), parent: folder)
        let b = FileNode(name: "ação.txt", isDirectory: false, isHidden: false, allocatedSize: 8192, logicalSize: 8000,
                         fileCount: 1, parent: folder)
        folder.children = [a, b]; folder.allocatedSize = 12288; folder.fileCount = 2
        root.children = [folder]; root.allocatedSize = 12288; root.fileCount = 2
        return root
    }
    private func info(removed: [String] = [], date: Date = Date(timeIntervalSince1970: 1)) -> SavedMapInfo {
        SavedMapInfo(sourceID: "x", rootPath: "/Users/someone", date: date, duration: 1, allocatedSize: 10,
                     fileCount: 2, nodeCount: 0, summaries: [:], removed: removed)
    }

    @Test func comesBackAsItWasSaved() throws {
        let saved = try MapStore.encode(tree())
        let root = try MapStore.decode(saved.data)
        #expect(saved.count == 4)
        #expect(root.allocatedSize == 12288 && root.fileCount == 2)
        #expect(root.node(atPath: "/Users/someone/Downloads/a.dmg")?.modified == Date(timeIntervalSince1970: 1_700_000_000))
        #expect(root.node(atPath: "/Users/someone/Downloads/ação.txt")?.logicalSize == 8000)
    }

    @Test func remembersWhichFileItWas() throws {
        let original = tree()
        let path = "/Users/someone/Downloads/a.dmg"
        original.node(atPath: path)?.identity = FileIdentity(device: 5, inode: .max)
        let root = try MapStore.decode(MapStore.encode(original).data)
        // the volume's number may change after a restart, so it isn't kept
        #expect(root.node(atPath: path)?.identity == FileIdentity(device: nil, inode: .max))
        #expect(root.node(atPath: "/Users/someone/Downloads/ação.txt")?.identity == nil)
        #expect(root.node(atPath: "/Users/someone/Downloads/ação.txt")?.logicalSize == 8000)
    }

    @Test func aMapSavedByAnEarlierVersionStillOpens() throws {
        // with no inodes the content is the same as before; only the header differs
        var raw = try (MapStore.encode(tree()).data as NSData).decompressed(using: .lzfse) as Data
        raw.replaceSubrange(0..<6, with: Data("LGMAP1".utf8))
        let root = try MapStore.decode((raw as NSData).compressed(using: .lzfse) as Data)
        #expect(root.fileCount == 2)
        #expect(root.node(atPath: "/Users/someone/Downloads/a.dmg")?.identity == nil)
    }

    @Test func whatWentToTheTrashStaysOut() throws {
        let root = try MapStore.decode(MapStore.encode(tree()).data, removed: ["/Users/someone/Downloads/a.dmg"])
        #expect(root.node(atPath: "/Users/someone/Downloads/a.dmg") == nil)
        #expect(root.allocatedSize == 8192 && root.fileCount == 1)
    }

    @Test("A damaged file is an error, not a crash")
    func damaged() throws {
        let raw = try (MapStore.encode(tree()).data as NSData).decompressed(using: .lzfse) as Data
        // every byte in turn becomes the start of a huge number; the tree may come back wrong, but nothing may crash
        for i in raw.indices {
            var bad = Data(raw[..<i])
            bad.append(contentsOf: [UInt8](repeating: 0xFF, count: 9) + [0x01])
            bad.append(raw[i...])
            _ = try? MapStore.decode((bad as NSData).compressed(using: .lzfse) as Data)
            _ = try? MapStore.decode((Data(raw[..<i]) as NSData).compressed(using: .lzfse) as Data)
        }
        #expect(throws: (any Error).self) { try MapStore.decode(Data("not a map".utf8)) }
    }

    @Test func aSaveThatEndsLateKeepsWhatWasMovedMeanwhile() {
        let kept = info().keepingRemovals(of: info(removed: ["/Users/someone/Downloads/a.dmg"]))
        #expect(kept.removed == ["/Users/someone/Downloads/a.dmg"])
        // but a new scan starts clean
        #expect(info(date: Date(timeIntervalSince1970: 2)).keepingRemovals(of: info(removed: ["/x"])).removed.isEmpty)
    }
}

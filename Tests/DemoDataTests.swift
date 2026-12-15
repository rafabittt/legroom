import Foundation
import Testing


@Suite("--demo-map made-up data")
struct DemoDataTests {
    private func all(_ n: FileNode) -> [FileNode] { [n] + n.children.flatMap(all) }
    private func depth(_ n: FileNode) -> Int { 1 + (n.children.map(depth).max() ?? 0) }

    @Test func treeIsRichAndSeveralLevelsDeep() {
        let root = DemoData.tree()
        #expect(root.path == "/")
        #expect(root.children.count >= 4)
        #expect(depth(root) >= 5)
        #expect(all(root).count > 200)
        #expect(root.fileCount > 1_000_000)
        // where the Map opens, with plenty to show
        let start = all(root).first { $0.path == DemoData.startPath }
        #expect((start?.children.count ?? 0) >= 8)
    }

    @Test func sizesAddUp() {
        for portuguese in [false, true] {
            for n in all(DemoData.tree(portuguese: portuguese)) where n.isDirectory {
                #expect(!n.children.isEmpty, "\(n.path) is empty")
                #expect(n.allocatedSize == n.children.reduce(0) { $0 + $1.allocatedSize }, "\(n.path)")
                #expect(n.logicalSize == n.children.reduce(0) { $0 + $1.logicalSize }, "\(n.path)")
                #expect(n.fileCount >= n.children.reduce(0) { $0 + $1.fileCount }, "\(n.path)")
                #expect(n.children.allSatisfy { $0.parent === n })
                // sorted like a finished scan, largest first
                #expect(n.children.map(\.allocatedSize) == n.children.map(\.allocatedSize).sorted(by: >))
            }
        }
    }

    @Test func fitsTheMadeUpDisk() {
        let v = DemoData.volume
        let root = DemoData.tree()
        #expect(v.isRootVolume)
        #expect(v.purgeableEstimate > 0)
        #expect(v.usedCapacity + v.free == v.totalCapacity)
        #expect(root.allocatedSize > v.usedCapacity * 9 / 10)
        #expect(root.allocatedSize <= v.usedCapacity)
        // the same sizes in both languages; only typed-in names change
        let pt = DemoData.tree(portuguese: true)
        #expect(pt.allocatedSize == root.allocatedSize)
        #expect(Set(all(pt).map(\.path)) != Set(all(root).map(\.path)))
    }

    @Test func nothingFromThisMac() {
        let paths = all(DemoData.tree()).map(\.path) + all(DemoData.tree(portuguese: true)).map(\.path)
        #expect(!paths.contains { $0.hasPrefix(NSHomeDirectory()) })
        #expect(!paths.contains { $0.contains(NSUserName()) })
    }
}

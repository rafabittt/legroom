import Foundation
import Testing

/// Which files the Clutter screen reports as duplicates of each other.
@Suite struct ClutterTests {
    private func file(_ dir: URL, _ name: String, _ text: String) throws -> FileNode {
        let url = dir.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return FileNode(name: url.path, isDirectory: false, isHidden: false, allocatedSize: 4096, logicalSize: Int64(text.utf8.count))
    }

    @Test func groupsOnlyFilesWithTheSameContent() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("legroom-dup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let first = [try file(dir, "a1", "same"), try file(dir, "a2", "same"), try file(dir, "a3", "diff")]
        let second = [try file(dir, "b1", "other"), try file(dir, "b2", "thing")]
        let missing = [FileNode(name: dir.path + "/gone", isDirectory: false, isHidden: false, logicalSize: 4), try file(dir, "c1", "gone")]
        let groups = await Duplicates.resolve([first, second, missing], progress: { _ in })
        #expect(groups.count == 1)
        #expect(Set(groups.first?.files.map(\.name) ?? []) == Set(first.prefix(2).map(\.name)))
    }

    /// Above the limit only samples are compared at first; a difference between them must still count.
    @Test func largeFilesThatDifferBetweenTheSamplesAreNotDuplicates() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("legroom-dup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let size = 40 << 20
        func big(_ name: String, changedAt offset: UInt64?) throws -> FileNode {
            let url = dir.appendingPathComponent(name)
            try Data(count: size).write(to: url)
            if let offset {
                let h = try FileHandle(forWritingTo: url)
                try h.seek(toOffset: offset); try h.write(contentsOf: Data([1])); try h.close()
            }
            return FileNode(name: url.path, isDirectory: false, isHidden: false, allocatedSize: Int64(size), logicalSize: Int64(size))
        }
        let files = [try big("a", changedAt: nil), try big("b", changedAt: nil), try big("c", changedAt: 12 << 20)]
        let groups = await Duplicates.resolve([files], fullHashLimit: 1 << 20, progress: { _ in })
        #expect(groups.count == 1)
        #expect(Set(groups.first?.files.map(\.name) ?? []) == Set(files.prefix(2).map(\.name)))
    }

    @Test func filesOnlyInICloudAreNotCompared() {
        let root = FileNode(name: "/Users/someone/Documents", isDirectory: true, isHidden: false)
        root.children = ["a", "b"].map { FileNode(name: $0, isDirectory: false, isHidden: false, allocatedSize: 0, logicalSize: 5_000_000, parent: root) }
        #expect([root].clutterReport().duplicateCandidates.isEmpty)
        for c in root.children { c.allocatedSize = 5_001_216 }
        #expect([root].clutterReport().duplicateCandidates.count == 1)
    }
}

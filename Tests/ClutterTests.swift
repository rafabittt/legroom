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
}

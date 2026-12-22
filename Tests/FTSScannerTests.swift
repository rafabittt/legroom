import Foundation
import Testing

/// The Map scans several folders at once; the tree must be the one a single pass builds.
@Suite struct FTSScannerTests {
    private func fixture() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("legroom-scan-\(UUID().uuidString)")
        let fm = FileManager.default
        // folders on both sides of the level where the work is split
        for a in 0..<3 {
            for b in 0..<3 {
                var dir = root.appendingPathComponent("a\(a)/b\(b)")
                for level in 0..<6 {
                    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                    try Data(repeating: 1, count: 5_000 * (level + 1)).write(to: dir.appendingPathComponent("file\(level).bin"))
                    dir.appendPathComponent("deep\(level)")
                }
            }
        }
        try Data(repeating: 2, count: 90_000).write(to: root.appendingPathComponent("original"))
        try fm.linkItem(at: root.appendingPathComponent("original"), to: root.appendingPathComponent("second name"))
        try fm.createSymbolicLink(at: root.appendingPathComponent("a0/link"), withDestinationURL: root.appendingPathComponent("a1"))
        let locked = root.appendingPathComponent("a2/b2/deep0/deep1/locked")
        try fm.createDirectory(at: locked, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: locked.appendingPathComponent("unseen"))
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: locked.path)
        return root
    }

    private func remove(_ root: URL) {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path + "/a2/b2/deep0/deep1/locked")
        try? FileManager.default.removeItem(at: root)
    }

    /// Every node on one line, in a stable order.
    private func lines(_ n: FileNode) -> [String] {
        [ "\(n.path) \(n.isDirectory) \(n.isSymlink) \(n.accessDenied) \(n.allocatedSize) \(n.logicalSize) \(n.fileCount) \(n.modified?.timeIntervalSince1970 ?? 0)" ]
            + n.children.sorted { $0.name < $1.name }.flatMap(lines)
    }

    @Test func scanningFoldersSideBySideBuildsTheSameTree() throws {
        let root = try fixture()
        defer { remove(root) }
        let one = try FTSScanner(root: root, token: CancelToken(), onProgress: { _ in }).run()
        let many = try FTSScanner(root: root, token: CancelToken(), workers: 4, onProgress: { _ in }).run()
        #expect(lines(one) == lines(many))
        #expect(one.fileCount == 3 * 3 * 6 + 3)
        #expect(lines(many).contains { $0.contains("/locked true false true") })
    }

    @Test func hardLinksAreCountedOnce() throws {
        let root = try fixture()
        defer { remove(root) }
        let tree = try FTSScanner(root: root, token: CancelToken(), workers: 4, onProgress: { _ in }).run()
        let names = tree.children.filter { ["original", "second name"].contains($0.name) }
        #expect(names.count == 2)
        #expect(names.filter { $0.allocatedSize == 0 }.count == 1)
    }

    @Test func cancelingStopsTheScan() throws {
        let root = try fixture()
        defer { remove(root) }
        let token = CancelToken()
        token.cancel()
        #expect(throws: ScanError.self) { try FTSScanner(root: root, token: token, workers: 4, onProgress: { _ in }).run() }
    }
}

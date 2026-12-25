import Foundation
import Testing

/// A folder may match two cleanup rules, or sit inside another folder that is also listed.
/// It must still be offered, counted and moved only once.
@Suite("Cleanup lists each folder once")
final class CleanupTests {
    /// Kept for the whole test: nodes don't hold their parents, and without them a path is just a name.
    private var root: FileNode?

    /// The app's rules (the test bundle has no resources, so read them from the source tree).
    private static let rules: [CleanupRule] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../Lupa/Resources/cleanup-rules.json").standardizedFileURL
        return (try? Data(contentsOf: url)).map(CleanupRule.decode) ?? []
    }()

    /// A home folder on disk with one file, last changed `days` ago, in each of `folders`.
    private func makeHome(_ folders: [String], days: Double = 90) throws -> URL {
        let fm = FileManager.default
        let home = fm.temporaryDirectory.appendingPathComponent("legroom-cleanup-\(UUID().uuidString)")
        for folder in folders {
            let dir = home.appendingPathComponent(folder)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent("data.bin")
            try Data(repeating: 1, count: 2_000_000).write(to: file)
        }
        // folders too: the age of an item is that of the newest thing in it
        let old = Date().addingTimeInterval(-days * 86_400)
        for case let url as URL in fm.enumerator(at: home, includingPropertiesForKeys: nil)! {
            try fm.setAttributes([.modificationDate: old], ofItemAtPath: url.path)
        }
        return home
    }

    private func groups(in home: URL) throws -> [CleanupGroup] {
        let root = try FTSScanner(root: home, token: CancelToken(), onProgress: { _ in }).run()
        self.root = root
        return [root].cleanupGroups(rules: Self.rules, home: home.path, running: [])
    }

    private func paths(_ groups: [CleanupGroup], _ id: String, in home: URL) -> Set<String> {
        Set((groups.first { $0.id == id }?.items ?? []).map { String($0.path.dropFirst(home.path.count + 1)) })
    }

    @Test("A tool's cache in ~/Library/Caches is listed with the developer tools, not again in App caches")
    func sameFolderInTwoRules() throws {
        let home = try makeHome(["Library/Caches/pip", "Library/Caches/Homebrew", "Library/Caches/pypoetry", "Library/Caches/Some App"])
        defer { try? FileManager.default.removeItem(at: home) }
        let found = try groups(in: home)
        #expect(paths(found, "user-caches", in: home) == ["Library/Caches/Some App"])
        #expect(paths(found, "dev-caches", in: home) == ["Library/Caches/pip", "Library/Caches/Homebrew", "Library/Caches/pypoetry"])
    }

    @Test("A folder inside another listed folder isn't listed on its own")
    func folderInsideAnother() throws {
        let home = try makeHome([".cache/uv", ".cache/other", ".npm/_cacache"])
        defer { try? FileManager.default.removeItem(at: home) }
        #expect(paths(try groups(in: home), "dev-caches", in: home) == [".cache", ".npm/_cacache"])
    }

    @Test("Listing a cache once doesn't change when it comes checked: 7 days in Library/Caches, 30 elsewhere")
    func agesStayTheSame() throws {
        let home = try makeHome(["Library/Caches/pip", ".npm/_cacache"], days: 10)
        defer { try? FileManager.default.removeItem(at: home) }
        let found = try groups(in: home)
        let checked = Set(found.flatMap { $0.suggested.keys })
        #expect(Set(found.flatMap(\.items).filter { checked.contains($0.id) }.map(\.name)) == ["pip"])
    }

    @Test("The totals are what is on disk")
    func totalsMatchTheDisk() throws {
        let home = try makeHome([".cache/uv", "Library/Caches/pip", "Library/Caches/Some App"])
        defer { try? FileManager.default.removeItem(at: home) }
        let found = try groups(in: home)
        let root = try #require(root)
        #expect(root.allocatedSize > 0)
        #expect(found.reduce(0) { $0 + $1.total } == root.allocatedSize)
        // all of it is old enough to be checked by default
        #expect(found.reduce(0) { $0 + $1.suggestedBytes } == root.allocatedSize)
    }

    /// What `AppState.trash` does with a selection: check each item, then move it.
    @Test("Moving everything that comes checked finds every item still there")
    func movingTheSuggestion() throws {
        let home = try makeHome([".cache/uv", "Library/Caches/pip", "Library/Caches/Some App"])
        defer { try? FileManager.default.removeItem(at: home) }
        let found = try groups(in: home)
        let checked = Set(found.flatMap { $0.suggested.keys })
        let selected = found.flatMap(\.items).filter { checked.contains($0.id) }.map(\.url)
        #expect(!selected.isEmpty)
        #expect(selected.allSatisfy { $0.path.hasPrefix(home.path + "/") })
        for url in selected {
            let refusal = TrashGuard.refusal(for: url, wasLink: false, home: home.path)
            #expect(refusal == nil, "\(url.lastPathComponent)")
            // stands in for the Trash
            if refusal == nil { try FileManager.default.removeItem(at: url) }
        }
    }
}

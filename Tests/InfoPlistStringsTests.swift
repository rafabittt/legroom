import Foundation
import Testing

/// Reads the app that was just built next to these tests. When a key in InfoPlist.xcstrings has
/// no English text, the build writes the key's own name as the text, and macOS shows that name in
/// the About window and in the permission prompt instead of what Info.plist says.
@Suite("Info.plist texts in the built app")
struct InfoPlistStringsTests {
    private final class Here {}

    @Test("English says the same as Info.plist")
    func english() throws {
        let app = try builtApp()
        let info = try plist(app.appendingPathComponent("Contents/Info.plist"))
        let texts = try strings("en", in: app)
        #expect(texts["NSHumanReadableCopyright"] != nil)
        for (key, text) in texts {
            #expect(text == info[key] as? String, "\(key)")
        }
    }

    @Test("Portuguese translates every text")
    func portuguese() throws {
        let app = try builtApp()
        let english = try strings("en", in: app)
        let portuguese = try strings("pt-BR", in: app)
        #expect(Set(portuguese.keys) == Set(english.keys))
        for (key, text) in portuguese {
            #expect(text != key && text != english[key], "\(key)")
        }
    }

    // MARK: Helpers

    private func builtApp() throws -> URL {
        let app = Bundle(for: Here.self).bundleURL.deletingLastPathComponent().appendingPathComponent("Legroom.app")
        try #require(FileManager.default.fileExists(atPath: app.path), "no app at \(app.path)")
        return app
    }

    private func strings(_ language: String, in app: URL) throws -> [String: String] {
        let file = app.appendingPathComponent("Contents/Resources/\(language).lproj/InfoPlist.strings")
        return try #require(try plist(file) as? [String: String])
    }

    private func plist(_ file: URL) throws -> [String: Any] {
        let contents = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil)
        return try #require(contents as? [String: Any])
    }
}

import Foundation
import Testing

/// Runs tools/strip-sparkle-xpc.sh (a step of tools/release.sh) on a copy of the app that was
/// just built next to these tests, signed ad hoc.
@Suite("Removing Sparkle's unused XPC services from the app")
struct StripSparkleXPCTests {
    private final class Here {}
    private static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    @Test("The services are gone, the rest of Sparkle stays, and the signature is still good")
    func strips() throws {
        let app = try signedCopy()
        defer { try? FileManager.default.removeItem(at: app.deletingLastPathComponent()) }
        #expect(!xpcServices(in: app).isEmpty, "Sparkle no longer ships XPC services: the script may not be needed")

        let run = try strip(app)
        #expect(run.succeeded, "\(run.output)")
        #expect(xpcServices(in: app).isEmpty)

        let current = app.appendingPathComponent("Contents/Frameworks/Sparkle.framework/Versions/Current")
        for kept in ["Sparkle", "Autoupdate", "Updater.app/Contents/MacOS/Updater"] {
            #expect(FileManager.default.isExecutableFile(atPath: current.appendingPathComponent(kept).path), "\(kept)")
        }

        let verify = try codesign(["--verify", "--deep", "--strict", "--verbose=2", app.path])
        #expect(verify.succeeded, "\(verify.output)")
        let details = try codesign(["-d", "--verbose=2", "--entitlements", "-", "--xml", app.path]).output
        #expect(details.contains("Identifier=com.rafabitt.legroom\n"), "\(details)")
        #expect(details.contains("runtime"), "Hardened Runtime was lost: \(details)")
        #expect(details.contains("com.apple.security.application-groups"), "\(details)")
        #expect(details.contains("com.apple.security.automation.apple-events"), "\(details)")
    }

    @Test("It refuses an app that turns one of the services on")
    func refuses() throws {
        let app = try signedCopy()
        defer { try? FileManager.default.removeItem(at: app.deletingLastPathComponent()) }
        let plist = app.appendingPathComponent("Contents/Info.plist").path
        let edit = SystemTool.run("/usr/bin/plutil", ["-insert", "SUEnableInstallerLauncherService", "-bool", "YES", plist])
        #expect(edit?.succeeded == true)

        #expect(try !strip(app).succeeded)
        #expect(!xpcServices(in: app).isEmpty)
    }

    // MARK: Helpers

    /// A signed copy of the built Legroom.app in a temporary folder (CI builds it unsigned).
    private func signedCopy() throws -> URL {
        let built = Bundle(for: Here.self).bundleURL.deletingLastPathComponent().appendingPathComponent("Legroom.app")
        try #require(FileManager.default.fileExists(atPath: built.path), "no app at \(built.path)")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("legroom-strip-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let app = dir.appendingPathComponent("Legroom.app")
        try FileManager.default.copyItem(at: built, to: app)

        // --deep only to give everything inside some signature; then the app like a release
        let everything = try codesign(["--force", "--deep", "--sign", "-", app.path])
        try #require(everything.succeeded, "\(everything.output)")
        let entitlements = Self.repo.appendingPathComponent("Lupa/Legroom.entitlements").path
        let release = try codesign(["--force", "--sign", "-", "--options", "runtime", "--entitlements", entitlements, app.path])
        try #require(release.succeeded, "\(release.output)")
        return app
    }

    private func strip(_ app: URL) throws -> SystemTool.Result {
        let script = Self.repo.appendingPathComponent("tools/strip-sparkle-xpc.sh").path
        return try #require(SystemTool.run("/bin/zsh", [script, app.path, "-"], timeout: 60, includeErrors: true))
    }

    private func codesign(_ arguments: [String]) throws -> SystemTool.Result {
        try #require(SystemTool.run("/usr/bin/codesign", arguments, timeout: 60, includeErrors: true))
    }

    private func xpcServices(in app: URL) -> [String] {
        let framework = app.appendingPathComponent("Contents/Frameworks/Sparkle.framework")
        let found = FileManager.default.enumerator(atPath: framework.path)?.compactMap { $0 as? String } ?? []
        return found.filter { $0.hasSuffix(".xpc") }
    }
}

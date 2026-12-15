import Foundation
import Testing


@Suite("Full Disk Access settings link")
struct FullDiskAccessTests {
    private func v(_ major: Int, _ minor: Int) -> OperatingSystemVersion {
        OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
    }

    @Test func directLinkBeforeMacOS27_3() {
        #expect(FullDiskAccess.hasDirectLink(v(14, 0)))
        #expect(FullDiskAccess.hasDirectLink(v(26, 4)))
        #expect(FullDiskAccess.hasDirectLink(v(27, 2)))
        #expect(FullDiskAccess.settingsURL(for: v(27, 2)).absoluteString
                == "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    }

    @Test func privacyAndSecurityFrom27_3() {
        #expect(!FullDiskAccess.hasDirectLink(v(27, 3)))
        #expect(!FullDiskAccess.hasDirectLink(v(28, 0)))
        for version in [v(27, 3), v(28, 1)] {
            #expect(FullDiskAccess.settingsURL(for: version).absoluteString
                    == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension")
        }
    }
}

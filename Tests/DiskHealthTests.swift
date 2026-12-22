import SwiftUI
import Testing

@Suite("When the disk is called full")
struct DiskHealthTests {
    private func level(total: Int64, usedPercent: Int64) -> DiskHealth.Level {
        DiskHealth(used: total * usedPercent / 100, total: total).level
    }
    private let gb: Int64 = 1_000_000_000

    @Test("A notice from 80 %, low on space from 90 %, critical from 95 %",
          arguments: [(Int64(65), DiskHealth.Level.fine), (79, .fine), (80, .caution), (89, .caution),
                      (90, .warning), (94, .warning), (95, .critical), (100, .critical)])
    func percentages(used: Int64, expected: DiskHealth.Level) {
        #expect(level(total: 2_000 * gb, usedPercent: used) == expected)
    }

    @Test("The color turns amber together with the notice, not before")
    func colorFollowsTheLabel() {
        #expect(DiskHealth(fraction: 0.79).colorFraction == 0.65)
        #expect(DiskHealth(fraction: 0.80).colorFraction == 0.80)
    }

    @Test("Less than 20 GB free is critical at any percentage")
    func fewGigabytes() {
        #expect(DiskHealth(used: 230 * gb, total: 250 * gb).level == .warning)       // exactly 20 GB free
        #expect(DiskHealth(used: 230 * gb + 1, total: 250 * gb).level == .critical)
    }

    @Test("A small USB stick isn't full just for being small")
    func smallDrive() {
        #expect(DiskHealth(used: 1 * gb, total: 16 * gb).level == .healthy)
        #expect(DiskHealth(used: 0, total: 0).level == .healthy)
    }
}

/// The app and the widget each have this one; the test target compiles DiskHealth without them.
extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

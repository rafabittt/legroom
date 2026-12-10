import Testing

@Suite("Update banner state")
struct UpdateBannerTests {
    @Test func startsHidden() {
        let s = UpdateBannerState()
        #expect(s.shown == .hidden)
        #expect(s.version == nil)
        #expect(!s.isReady)
    }

    @Test func scheduledCheckShowsAvailable() {
        var s = UpdateBannerState()
        s.found(version: "1.0.11")
        #expect(s.shown == .available(version: "1.0.11"))
        #expect(s.version == "1.0.11")
        #expect(!s.isReady)
    }

    @Test func sparkleTakingOverHidesTheReminder() {
        var s = UpdateBannerState()
        s.found(version: "1.0.11")
        s.sparkleTookOver()
        #expect(s.shown == .hidden)
        // a later scheduled check can show it again
        s.found(version: "1.0.12")
        #expect(s.shown == .available(version: "1.0.12"))
    }

    @Test func downloadedUpdateIsReadyAndStays() {
        var s = UpdateBannerState()
        s.found(version: "1.0.11")
        s.readyToInstall(version: "1.0.11")
        #expect(s.shown == .ready(version: "1.0.11"))
        #expect(s.isReady)
        // the install block still works: Sparkle's session events don't hide it
        s.sparkleTookOver()
        #expect(s.shown == .ready(version: "1.0.11"))
        // nor does a scheduled reminder downgrade it
        s.found(version: "1.0.11")
        #expect(s.shown == .ready(version: "1.0.11"))
    }

    @Test func dismissHidesUntilNextLaunch() {
        var s = UpdateBannerState()
        s.found(version: "1.0.11")
        s.dismiss()
        #expect(s.shown == .hidden)
        #expect(s.version == nil)
        s.found(version: "1.0.12")
        s.readyToInstall(version: "1.0.12")
        #expect(s.shown == .hidden)
        // the underlying state is kept (the menu can still install a ready update)
        #expect(s.isReady)
        // a new launch starts over
        #expect(UpdateBannerState().dismissed == false)
    }

    @Test(arguments: [("1.0.10", "1.0.11"), ("1.0.9", "1.0.10"), ("2", "3"), ("1.2", "1.3"), ("1.0b", "1.0b.1")])
    func demoVersionIsTheNextPatch(current: String, expected: String) {
        #expect(UpdateBannerState.demoVersion(after: current) == expected)
    }
}

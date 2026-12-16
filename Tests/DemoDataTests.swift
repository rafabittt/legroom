import Foundation
import Testing


@Suite("--demo made-up data")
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

    // MARK: Cleanup

    /// The app's rules (the test bundle has no resources, so read them from the source tree).
    private static let rules: [CleanupRule] = {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../Lupa/Resources/cleanup-rules.json").standardizedFileURL
        return (try? Data(contentsOf: url)).map(CleanupRule.decode) ?? []
    }()
    private func groups(portuguese: Bool = false) -> [CleanupGroup] {
        let now = Date()
        return DemoData.cleanupGroups(DemoData.cleanupRoots(portuguese: portuguese, now: now), rules: Self.rules, now: now)
    }

    @Test func cleanupFindsSeveralCategories() {
        #expect(Self.rules.count >= 10)
        for portuguese in [false, true] {
            let g = groups(portuguese: portuguese)
            #expect(g.count >= 8)
            let suggested = g.reduce(Int64(0)) { $0 + $1.suggestedBytes }
            let reclaimable = g.filter { $0.rule.mode != .info }.reduce(Int64(0)) { $0 + $1.total }
            #expect(suggested > 1_000_000_000)
            #expect(reclaimable > suggested)
            // what a review or info group holds is never pre-checked
            #expect(g.filter { $0.rule.mode == .info || $0.rule.safety != .safe }.allSatisfy { $0.suggested.isEmpty })
            #expect(g.allSatisfy { $0.rule.mode == .info ? !$0.locations.isEmpty : !$0.items.isEmpty })
        }
    }

    @Test func cleanupFollowsTheRules() {
        let g = groups()
        let derived = g.first { $0.rule.id == "xcode-derived" }
        #expect(derived != nil)
        // the rule's skipNames: listed, never pre-checked
        let moduleCache = derived?.items.first { $0.name == "ModuleCache.noindex" }
        #expect(moduleCache != nil)
        #expect(moduleCache.map { derived?.suggested[$0.id] == nil } ?? false)
        // a cache touched today is listed but not suggested (the rule wants 7 days)
        let caches = g.first { $0.rule.id == "user-caches" }
        #expect((caches?.items.count ?? 0) > (caches?.suggested.count ?? 0))
        #expect(!(caches?.suggested.isEmpty ?? true))
    }

    @Test func cleanupShowsNothingFromThisMac() {
        let roots = DemoData.cleanupRoots() + DemoData.cleanupRoots(portuguese: true)
        let paths = roots.flatMap(all).map(\.path)
        #expect(!paths.isEmpty)
        #expect(paths.allSatisfy { $0.hasPrefix(DemoData.startPath + "/") })
        if NSHomeDirectory() != DemoData.startPath {
            #expect(!paths.contains { $0.hasPrefix(NSHomeDirectory()) })
            #expect(!paths.contains { $0.contains("/" + NSUserName() + "/") })
        }
        for r in roots { #expect(r.allocatedSize == r.children.reduce(0) { $0 + $1.allocatedSize }, "\(r.path)") }
    }

    // MARK: Overview

    @Test func overviewReadingsAreConsistent() {
        let m = DemoData.memory
        #expect(m.used < m.total)
        #expect(m.wired + m.compressed < m.used)
        #expect(m.used + m.free + m.inactive <= m.total + m.total / 10)
        #expect(DemoData.swap.used < DemoData.swap.total)

        #expect(DemoData.cpuHistory.count == CPUMonitor.historyLength)
        #expect(DemoData.cpuHistory.last == DemoData.cpu)
        #expect(DemoData.netHistory.count == NetworkMonitor.historyLength)
        #expect(DemoData.netHistory.last == DemoData.net)
        #expect(DemoData.netTotals.received > DemoData.netTotals.sent)

        let wifi = DemoData.wifi
        #expect(!(wifi.ssid ?? "").isEmpty)
        #expect((wifi.transmitRateMbps ?? 0) > 0)
    }

    @Test func topAppsAreMadeUp() {
        let byCPU = DemoData.topProcesses(byCPU: true)
        let byMemory = DemoData.topProcesses(byCPU: false)
        #expect(!byCPU.isEmpty && !byMemory.isEmpty)
        #expect(byCPU.allSatisfy(\.demo) && byMemory.allSatisfy(\.demo))
        #expect(byCPU.map(\.cpu) == byCPU.map(\.cpu).sorted(by: >))
        #expect(byMemory.map(\.memory) == byMemory.map(\.memory).sorted(by: >))
        // the CPU card offers to quit the top app (at 20 % or more): it must be a made-up one
        let top = byCPU.first { $0.isApp }
        #expect(top?.name == "Photo Studio")
        #expect((top?.cpu ?? 0) >= 20)
        // no real process ids
        #expect((byCPU + byMemory).allSatisfy { $0.pid > 90_000 })
    }

    @Test func freedTotalFitsTheDisk() {
        let now = Date()
        #expect(DemoData.freedBytes > 0 && DemoData.freedItems > 0)
        #expect(DemoData.freedBytes < DemoData.volume.totalCapacity)
        #expect(DemoData.lastFreed(now: now) < now)
    }
}

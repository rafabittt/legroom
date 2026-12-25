import Foundation
import Darwin

struct ScanProgress {
    var files: Int = 0
    var directories: Int = 0
    var allocatedBytes: Int64 = 0
    var deniedDirectories: Int = 0
    var currentPath: String = ""
}

/// Cancellation signal shared between the scan thread and the UI.
final class CancelToken: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    var isCancelled: Bool { lock.withLock { cancelled } }
    func cancel() { lock.withLock { cancelled = true } }
}

enum ScanError: LocalizedError {
    case cannotOpen(String)
    case cancelled
    var errorDescription: String? {
        switch self {
        case .cannotOpen(let p): return String(localized: "Couldn't open \(p).")
        case .cancelled: return String(localized: "Scan canceled.")
        }
    }
}

/// Walks a tree with fts(3), as Finder and the Unix tools do.
///
/// Decisions:
/// - FTS_PHYSICAL: doesn't follow symlinks, so nothing is counted twice or
///   escapes to another place on the disk.
/// - FTS_NOCHDIR: doesn't change the process's working directory.
/// - No FTS_XDEV: on APFS the /Users folder lives on another volume (Data) linked
///   by a firmlink; cutting at device boundaries would leave the whole disk out.
///   Instead, we explicitly skip /Volumes, /dev, and /System/Volumes.
/// - Hard links (st_nlink > 1) are counted only once, by the (dev, inode) pair.
/// - `workers` > 1 (the Map) lists the first levels alone, then scans the folders found
///   there side by side: most of the time is the file system answering, so waiting for
///   several folders at once finishes sooner. The resulting tree is the same, except that
///   a file with names in two folders may be counted in either one.
/// - The size shown is the allocated size (st_blocks * 512), which is what actually
///   comes back as free space when deleted. The logical size (st_size) is kept too.
struct FTSScanner {
    static let skippedPaths: Set<String> = ["/Volumes", "/dev", "/System/Volumes", "/Network", "/.vol", "/cores"]

    /// How deep the first pass goes before splitting the work: enough for the home
    /// folder not to be a single piece.
    static let splitLevel = 4

    let root: URL
    let token: CancelToken
    var workers = 1
    let progressInterval: TimeInterval = 0.15
    let onProgress: @Sendable (ScanProgress) -> Void

    func run() throws -> FileNode {
        let rootNode = FileNode(name: root.path, isDirectory: true, isHidden: false)
        let shared = Shared()
        var pieces: [FileNode] = []
        try walk(root.path, into: rootNode, shared: shared, splitting: workers > 1 ? { pieces.append($0) } : nil)
        if !pieces.isEmpty {
            let queue = WorkQueue(pieces)
            DispatchQueue.concurrentPerform(iterations: workers) { _ in
                while let node = queue.next(), !token.isCancelled {
                    // a piece that can't be opened stays empty; canceling is checked after the loop
                    try? walk(node.path, into: node, shared: shared)
                }
            }
            if token.isCancelled { throw ScanError.cancelled }
            // The folders above each piece were closed before it was measured.
            for node in pieces {
                var above = node.parent
                while let folder = above {
                    folder.allocatedSize += node.allocatedSize
                    folder.logicalSize += node.logicalSize
                    folder.fileCount += node.fileCount
                    above = folder.parent
                }
            }
        }
        shared.finish(allocated: rootNode.allocatedSize, path: root.path, onProgress)
        rootNode.sortChildrenRecursively()
        return rootNode
    }

    /// Hands out the pieces, one at a time, to whoever is free.
    private final class WorkQueue: @unchecked Sendable {
        private let lock = NSLock()
        private var pending: ArraySlice<FileNode>
        init(_ nodes: [FileNode]) { pending = nodes[...] }
        func next() -> FileNode? { lock.withLock { pending.popFirst() } }
    }

    /// What every worker adds to: the counters on screen and the hard links already counted.
    private final class Shared: @unchecked Sendable {
        private let lock = NSLock()
        private var total = ScanProgress()
        private var lastReport = Date()
        private var seenHardLinks: [UInt64: Set<UInt64>] = [:]   // dev -> inodes

        /// True the first time this file shows up under any of its names.
        func isFirstLink(dev: UInt64, inode: UInt64) -> Bool {
            lock.withLock { seenHardLinks[dev, default: []].insert(inode).inserted }
        }
        /// Adds a worker's counts since its last call, and shows the total if it's time to.
        func add(_ p: ScanProgress, every interval: TimeInterval, _ show: (ScanProgress) -> Void) {
            let shown: ScanProgress? = lock.withLock {
                total.files += p.files
                total.directories += p.directories
                total.allocatedBytes += p.allocatedBytes
                total.deniedDirectories += p.deniedDirectories
                total.currentPath = p.currentPath
                let now = Date()
                guard now.timeIntervalSince(lastReport) >= interval else { return nil }
                lastReport = now
                return total
            }
            if let shown { show(shown) }
        }
        func finish(allocated: Int64, path: String, _ show: (ScanProgress) -> Void) {
            total.allocatedBytes = allocated
            total.currentPath = path
            show(total)
        }
    }

    /// Reads one folder's whole tree into `rootNode`. With `splitting`, folders at
    /// `splitLevel` are created but handed over instead of being read.
    private func walk(_ rootPath: String, into rootNode: FileNode, shared: Shared, splitting: ((FileNode) -> Void)? = nil) throws {
        var argv: [UnsafeMutablePointer<CChar>?] = [strdup(rootPath), nil]
        defer { free(argv[0]) }
        guard let fts = fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR, nil) else {
            throw ScanError.cannotOpen(rootPath)
        }
        defer { fts_close(fts) }

        var stack: [FileNode] = []
        var progress = ScanProgress()
        var counter = 0
        defer { flush(rootPath) }

        func flush(_ path: String) {
            progress.currentPath = path
            shared.add(progress, every: progressInterval, onProgress)
            progress = ScanProgress()
        }
        func report(_ path: String) {
            counter += 1
            if counter % 512 == 0 { flush(path) }
        }

        while let ent = fts_read(fts) {
            if token.isCancelled { throw ScanError.cancelled }
            let info = Int32(ent.pointee.fts_info)
            let path = String(cString: ent.pointee.fts_path)
            // fts_name is a flexible array at the end of the struct; we read it by offset.
            let name: String = {
                guard let off = MemoryLayout<FTSENT>.offset(of: \.fts_name) else {
                    return (path as NSString).lastPathComponent
                }
                return String(cString: UnsafeRawPointer(ent).advanced(by: off).assumingMemoryBound(to: CChar.self))
            }()
            let level = ent.pointee.fts_level

            switch info {
            case FTS_D:
                if level == 0 {
                    stack = [rootNode]
                    if let st = ent.pointee.fts_statp { apply(stat: st, to: rootNode) }
                    continue
                }
                if Self.skippedPaths.contains(path) {
                    fts_set(fts, ent, FTS_SKIP)
                    continue
                }
                let node = FileNode(name: name, isDirectory: true, isHidden: name.hasPrefix("."),
                                    parent: stack.last)
                if let st = ent.pointee.fts_statp { apply(stat: st, to: node) }
                stack.last?.children.append(node)
                if let splitting, Int(level) == Self.splitLevel {
                    fts_set(fts, ent, FTS_SKIP)
                    splitting(node)
                } else {
                    stack.append(node)
                }
                progress.directories += 1
                report(path)

            case FTS_DP:
                // A folder skipped with FTS_SKIP (e.g. /System/Volumes) comes back as FTS_DP
                // without ever being pushed. Only close the folder at the top of the stack
                // (same level); otherwise its parent would be closed too early and everything
                // that follows (/Users, /Applications…) would be left out of the tree.
                guard level > 0, stack.count - 1 == Int(level), stack.last?.name == name else { continue }
                guard let node = stack.popLast(), let parent = stack.last else { continue }
                parent.allocatedSize += node.allocatedSize
                parent.logicalSize += node.logicalSize
                parent.fileCount += node.fileCount

            case FTS_DNR, FTS_ERR, FTS_NS:
                // For an unreadable directory fts returns FTS_D (pre-order) and, on the
                // next read, the SAME entry as FTS_DNR/FTS_ERR, with no FTS_DP
                // afterwards. So the node is already at the top of the stack: we mark it
                // and pop it here, otherwise every following sibling becomes its child.
                if info != FTS_NS, let top = stack.last, stack.count - 1 == Int(level), top.name == name || level == 0 {
                    top.accessDenied = true
                    if level > 0, stack.count > 1 {
                        stack.removeLast()
                        if let parent = stack.last {
                            parent.allocatedSize += top.allocatedSize
                            parent.logicalSize += top.logicalSize
                            parent.fileCount += top.fileCount
                        }
                    }
                    progress.deniedDirectories += 1
                } else if info == FTS_DNR, let parent = stack.last {
                    let node = FileNode(name: name, isDirectory: true, isHidden: name.hasPrefix("."), parent: parent)
                    node.accessDenied = true
                    parent.children.append(node)
                    progress.deniedDirectories += 1
                }
                // FTS_NS (stat failed) on a file: no known size, so we ignore it.

            case FTS_F, FTS_SL, FTS_SLNONE, FTS_DEFAULT:
                guard let parent = stack.last, let st = ent.pointee.fts_statp else { continue }
                let s = st.pointee
                var allocated = Int64(s.st_blocks) * 512
                let logical = Int64(s.st_size)
                if s.st_nlink > 1 {
                    let dev = UInt64(bitPattern: Int64(s.st_dev))
                    if !shared.isFirstLink(dev: dev, inode: UInt64(s.st_ino)) {
                        allocated = 0
                    }
                }
                let node = FileNode(name: name, isDirectory: false, isHidden: name.hasPrefix("."),
                                    isSymlink: info == FTS_SL || info == FTS_SLNONE,
                                    allocatedSize: allocated, logicalSize: logical, fileCount: 1,
                                    modified: date(s.st_mtimespec), accessed: date(s.st_atimespec),
                                    parent: parent)
                node.identity = FileIdentity(s)
                parent.children.append(node)
                parent.allocatedSize += allocated
                parent.logicalSize += logical
                parent.fileCount += 1
                progress.files += 1
                progress.allocatedBytes += allocated
                report(path)

            default:
                continue
            }
        }
        // Closes directories left open if fts ended unexpectedly.
        while stack.count > 1, let node = stack.popLast(), let parent = stack.last {
            parent.allocatedSize += node.allocatedSize
            parent.logicalSize += node.logicalSize
            parent.fileCount += node.fileCount
        }
    }

    private func apply(stat st: UnsafeMutablePointer<stat>, to node: FileNode) {
        node.identity = FileIdentity(st.pointee)
        node.modified = date(st.pointee.st_mtimespec)
        node.accessed = date(st.pointee.st_atimespec)
    }

    private func date(_ ts: timespec) -> Date? {
        guard ts.tv_sec > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(ts.tv_sec) + TimeInterval(ts.tv_nsec) / 1e9)
    }
}

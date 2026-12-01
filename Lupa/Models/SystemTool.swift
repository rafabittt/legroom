import Foundation

/// Runs one of macOS's own command-line tools (ps, netstat, launchctl, csrutil…) the safe way:
/// an absolute path inside the system folders, arguments as a list (never a shell line),
/// a minimal environment, output drained while it runs, and a deadline after which the tool is stopped.
enum SystemTool {
    struct Result {
        let status: Int32
        let output: String
        var succeeded: Bool { status == 0 }
    }

    /// Only tools that ship with macOS (these folders are read-only under System Integrity Protection).
    static let allowedFolders = ["/bin/", "/sbin/", "/usr/bin/", "/usr/sbin/", "/usr/libexec/"]

    /// The environment the tools get: nothing inherited from the app, English output so it parses the same everywhere.
    static let environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "LANG": "en_US.UTF-8", "LC_ALL": "en_US.UTF-8"]

    /// Runs `path` with `arguments`; returns nil if it isn't an allowed tool or couldn't start.
    /// `includeErrors` mixes stderr into the output (some tools, like csrutil, answer there).
    static func run(_ path: String, _ arguments: [String], timeout: TimeInterval = 10, includeErrors: Bool = false) -> Result? {
        guard allowedFolders.contains(where: path.hasPrefix), !path.contains("/../"),
              FileManager.default.isExecutableFile(atPath: path) else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = includeErrors ? pipe : FileHandle.nullDevice
        do { try process.run() } catch { return nil }

        // read while the tool runs, so a long answer can't fill the pipe and stall it
        let reading = DispatchGroup()
        let box = OutputBox()
        reading.enter()
        DispatchQueue.global(qos: .utility).async {
            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
            reading.leave()
        }
        if reading.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            if reading.wait(timeout: .now() + 1) == .timedOut { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
            return Result(status: -1, output: "")
        }
        process.waitUntilExit()
        return Result(status: process.terminationStatus, output: String(decoding: box.data, as: UTF8.self))
    }

    /// Written by the reader thread, read after it signalled the group.
    private final class OutputBox: @unchecked Sendable { var data = Data() }
}

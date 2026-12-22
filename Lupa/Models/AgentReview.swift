import Foundation

/// "Ask a coding agent": before moving a Cleanup selection to the Trash, Legroom writes a
/// prompt with every selected item (path, size, date, what it is) for Claude Code, Codex or
/// any other coding agent the user runs on this Mac. The agent checks, read-only, whether
/// anything matters to the user's apps, projects or automations, and ends its answer with a
/// `legroom-keep` block. Pasting that answer back only *unchecks* items: it can never add
/// anything to the selection. Legroom itself sends nothing anywhere.
///
/// Foundation only (no AppKit/SwiftUI) so the tests can compile it on its own.
enum AgentReview {
    struct Item: Hashable {
        let path: String
        let bytes: Int64
        let modified: Date?
        /// Cleanup group title, e.g. "App caches".
        let category: String
        /// true when the rule is marked "review first".
        let needsReview: Bool
        /// Legroom's explanation of what the group holds.
        let note: String
    }

    static let fence = "legroom-keep"

    /// The prompt to paste into the agent. `language` is the language the agent should answer in.
    static func prompt(for items: [Item], language: String, now: Date = Date()) -> String {
        let total = items.reduce(Int64(0)) { $0 + $1.bytes }
        var out = """
        I'm about to move the items below to the macOS Trash with Legroom, a disk-cleanup app. \
        Before I do, please check whether any of them is important or would break something on this Mac: \
        my apps, projects and code, scripts, scheduled jobs and automations (cron, launchd LaunchAgents, \
        app schedulers), development environments, virtual machines or simulators, or data I would lose \
        because it is not recreated automatically.

        Rules for you:
        - Read-only. Do not delete, move, rename or edit anything. Legroom does the moving, and only to the Trash.
        - You may look around: list folders, read file metadata, check running processes (ps), `launchctl list`, \
        `crontab -l`, and search my projects, shell config files and ~/Library/LaunchAgents for references to these paths.
        - Don't read private documents beyond what you need, and don't send file contents anywhere.
        - If you're not sure about an item, say keep.

        Items: \(items.count), \(bytes(total)) in total. Today is \(day(now)).
        """
        let groups = Dictionary(grouping: items, by: \.category)
        let order = items.map(\.category).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        for name in order {
            guard let list = groups[name], let first = list.first else { continue }
            out += "\n\n## \(name)\(first.needsReview ? " (Legroom marks this group \"review first\")" : "")\n"
            out += "Legroom's note: \(first.note)\n"
            for i in list {
                out += "- \(listed(i.path)) | \(bytes(i.bytes)) | last changed \(i.modified.map(day) ?? "unknown")\n"
            }
        }
        out += """

        Answer in \(language). Start with a short summary: what is safe to move and what is not, and why. \
        Then end your answer with exactly this block, listing the full path of every item I should KEEP, \
        one per line, copied exactly as above. Leave the block empty if everything can go to the Trash.

        ```\(fence)
        /full/path/to/keep
        ```
        """
        return out
    }

    /// Paths inside the last `legroom-keep` block of the agent's answer, normalized.
    /// nil when the answer has no such block; an empty array when the agent kept nothing.
    static func keepPaths(in answer: String, home: String = NSHomeDirectory()) -> [String]? {
        let lines = answer.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var result: [String]?
        var current: [String]?
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if current == nil {
                if line.hasPrefix("```"), line.dropFirst(3).trimmingCharacters(in: .whitespaces).lowercased() == fence {
                    current = []
                }
            } else if line.hasPrefix("```") {
                result = current   // the last block wins (the agent may quote the template first)
                current = nil
            } else if let p = path(from: line, home: home) {
                current?.append(p)
            }
        }
        if let open = current { result = open }   // unclosed block at the end of the answer
        return result
    }

    /// Which selected items the agent wants kept. A path inside an item (a subfolder the agent
    /// cares about) keeps the whole item: when in doubt, the answer only ever narrows the selection.
    /// `unknown` counts kept paths that match no item.
    static func match(keep: [String], items: [String]) -> (kept: Set<String>, unknown: Int) {
        let normalizedItems = items.map { (path: normalized($0), shown: listed(normalized($0))) }
        var kept: Set<String> = []
        var unknown = 0
        for p in Set(keep.map(normalized)) {
            let hits = normalizedItems.filter { item in
                p == item.shown || p.hasPrefix(item.shown == "/" ? "/" : item.shown + "/")
                    || item.shown.hasPrefix(p + " | ")   // the name itself has " | ", where path(from:) cuts the line
            }.map(\.path)
            if hits.isEmpty { unknown += 1 } else { kept.formUnion(hits) }
        }
        return (kept, unknown)
    }

    /// The path as one line of the prompt. A file name can contain line breaks, and whatever
    /// came after one would read as an instruction to the agent instead of as a name.
    static func listed(_ path: String) -> String {
        String(String.UnicodeScalarView(path.unicodeScalars.map {
            CharacterSet.newlines.contains($0) || CharacterSet.controlCharacters.contains($0) ? "?" : $0
        }))
    }

    /// A list line to a normalized absolute path; ignores the template's placeholder.
    static func path(from line: String, home: String) -> String? {
        var s = line
        for bullet in ["- ", "* ", "• "] where s.hasPrefix(bullet) { s.removeFirst(bullet.count) }
        if let bar = s.range(of: " | ") { s = String(s[..<bar.lowerBound]) }   // agent copied the whole row
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: " `\"'"))
        if s.hasPrefix("~") { s = home + s.dropFirst() }
        guard s.hasPrefix("/"), s != "/full/path/to/keep" else { return nil }
        return normalized(s)
    }

    static func normalized(_ path: String) -> String {
        var p = (path as NSString).standardizingPath
        while p.count > 1 && p.hasSuffix("/") { p.removeLast() }
        return p
    }

    /// Coding agents found on this Mac (command-line tools and apps). Only checks whether
    /// the files exist; nothing is run.
    static func installedAgents(home: String = NSHomeDirectory(), fileManager: FileManager = .default) -> [String] {
        let binDirs = ["/opt/homebrew/bin", "/usr/local/bin", "\(home)/.local/bin", "\(home)/.claude/local",
                       "\(home)/.npm-global/bin", "\(home)/.bun/bin", "\(home)/.volta/bin", "\(home)/.cargo/bin"]
        let tools: [(name: String, command: String, app: String?)] = [
            ("Claude Code", "claude", nil), ("Codex", "codex", "Codex.app"), ("Gemini CLI", "gemini", nil),
            ("Cursor", "cursor-agent", "Cursor.app"), ("Aider", "aider", nil), ("OpenCode", "opencode", nil),
        ]
        return tools.filter { t in
            binDirs.contains { fileManager.isExecutableFile(atPath: "\($0)/\(t.command)") }
                || t.app.map { fileManager.fileExists(atPath: "/Applications/\($0)") || fileManager.fileExists(atPath: "\(home)/Applications/\($0)") } == true
        }.map(\.name)
    }

    private static func bytes(_ n: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }

    private static func day(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
}

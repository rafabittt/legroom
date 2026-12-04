import SwiftUI
import AppKit

/// What the Cleanup tab hands to the sheet: the items as text for the prompt, and how to
/// find each node again when the agent's answer comes back.
struct AgentReviewRequest: Identifiable {
    let id = UUID()
    let items: [AgentReview.Item]
    /// Normalized path → node id in the Cleanup selection.
    let ids: [String: UUID]
    let prompt: String

    init(items: [AgentReview.Item], ids: [String: UUID]) {
        self.items = items
        self.ids = ids
        let lang = Locale.preferredLanguages.first ?? "en"
        let language = Locale(identifier: "en").localizedString(forIdentifier: lang) ?? "English"
        self.prompt = AgentReview.prompt(for: items, language: language)
    }
}

/// "Ask a coding agent": copy a prompt for Claude Code, Codex or another agent, then paste
/// its answer back. The answer can only uncheck items; nothing moves from here.
struct AgentReviewSheet: View {
    let request: AgentReviewRequest
    /// Ids the agent said to keep; the Cleanup tab unchecks them.
    let keep: (Set<UUID>) -> Void
    /// For screenshots only (ImageRenderer draws no ScrollView or text editor): plain text instead.
    var flat = false
    /// For screenshots only: an example answer already pasted and applied.
    var sampleAnswer: String? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var copied = false
    @State private var answer = ""
    @State private var result: String?
    @State private var agents: [String] = []

    init(request: AgentReviewRequest, keep: @escaping (Set<UUID>) -> Void, flat: Bool = false, sampleAnswer: String? = nil) {
        self.request = request
        self.keep = keep
        self.flat = flat
        self.sampleAnswer = sampleAnswer
        _agents = State(initialValue: AgentReview.installedAgents())
        if let sampleAnswer {
            _answer = State(initialValue: sampleAnswer)
            _result = State(initialValue: Self.summary(answer: sampleAnswer, request: request).text)
        }
    }

    private var totalBytes: Int64 { request.items.reduce(0) { $0 + $1.bytes } }

    var body: some View {
        let dark = scheme == .dark
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Ask a Coding Agent").font(.system(size: 18, weight: .semibold)).tracking(-0.3)
                Text("Legroom writes a prompt with every selected item: path, size, date, and what it is. Paste it into Claude Code, Codex, or another coding agent; it checks whether anything matters to your apps, projects, or automations. Then paste its answer here, and Legroom unchecks what it says to keep.")
                    .font(.system(size: 12)).foregroundStyle(.muted).fixedSize(horizontal: false, vertical: true)
                Label(agents.isEmpty
                      ? String(localized: "No coding agent found in the usual places. Any AI chat that can read your files works too.")
                      : String(localized: "Found on this Mac: \(agents.joined(separator: ", "))."),
                      systemImage: agents.isEmpty ? "questionmark.circle" : "checkmark.circle")
                    .font(.system(size: 11.5, weight: .medium)).foregroundStyle(.muted)
            }
            .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 14)
            Divider()

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        stepTitle(String(localized: "1. Copy the prompt"))
                        Spacer()
                        Text(request.items.count == 1 ? String(localized: "1 item · \(Format.bytes(totalBytes))")
                                                      : String(localized: "\(request.items.count) items · \(Format.bytes(totalBytes))"))
                            .font(.system(size: 11)).foregroundStyle(.muted).monospacedDigit()
                        PillButton(title: copied ? String(localized: "Copied") : String(localized: "Copy Prompt"),
                                   systemImage: copied ? "checkmark" : "doc.on.doc", compact: true) {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(request.prompt, forType: .string)
                            copied = true
                        }
                    }
                    Group {
                        let preview = Text(request.prompt).font(.system(size: 10.5, design: .monospaced)).foregroundStyle(.muted)
                            .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(10)
                        if flat { preview.frame(height: 130, alignment: .top).clipped() } else { ScrollView { preview } }
                    }
                    .frame(height: 130)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(dark ? 0.06 : 0.04)))
                    Label("The prompt includes your file paths. Your agent may send it to its AI service; Legroom itself sends nothing.",
                          systemImage: "lock")
                        .font(.system(size: 10.5)).foregroundStyle(.faint).fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        stepTitle(String(localized: "2. Paste the agent's answer"))
                        Spacer()
                        Button("Paste") { answer = NSPasteboard.general.string(forType: .string) ?? answer }
                            .controlSize(.small)
                    }
                    Group {
                        if flat {
                            Text(answer).font(.system(size: 11, design: .monospaced))
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.horizontal, 5).padding(.vertical, 6)
                        } else {
                            TextEditor(text: $answer).font(.system(size: 11, design: .monospaced)).scrollContentBackground(.hidden)
                        }
                    }
                        .padding(6)
                        .frame(height: 110)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(dark ? 0.06 : 0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.hairline(dark), lineWidth: 1))
                    if let result {
                        Text(result).font(.system(size: 11.5, weight: .medium)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(22)

            Divider()
            HStack(spacing: 10) {
                Text("Pasting an answer only unchecks items. Everything you move still goes to the Trash.")
                    .font(.system(size: 11)).foregroundStyle(.muted).fixedSize(horizontal: false, vertical: true)
                Spacer()
                PillButton(title: String(localized: "Close"), prominent: false) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                PillButton(title: String(localized: "Apply Answer"), systemImage: "checklist") { apply() }
                    .disabled(answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .opacity(answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
            }
            .padding(.horizontal, 22).padding(.vertical, 16)
        }
        .frame(width: 600)
        .background(dark ? Color(hex: 0x1C1C1F) : Color.white)
    }

    private func apply() {
        let r = Self.summary(answer: answer, request: request)
        keep(r.keep)
        result = r.text
    }

    /// Which items the answer keeps, and the sentence that reports it.
    private static func summary(answer: String, request: AgentReviewRequest) -> (keep: Set<UUID>, text: String) {
        guard let paths = AgentReview.keepPaths(in: answer) else {
            return ([], String(localized: "Couldn't find the list at the end of the answer. Paste the whole answer, including the block that starts with ```legroom-keep."))
        }
        let (kept, unknown) = AgentReview.match(keep: paths, items: Array(request.ids.keys))
        let found = Set(kept.compactMap { request.ids[$0] })
        var text: String
        switch found.count {
        case 0: text = String(localized: "The agent said everything can go to the Trash. Nothing was unchecked.")
        case 1: text = String(localized: "Unchecked 1 item the agent said to keep.")
        default: text = String(localized: "Unchecked \(found.count) items the agent said to keep.")
        }
        if unknown > 0 {
            text += " " + (unknown == 1 ? String(localized: "1 path in the answer isn't in this selection and was ignored.")
                                        : String(localized: "\(unknown) paths in the answer aren't in this selection and were ignored."))
        }
        return (found, text)
    }

    private func stepTitle(_ t: String) -> some View {
        Text(t).font(.system(size: 12.5, weight: .semibold))
    }
}

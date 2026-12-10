import SwiftUI

/// Small banner at the top of the main window when Sparkle has a new version:
/// "Legroom 1.0.11 is available." + "Update and Restart" + × (hidden until the next launch).
/// Same capsule as the "moved to the Trash" notice, in neutral colors: it informs, it doesn't alarm.
struct UpdateBannerView: View {
    @ObservedObject private var updates = Updates.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let dark = scheme == .dark
        Group {
            if let version = updates.banner.version {
                let message = updates.banner.isReady
                    ? String(localized: "Legroom \(version) is ready to install.")
                    : String(localized: "Legroom \(version) is available.")
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.brandGreen)
                        .accessibilityHidden(true)
                    Text(message)
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(1)
                    PillButton(title: String(localized: "Update and Restart"), compact: true) { updates.updateFromBanner() }
                    DismissButton { updates.dismissBanner() }
                }
                .padding(.leading, 14).padding(.trailing, 6).padding(.vertical, 5)
                .background(Capsule().fill(Theme.card(dark)))
                .overlay(Capsule().strokeBorder(Theme.hairline(dark), lineWidth: 1))
                .shadow(color: .black.opacity(dark ? 0.3 : 0.08), radius: 10, y: 4)
                .fixedSize()
                .padding(.top, 6).padding(.bottom, 2)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(message)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                .onAppear { AccessibilityNotification.Announcement(message).post() }
            }
        }
        .frame(maxWidth: .infinity)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 1.0), value: updates.banner.shown)
    }

    /// × that hides the banner until Legroom opens again.
    private struct DismissButton: View {
        let action: () -> Void
        @State private var hover = false
        var body: some View {
            let label = String(localized: "Hide until Legroom opens again")
            Button(action: action) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.muted)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Color.primary.opacity(hover ? 0.08 : 0)))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { h in withAnimation(h ? Theme.hoverIn : Theme.hoverOut) { hover = h } }
            .help(label)
            .accessibilityLabel(label)
        }
    }
}

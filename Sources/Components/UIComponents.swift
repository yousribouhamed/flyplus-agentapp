import SwiftUI

// MARK: - Status badge (Liquid Glass, tinted)

struct StatusBadge: View {
    let status: TaskStatus

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.icon)
                .font(.system(size: 10, weight: .bold))
            Text(status.rawValue)
                .font(Theme.font(size: 12, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .glassEffect(.regular.tint(status.color.opacity(0.9)).interactive(), in: .capsule)
    }
}

// MARK: - Circular glass icon button (used in the header)

struct GlassCircleButton: View {
    let icon: String
    var showsDot: Bool = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .frame(width: 46, height: 46)
                .overlay(alignment: .topTrailing) {
                    if showsDot {
                        Circle()
                            .fill(Theme.rejected)
                            .frame(width: 10, height: 10)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .offset(x: -8, y: 8)
                    }
                }
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
    }
}

// MARK: - Section header with optional trailing action

struct SectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: () -> Void = {}

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.font(.title3, weight: .bold))
                .foregroundStyle(.primary)
            Spacer()
            if let actionTitle {
                Button(action: action) {
                    Text(actionTitle)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Unified success feedback toast (Liquid Glass capsule)

/// App-wide confirmation toast: a fully rounded capsule with a checkmark on the
/// left and an iOS 26 Liquid Glass fill. Use via `.successToast(...)`.
struct AppSuccessToast: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(Theme.success)
                    .frame(width: 18, height: 18)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .black))
                    .foregroundStyle(.white)
            }

            Text(message)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .glassEffect(.regular.interactive(), in: .capsule)
        .shadow(color: .black.opacity(0.10), radius: 12, x: 0, y: 5)
    }
}

private struct SuccessToastModifier: ViewModifier {
    @Binding var isPresented: Bool
    let message: String
    var duration: Double = 2.0

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if isPresented {
                AppSuccessToast(message: message)
                    .padding(.bottom, 28)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(999)
                    .task {
                        try? await Task.sleep(for: .seconds(duration))
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            isPresented = false
                        }
                    }
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: isPresented)
    }
}

extension View {
    /// Presents the app's standard Liquid Glass success toast from the bottom.
    func successToast(isPresented: Binding<Bool>, message: String, duration: Double = 2.0) -> some View {
        modifier(SuccessToastModifier(isPresented: isPresented, message: message, duration: duration))
    }

    /// Constrains content to a comfortable reading column and centers it so the
    /// layout stays readable on iPad and in landscape instead of stretching
    /// edge-to-edge. Backgrounds remain full-bleed.
    func responsiveContentWidth(_ maxWidth: CGFloat = 720) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - A small "from → to" route chip

struct RouteChip: View {
    let fromIcon: String
    let toIcon: String
    var tint: Color = .white

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: fromIcon)
            Image(systemName: "arrow.right")
                .font(.system(size: 9, weight: .bold))
                .opacity(0.8)
            Image(systemName: toIcon)
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(tint)
    }
}

import SwiftUI

// MARK: - Environment toggle so the hamburger can open the drawer
// without having to thread a binding through every screen.

extension EnvironmentValues {
    @Entry var drawerToggle: @MainActor () -> Void = {}
}

// MARK: - DrawerView

struct DrawerView: View {
    @Binding var selection: AppTab
    @Binding var drawerRoute: DrawerRoute?
    var onClose: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x0B0D14), Color(hex: 0x141826)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, 22)
                    .padding(.top, 72)

                menu
                    .padding(.top, 32)
                    .padding(.horizontal, 10)

                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack(spacing: 12) {
            Image("FlyPlusLogo")
                .resizable()
                .scaledToFit()
                .frame(height: 30)

            Spacer()
            Circle()
                .fill(.white.opacity(0.10))
                .frame(width: 38, height: 38)
                .overlay(
                    Text("Y")
                        .font(Theme.font(.body, weight: .semibold))
                        .foregroundStyle(.white)
                )
        }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 2) {
            DrawerRow(icon: "exclamationmark.triangle.fill", label: "Incidents", selected: drawerRoute == .incidents) {
                drawerRoute = .incidents
                onClose()
            }
            DrawerRow(icon: "calendar.badge.clock",          label: "Shifts") { onClose() }
            DrawerRow(icon: "phone.fill",                    label: "Contact us") { onClose() }
        }
    }

    private func select(_ tab: AppTab) {
        selection = tab
        drawerRoute = nil
        onClose()
    }
}

// MARK: - Rows

private struct DrawerRow: View {
    let icon: String
    let label: String
    var selected: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 24)
                Text(label)
                    .font(Theme.font(.body, weight: .medium))
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? Color.white.opacity(0.08) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

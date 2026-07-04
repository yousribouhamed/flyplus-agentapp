import SwiftUI

/// Root container hosting the native iOS 26 Liquid Glass tab bar
/// plus a slide-out hamburger drawer.
struct RootView: View {
    @State private var selection: AppTab = .home
    @State private var drawerOpen = false
    @State private var drawerRoute: DrawerRoute?

    private let drawerOffsetRatio: CGFloat = 0.78

    var body: some View {
        ZStack(alignment: .leading) {
            // Base fill so the screen edges are always covered, even mid-animation.
            Theme.canvas.ignoresSafeArea()

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    DrawerView(selection: $selection, drawerRoute: $drawerRoute, onClose: close)

                    activeContent
                        .clipShape(RoundedRectangle(cornerRadius: drawerOpen ? 28 : 0, style: .continuous))
                        .shadow(color: .black.opacity(drawerOpen ? 0.45 : 0), radius: 28, x: -10, y: 0)
                        .offset(x: drawerOpen ? geo.size.width * drawerOffsetRatio : 0)
                        .allowsHitTesting(!drawerOpen)
                        .gesture(closeDragGesture)
                        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: drawerOpen)

                    closeTapZone(width: geo.size.width)
                }
            }
            .ignoresSafeArea()
        }
        .ignoresSafeArea(.keyboard)
        .environment(\.drawerToggle, toggle)
    }

    private var tabContent: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house.fill", value: .home) {
                HomeView()
            }
            Tab("Search", systemImage: "magnifyingglass", value: .search, role: .search) {
                GlobalSearchView(showsCancel: false)
            }
            Tab("Notifications", systemImage: "bell.fill", value: .notifications) {
                PlaceholderScreen(
                    title: "Notifications",
                    systemImage: "bell.fill",
                    message: "Review new assignments, airport updates and account alerts."
                )
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: .profile) {
                ProfileView()
            }
        }
        .tint(Theme.brand)
        .tabBarMinimizeBehavior(.onScrollDown)
    }

    @ViewBuilder
    private var activeContent: some View {
        if drawerRoute == .incidents {
            IncidentsFlowView {
                drawerRoute = nil
            }
        } else {
            tabContent
        }
    }

    // MARK: Drawer plumbing

    @ViewBuilder
    private func closeTapZone(width: CGFloat) -> some View {
        if drawerOpen {
            Color.black.opacity(0.0001)
                .frame(width: width * (1 - drawerOffsetRatio))
                .frame(maxHeight: .infinity)
                .offset(x: width * drawerOffsetRatio)
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
        }
    }

    private var closeDragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onEnded { value in
                guard drawerOpen else { return }
                if value.translation.width < -40 { close() }
            }
    }

    private func toggle() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            drawerOpen.toggle()
        }
    }

    private func close() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
            drawerOpen = false
        }
    }
}

enum AppTab: Hashable {
    case home, search, notifications, profile
}

enum DrawerRoute: Hashable {
    case incidents
}

/// Simple, on-brand placeholder for the not-yet-built tabs.
struct PlaceholderScreen: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: systemImage)
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 110, height: 110)
                    .glassEffect(.regular, in: .circle)
                Text(title)
                    .font(Theme.font(.title, weight: .bold))
                Text(message)
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 48)
            }
        }
    }
}

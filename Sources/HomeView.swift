import SwiftUI

struct HomeView: View {
    @Environment(\.drawerToggle) private var openDrawer
    @State private var isLocationOnline = true
    @State private var showsShiftChangeRequest = false
    @State private var showsSearch = false
    @State private var pendingSearchAction: SearchAction?
    @State private var showsMoverFlow = false
    @State private var showsCheckInFlow = false
    @State private var showsCheckoutFlow = false
    @State private var showsDriverFlow = false
    @State private var showsDriverTaggingFlow = false

    private let tasks = AgentTask.samples
    private let services = ServiceItem.all

    var body: some View {
        ZStack {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 28) {
                    topNavbar
                    searchField
                    activeShifts
                    activeTasks
                    myServices
                }
                .padding(.bottom, 104)
                .responsiveContentWidth()
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.always)

            scanFloatingButton
        }
        .background(Theme.canvas.ignoresSafeArea())
        .fullScreenCover(isPresented: $showsMoverFlow) {
            MoverFlowView {
                showsMoverFlow = false
            }
        }
        .fullScreenCover(isPresented: $showsCheckInFlow) {
            CheckInFlowView {
                showsCheckInFlow = false
            }
        }
        .fullScreenCover(isPresented: $showsCheckoutFlow) {
            CheckoutFlowView {
                showsCheckoutFlow = false
            }
        }
        .fullScreenCover(isPresented: $showsDriverFlow) {
            DriverFlowView(direction: .airportToDoor) {
                showsDriverFlow = false
            }
        }
        .fullScreenCover(isPresented: $showsDriverTaggingFlow) {
            DriverTaggingFlowView {
                showsDriverTaggingFlow = false
            }
        }
        .fullScreenCover(isPresented: $showsSearch, onDismiss: routePendingSearchAction) {
            GlobalSearchView { result in
                pendingSearchAction = result.action
                showsSearch = false
            }
        }
        .sheet(isPresented: $showsShiftChangeRequest) {
            ShiftChangeRequestSheet {
                showsShiftChangeRequest = false
            }
            .presentationDetents([.height(340)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
    }

    /// Routes a selected search result to its flow once the search cover has dismissed.
    private func routePendingSearchAction() {
        guard let action = pendingSearchAction else { return }
        pendingSearchAction = nil

        switch action {
        case .openCheckIn:       showsCheckInFlow = true
        case .openCheckout:      showsCheckoutFlow = true
        case .openDriver:        showsDriverFlow = true
        case .openMover:         showsMoverFlow = true
        case .openDriverTagging: showsDriverTaggingFlow = true
        case .none:              break
        }
    }

    // MARK: Top navbar

    private var topNavbar: some View {
        HStack(spacing: 14) {
            GlassCircleButton(icon: "line.3.horizontal", action: openDrawer)
            locationDetails
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var locationDetails: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(isLocationOnline ? "Location Online" : "Location Offline")
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(isLocationOnline ? Theme.success : Theme.muted)
                Text("King Abdulaziz International Airport")
                    .font(Theme.font(.headline, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 8)

            Toggle("Agent location", isOn: onlineToggleBinding)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.success)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isLocationOnline ? "Agent location online, King Abdulaziz International Airport" : "Agent location offline, King Abdulaziz International Airport")
    }

    private var onlineToggleBinding: Binding<Bool> {
        Binding(
            get: { isLocationOnline },
            set: { newValue in
                if newValue {
                    isLocationOnline = true
                } else {
                    showsShiftChangeRequest = true
                }
            }
        )
    }

    // MARK: Search

    private var searchField: some View {
        Button {
            showsSearch = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.muted)

                Text("Search jobs, luggage, services")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.muted)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .frame(maxWidth: .infinity)
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .accessibilityLabel("Search jobs, luggage, services")
    }

    private var scanFloatingButton: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button(action: {}) {
                    Text("Scan")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .frame(height: Theme.buttonHeight)
                }
                .buttonStyle(.plain)
                .background(Theme.brand, in: Capsule())
                .glassEffect(.regular.tint(Theme.brand.opacity(0.85)).interactive(), in: .capsule)
                .shadow(color: Theme.brand.opacity(0.34), radius: 18, x: 0, y: 10)
                .accessibilityLabel("Scan")
            }
            .padding(.trailing, 20)
            .padding(.bottom, 28)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    // MARK: Active shift

    private var activeShifts: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Active Shifts", actionTitle: "All Shifts")
                .padding(.horizontal, 20)

            activeShiftCard
        }
    }

    private var activeShiftCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Morning Shift")
                            .font(Theme.font(.headline, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)

                        Spacer(minLength: 8)

                        Text("5.2 hrs left")
                            .font(Theme.font(.subheadline, weight: .bold))
                            .foregroundStyle(Theme.brand)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }

                    Text("08:00 AM - 04:00 PM")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 5) {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Break 12:30 PM - 01:00 PM")
                            .lineLimit(1)
                    }
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                }
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Theme.brand, Theme.success],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * 0.35)
                }
            }
            .frame(height: 7)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.white.opacity(0.92))
                .shadow(color: .black.opacity(0.08), radius: 18, x: 0, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.85), lineWidth: 1)
        )
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Active shift, Morning Shift, 08:00 AM to 04:00 PM, break time 12:30 PM to 01:00 PM, 5.2 hours left")
    }

    // MARK: Active tasks

    private var activeTasks: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Active Tasks", actionTitle: "See all")
                .padding(.horizontal, 20)

            ScrollView(.horizontal) {
                HStack(spacing: 14) {
                    ForEach(tasks) { task in
                        Button {
                            if task.title == "Door to Airport" {
                                showsDriverTaggingFlow = true
                            } else if task.title == "Airport to Door" {
                                showsDriverFlow = true
                            }
                        } label: {
                            ActiveTaskCard(task: task)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 20)
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
        }
    }

    // MARK: My services

    private var myServices: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "My Services")
            VStack(spacing: 14) {
                ForEach(services) { service in
                    ServiceCard(service: service) {
                        if service.title == "Check-in" {
                            showsCheckInFlow = true
                        } else if service.title == "Check-out" {
                            showsCheckoutFlow = true
                        } else if service.title == "Mover" {
                            showsMoverFlow = true
                        } else if service.title == "Driver" {
                            showsDriverFlow = true
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
    }
}

struct ShiftChangeRequestSheet: View {
    let onContactAdmin: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Theme.rejected.opacity(0.95), Color(hex: 0xFF7A4F)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 112, height: 112)
                        .shadow(color: Theme.rejected.opacity(0.22), radius: 20, x: 0, y: 10)

                    Image(systemName: "exclamationmark")
                        .font(.system(size: 58, weight: .black))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.12), radius: 4, x: 0, y: 2)
                }

                VStack(spacing: 8) {
                    Text("Request Shift Change")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)

                    Text("You can't go offline during your active shift. Contact admin to request a shift change.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)

            Button(action: onContactAdmin) {
                Text("Contact Admin")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight + 4)
                    .background(
                        LinearGradient(
                            colors: [Theme.brand, Color(hex: 0x4BA6F2)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .shadow(color: Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

#Preview {
    RootView()
}

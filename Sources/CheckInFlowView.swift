import SwiftUI

struct CheckInFlowView: View {
    var onClose: () -> Void

    @State private var path: [CheckInRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            CheckInHubView(
                onClose: onClose,
                onReceive: { path.append(.receive) },
                onDispatch: { path.append(.dispatchList) },
                onCustody: { path.append(.custody) }
            )
            .navigationDestination(for: CheckInRoute.self) { route in
                switch route {
                case .receive:
                    CheckInReceiveView(onBack: { path.removeLast() })
                case .dispatchList:
                    CheckInDispatchListView(
                        flights: CheckInFlight.samples,
                        onBack: { path.removeLast() },
                        onSelect: { path.append(.dispatchDetail($0)) }
                    )
                case .dispatchDetail(let flight):
                    CheckInDispatchDetailView(flight: flight, onBack: { path.removeLast() })
                case .custody:
                    CheckInCustodyView(onBack: { path.removeLast() })
                }
            }
        }
        .tint(Theme.brand)
    }
}

private enum CheckInRoute: Hashable {
    case receive
    case dispatchList
    case dispatchDetail(CheckInFlight)
    case custody
}

private struct CheckInHubView: View {
    let onClose: () -> Void
    let onReceive: () -> Void
    let onDispatch: () -> Void
    let onCustody: () -> Void

    @State private var showsScanner = false
    @State private var scanLeadsToReceive = false

    var body: some View {
        ZStack {
            CheckInBackground()

            VStack(spacing: 0) {
                CheckInNavBar(title: "Check-in", subtitle: "Luggage operations", onBack: onClose) {
                    Button {
                        scanLeadsToReceive = false
                        showsScanner = true
                    } label: {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(Theme.brand)
                            .frame(width: 44, height: 44)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Scan")
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        CheckInCommandPanel()
                            .checkInScrollTransition()

                        CheckInQuickActions(
                            onReceive: {
                                scanLeadsToReceive = true
                                showsScanner = true
                            },
                            onDispatch: onDispatch
                        )
                        .checkInScrollTransition()

                        CheckInCustodyStrip(action: onCustody)
                        .checkInScrollTransition()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 44)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showsScanner) {
            CheckInScannerView(
                onBack: { showsScanner = false },
                onComplete: {
                    showsScanner = false
                    if scanLeadsToReceive {
                        onReceive()
                    }
                }
            )
        }
    }
}

private struct CheckInReceiveView: View {
    let onBack: () -> Void

    @State private var selectedIDs: Set<UUID> = Set(CheckInBag.receiveBags.map(\.id))
    @State private var showsPassport = false
    @State private var showsSuccess = false

    private let passenger = CheckInPassenger.sample
    private let flight = CheckInFlight.samples[0]
    private let bags = CheckInBag.receiveBags

    private var indexedBags: [(index: Int, bag: CheckInBag)] {
        bags.enumerated().map { (index: $0.offset, bag: $0.element) }
    }
    private var selectedBags: [(index: Int, bag: CheckInBag)] {
        indexedBags.filter { selectedIDs.contains($0.bag.id) }
    }
    private var remainingBags: [(index: Int, bag: CheckInBag)] {
        indexedBags.filter { !selectedIDs.contains($0.bag.id) }
    }

    private func toggle(_ bag: CheckInBag) {
        if selectedIDs.contains(bag.id) {
            selectedIDs.remove(bag.id)
        } else {
            selectedIDs.insert(bag.id)
        }
    }

    @ViewBuilder
    private func bagGrid(_ items: [(index: Int, bag: CheckInBag)]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
            ForEach(items, id: \.bag.id) { item in
                CheckInReceiveBagTile(
                    bag: item.bag,
                    isSelected: selectedIDs.contains(item.bag.id),
                    photoIndex: item.index
                ) {
                    toggle(item.bag)
                }
                .checkInScrollTransition()
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            CheckInBackground()

            VStack(spacing: 0) {
                CheckInNavBar(title: "Receive", subtitle: "Receive bags", onBack: onBack)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        CheckInReceiveHeader(
                            selectedCount: selectedIDs.count,
                            totalCount: bags.count
                        )
                        .checkInScrollTransition()

                        CheckInPassengerCard(
                            passenger: passenger,
                            showsPassport: showsPassport
                        ) {
                            showsPassport.toggle()
                        }
                        .checkInScrollTransition()

                        CheckInFlightBatchCard(flight: flight, isHero: true)
                            .checkInScrollTransition()

                        CheckInBagAllowanceCard(
                            totalAllowance: passenger.totalAllowance,
                            individualWeight: passenger.individualBagWeight
                        )
                        .checkInScrollTransition()

                        SectionHeader(title: "Bags from driver", actionTitle: selectedIDs.count == bags.count ? "Clear" : "Select all") {
                            if selectedIDs.count == bags.count {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(bags.map(\.id))
                            }
                        }
                        .checkInScrollTransition()

                        if !selectedBags.isEmpty {
                            CheckInBagCountHeader(title: "Selected", count: selectedBags.count, tint: Theme.success)
                            bagGrid(selectedBags)
                        }

                        if !remainingBags.isEmpty {
                            CheckInBagCountHeader(title: "Remaining", count: remainingBags.count, tint: Theme.brand)
                            bagGrid(remainingBags)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 132)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }

            VStack(spacing: 10) {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        showsSuccess = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            showsSuccess = false
                        }
                    }
                } label: {
                    Text(selectedIDs.isEmpty ? "Select bags to receive" : "Receive selected bags (\(selectedIDs.count))")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(selectedIDs.isEmpty ? Color.primary.opacity(0.4) : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(selectedIDs.isEmpty ? Theme.muted.opacity(0.28) : Theme.success, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(selectedIDs.isEmpty)

                Button(action: {}) {
                    Text("Scan QR")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                    .fill(.white)
                    .shadow(color: .black.opacity(0.10), radius: 22, x: 0, y: -6)
                    .ignoresSafeArea(edges: .bottom)
            )

            if showsSuccess {
                CheckInReceiveSuccessToast()
                    .padding(.bottom, 126)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CheckInDispatchListView: View {
    let flights: [CheckInFlight]
    let onBack: () -> Void
    let onSelect: (CheckInFlight) -> Void

    var body: some View {
        ZStack {
            CheckInBackground()

            VStack(spacing: 0) {
                CheckInNavBar(title: "Dispatch", subtitle: "Luggage to be dispatched", onBack: onBack)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        CheckInDispatchSummary(flights: flights)
                            .checkInScrollTransition()

                        ForEach(flights) { flight in
                            Button {
                                onSelect(flight)
                            } label: {
                                CheckInFlightBatchCard(flight: flight)
                            }
                            .buttonStyle(.plain)
                            .checkInScrollTransition()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 44)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CheckInDispatchDetailView: View {
    let flight: CheckInFlight
    let onBack: () -> Void

    @State private var selectedIDs: Set<UUID> = []
    @State private var showsConfirm = false
    @State private var showsSuccess = false

    private let bags = CheckInBag.dispatchBags

    var body: some View {
        ZStack(alignment: .bottom) {
            CheckInBackground()

            VStack(spacing: 0) {
                CheckInNavBar(title: "Dispatch", subtitle: flight.number, onBack: onBack)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        CheckInFlightBatchCard(flight: flight, isHero: true)
                            .checkInScrollTransition()

                        SectionHeader(title: "Bags to dispatch (\(bags.count))", actionTitle: selectedIDs.count == bags.count ? "Clear" : "Select all") {
                            if selectedIDs.count == bags.count {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(bags.map(\.id))
                            }
                        }
                        .checkInScrollTransition()

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                            ForEach(Array(bags.enumerated()), id: \.element.id) { index, bag in
                                CheckInSelectableBagTile(
                                    bag: bag,
                                    isSelected: selectedIDs.contains(bag.id),
                                    photoIndex: index
                                ) {
                                    if selectedIDs.contains(bag.id) {
                                        selectedIDs.remove(bag.id)
                                    } else {
                                        selectedIDs.insert(bag.id)
                                    }
                                }
                                .checkInScrollTransition()
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 132)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }

            VStack(spacing: 10) {
                Button {
                    showsConfirm = true
                } label: {
                    Text(selectedIDs.isEmpty ? "Select bags to dispatch" : "Dispatch selected luggage (\(selectedIDs.count))")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(selectedIDs.isEmpty ? Color.primary.opacity(0.4) : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(selectedIDs.isEmpty ? Theme.muted.opacity(0.28) : Theme.brand, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(selectedIDs.isEmpty)

                Button(action: {}) {
                    Text("Scan bags")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous)
                    .fill(.white)
                    .shadow(color: .black.opacity(0.10), radius: 22, x: 0, y: -6)
                    .ignoresSafeArea(edges: .bottom)
            )

            if showsSuccess {
                CheckInSuccessToast()
                    .padding(.bottom, 126)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showsConfirm) {
            CheckInDispatchConfirmSheet(count: selectedIDs.count) {
                showsConfirm = false
            } onConfirm: {
                showsConfirm = false
                selectedIDs.removeAll()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                    showsSuccess = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        showsSuccess = false
                    }
                }
            }
            .presentationDetents([.height(250)])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color(hex: 0xE8F2FF))
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CheckInCustodyView: View {
    let onBack: () -> Void

    @State private var selectedBag: CheckInBag?
    private let bags = CheckInBag.custodyBags

    var body: some View {
        ZStack {
            CheckInBackground()

            VStack(spacing: 0) {
                CheckInNavBar(title: "Bags in custody", subtitle: "Held luggage", onBack: onBack)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Total bags")
                                .font(Theme.font(.title3, weight: .black))
                            Text("\(bags.count)")
                                .font(Theme.font(.caption, weight: .black))
                                .foregroundStyle(.white)
                                .frame(minWidth: 28, minHeight: 26)
                                .background(Theme.brand, in: Capsule())
                        }
                        .checkInScrollTransition()

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                            ForEach(Array(bags.enumerated()), id: \.element.id) { index, bag in
                                CheckInCustodyTile(bag: bag, photoIndex: index) {
                                    selectedBag = bag
                                }
                                .checkInScrollTransition()
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 44)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }
        }
        .sheet(item: $selectedBag) { bag in
            CheckInBagDetailSheet(bag: bag, photoIndex: bags.firstIndex(where: { $0.id == bag.id }) ?? 0)
                .presentationDetents([.height(420)])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color(hex: 0xE8F2FF))
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CheckInBackground: View {
    var body: some View {
        Theme.canvas.ignoresSafeArea()
    }
}

private struct CheckInNavBar<Trailing: View>: View {
    let title: String
    let subtitle: String
    let onBack: () -> Void
    @ViewBuilder var trailing: Trailing

    init(title: String, subtitle: String, onBack: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.subtitle = subtitle
        self.onBack = onBack
        self.trailing = trailing()
    }

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                Spacer()

                trailing
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

private struct CheckInScannerView: View {
    let onBack: () -> Void
    let onComplete: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(hex: 0x08111F), Color(hex: 0x182B46)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(.white.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Scan bags")
                            .font(Theme.font(.title3, weight: .black))
                            .foregroundStyle(.white)
                        Text("Live luggage scanner")
                            .font(Theme.font(.caption, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.68))
                    }

                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 6)

                Spacer()

                VStack(spacing: 20) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 32, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.16), .white.opacity(0.06)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(height: 292)

                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(.white.opacity(0.94))
                            .frame(height: 174)
                            .overlay {
                                Image(systemName: "suitcase.rolling.fill")
                                    .font(.system(size: 64, weight: .bold))
                                    .foregroundStyle(Theme.brand.opacity(0.85))
                            }
                            .padding(.horizontal, 24)

                        Rectangle()
                            .fill(Theme.brand.opacity(0.85))
                            .frame(height: 3)
                            .shadow(color: Theme.brand.opacity(0.8), radius: 10, y: 0)
                            .padding(.horizontal, 38)

                        CheckInScannerCorners()
                            .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .frame(height: 314)
                            .padding(.horizontal, 12)
                    }

                    VStack(spacing: 8) {
                        Label("Camera permission ready", systemImage: "barcode.viewfinder")
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(.white)
                        Text("Align the bag tag inside the frame to scan its barcode.")
                            .font(Theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.74))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 32)
                }

                Spacer()
            }

            Button(action: onComplete) {
                HStack(spacing: 10) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 18, weight: .bold))
                    Text("Scan bag")
                        .font(Theme.font(.headline, weight: .black))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Theme.brand.opacity(0.32), radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CheckInScannerCorners: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let length = min(rect.width, rect.height) * 0.16

        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))

        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))

        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))

        path.move(to: CGPoint(x: rect.minX + length, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - length))

        return path
    }
}

private struct CheckInCommandPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Check-in operations")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Receive handoffs, release flight batches, and keep custody bags visible.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 10)

                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 58, height: 58)
                    .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
        .shadow(color: Theme.brand.opacity(0.10), radius: 20, x: 0, y: 12)
    }
}

private struct CheckInQuickActions: View {
    let onReceive: () -> Void
    let onDispatch: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            CheckInActionTile(
                title: "Receive",
                subtitle: "From driver",
                metric: "3 bags",
                icon: "person.crop.circle.badge.checkmark",
                tint: Theme.success,
                action: onReceive
            )

            CheckInActionTile(
                title: "Dispatch",
                subtitle: "Flight batches",
                metric: "3 flights",
                icon: "airplane.departure",
                tint: Theme.brand,
                action: onDispatch
            )
        }
    }
}

private struct CheckInActionTile: View {
    let title: String
    let subtitle: String
    let metric: String
    let icon: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    Image(systemName: icon)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(tint)
                        .frame(width: 48, height: 48)
                        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Spacer()

                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(tint)
                        .frame(width: 28, height: 28)
                        .background(tint.opacity(0.10), in: Circle())
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Text(metric)
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(tint.opacity(0.12), in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.76), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct CheckInCustodyStrip: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "suitcase.rolling.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.warning)
                    .frame(width: 48, height: 48)
                    .background(Theme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Custody shelf")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("3 held bags awaiting release")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(16)
            .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.76), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Section sub-header with a count chip — mirrors the Mover flow's
/// Remaining/Picked-up section headers so selection state reads consistently.
private struct CheckInBagCountHeader: View {
    let title: String
    let count: Int
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.primary)
            Text("\(count)")
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(tint)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(tint.opacity(0.12), in: Capsule())
            Spacer(minLength: 0)
        }
    }
}

private struct CheckInStatPill: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(color)
            Text(title)
                .font(Theme.font(size: 10, weight: .black))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct CheckInReceiveHeader: View {
    let selectedCount: Int
    let totalCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Theme.success, in: RoundedRectangle(cornerRadius: 19, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Verify passenger and receive bags")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Use the QR, passenger details, and bag count before moving luggage into custody.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
    }
}

private struct CheckInPassengerCard: View {
    let passenger: CheckInPassenger
    let showsPassport: Bool
    let togglePassport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Theme.brand, Color(hex: 0x6B4CFF)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    Text(passenger.initials)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                }
                .frame(width: 54, height: 54)

                VStack(alignment: .leading, spacing: 4) {
                    Text(passenger.name)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Booking \(passenger.bookingID)")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer()

                Label("Verified", systemImage: "checkmark.seal.fill")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.success)
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                    .background(Theme.success.opacity(0.12), in: Capsule())
            }

            HStack(alignment: .center, spacing: 12) {
                CheckInQRCodeView()
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 132)

                VStack(spacing: 0) {
                    CheckInPassengerDetailRow(title: "Passport", value: passenger.passportNumber)
                    Divider().opacity(0.5)
                    CheckInPassengerDetailRow(title: "QR validity", value: passenger.qrValidity)
                    Divider().opacity(0.5)
                    CheckInPassengerDetailRow(title: "Travel class", value: passenger.travelClass)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
        .shadow(color: Theme.brand.opacity(0.08), radius: 18, x: 0, y: 10)
    }
}

private struct CheckInPassengerDetailRow: View {
    let title: String
    let value: String
    var trailingIcon: String?
    var action: () -> Void = {}

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(Theme.font(.footnote, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
                .fixedSize()

            Spacer(minLength: 4)

            Text(value)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.55)

            if let trailingIcon {
                Button(action: action) {
                    Image(systemName: trailingIcon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 13)
    }
}

private struct CheckInQRCodeView: View {
    var body: some View {
        Image("ClaimQR")
            .resizable()
            .scaledToFit()
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.brand.opacity(0.10), lineWidth: 1)
            )
    }
}

private struct CheckInBagAllowanceCard: View {
    let totalAllowance: String
    let individualWeight: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Bag allowance")

            HStack(spacing: 10) {
                CheckInAllowanceMetric(
                    title: "Total allowance",
                    value: totalAllowance,
                    icon: "scalemass.fill",
                    color: Theme.brand
                )
                CheckInAllowanceMetric(
                    title: "Each bag",
                    value: individualWeight,
                    icon: "suitcase.rolling.fill",
                    color: Theme.success
                )
            }
        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
    }
}

private struct CheckInAllowanceMetric: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.font(size: 10, weight: .black))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(value)
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(color.opacity(0.09), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CheckInReceiveBagTile: View {
    let bag: CheckInBag
    let isSelected: Bool
    var photoIndex: Int = 0
    let action: () -> Void

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                // Clean bag photo — no scan badge or on-image checkbox.
                Color.clear
                    .aspectRatio(1.1, contentMode: .fit)
                    .overlay {
                        Image(photo)
                            .resizable()
                            .scaledToFill()
                            .saturation(isSelected ? 1 : 0.92)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // White info area hosts the selection checkbox.
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 5) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Driver bag")
                                .font(Theme.font(size: 10, weight: .black))
                                .foregroundStyle(Theme.success)
                            Text(bag.code)
                                .font(Theme.font(.subheadline, weight: .black))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }

                        Text(isSelected ? "Ready for custody" : "Not accepted")
                            .font(Theme.font(size: 10, weight: .black))
                            .foregroundStyle(isSelected ? Theme.success : Theme.muted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background((isSelected ? Theme.success : Theme.muted).opacity(0.10), in: Capsule())
                    }

                    Spacer(minLength: 0)

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(isSelected ? Theme.success : Theme.muted.opacity(0.4))
                }
            }
            .padding(13)
            .background(.white.opacity(isSelected ? 0.86 : 0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isSelected ? Theme.success : .white.opacity(0.72), lineWidth: isSelected ? 1.6 : 1)
            )
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .shadow(color: isSelected ? Theme.success.opacity(0.12) : .clear, radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
    }
}

private struct CheckInHeroCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(tint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                Text(title)
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(subtitle)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
    }
}

private struct CheckInDispatchSummary: View {
    let flights: [CheckInFlight]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Theme.brand)
                    Image(systemName: "airplane.departure")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Dispatch queue")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Saudi Arabia Airlines")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()
            }

            HStack(spacing: 10) {
                CheckInStatPill(title: "Flights", value: "\(flights.count)", color: Theme.brand)
                CheckInStatPill(title: "Bags", value: "\(flights.reduce(0) { $0 + $1.bagCount })", color: Theme.success)
            }
        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
    }
}

private struct CheckInFlightBatchCard: View {
    let flight: CheckInFlight
    var isHero = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image("SaudiaLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 22)

                VStack(alignment: .leading, spacing: 4) {
                    Text(flight.airline)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text(flight.number)
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                HStack(spacing: 5) {
                    Text("\(flight.bagCount)")
                        .font(Theme.font(.caption, weight: .black))
                    Image(systemName: "suitcase.rolling.fill")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(Theme.brand)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Theme.brand.opacity(0.10), in: Capsule())
            }

            HStack(alignment: .center, spacing: 12) {
                CheckInAirportNode(code: flight.from, time: flight.departureTime, date: flight.departureDate)

                VStack(spacing: 6) {
                    Rectangle()
                        .fill(Theme.brand.opacity(0.18))
                        .frame(height: 2)
                        .overlay {
                            Image(systemName: "airplane")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(Theme.brand)
                                .padding(.horizontal, 9)
                                .background(Color(hex: 0xF3F8FF), in: Capsule())
                        }
                }

                CheckInAirportNode(code: flight.to, time: flight.arrivalTime, date: flight.arrivalDate, alignment: .trailing)
            }
        }
        .padding(isHero ? 20 : 18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: isHero ? 28 : 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: isHero ? 28 : 24))
        .overlay(
            RoundedRectangle(cornerRadius: isHero ? 28 : 24, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
        .shadow(color: Theme.brand.opacity(0.08), radius: 18, x: 0, y: 10)
    }
}

private struct CheckInAirportNode: View {
    let code: String
    let time: String
    let date: String
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: 4) {
            Text(code)
                .font(Theme.font(.title2, weight: .black))
                .foregroundStyle(Theme.brand)
            Text(time)
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)
            Text(date)
                .font(Theme.font(.subheadline, weight: .bold))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }
}

private struct CheckInSelectableBagTile: View {
    let bag: CheckInBag
    let isSelected: Bool
    var photoIndex: Int = 0
    let action: () -> Void

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                // Clean bag photo — no scan badge or on-image checkbox.
                Color.clear
                    .aspectRatio(1.1, contentMode: .fit)
                    .overlay {
                        Image(photo)
                            .resizable()
                            .scaledToFill()
                            .saturation(isSelected ? 1 : 0.92)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                // White info area now hosts the selection checkbox.
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 5) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Bag ID")
                                .font(Theme.font(size: 10, weight: .black))
                                .foregroundStyle(Theme.muted)
                            Text(bag.code)
                                .font(Theme.font(.subheadline, weight: .black))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }

                        Text(isSelected ? "Selected" : "Ready")
                            .font(Theme.font(size: 10, weight: .black))
                            .foregroundStyle(isSelected ? Theme.brand : Theme.success)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background((isSelected ? Theme.brand : Theme.success).opacity(0.10), in: Capsule())
                    }

                    Spacer(minLength: 0)

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(isSelected ? Theme.brand : Theme.muted.opacity(0.4))
                }
            }
            .padding(13)
            .background(.white.opacity(isSelected ? 0.86 : 0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isSelected ? Theme.brand : .white.opacity(0.72), lineWidth: isSelected ? 1.6 : 1)
            )
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .shadow(color: isSelected ? Theme.brand.opacity(0.12) : .clear, radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
    }
}

private struct CheckInCustodyTile: View {
    let bag: CheckInBag
    var photoIndex: Int = 0
    let action: () -> Void

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                // Clean bag photo with a custody "Checked" status badge.
                Color.clear
                    .aspectRatio(1.1, contentMode: .fit)
                    .overlay {
                        Image(photo)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text("Checked")
                                .font(Theme.font(size: 10, weight: .black))
                        }
                        .foregroundStyle(Theme.success)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.92), in: Capsule())
                        .padding(9)
                    }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Custody")
                        .font(Theme.font(size: 10, weight: .black))
                        .foregroundStyle(Theme.cyan)
                    Text(bag.code)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
            }
            .padding(13)
            .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.72), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct CheckInBagImage: View {
    let isSelected: Bool
    let tint: Color

    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [tint.opacity(0.16), Theme.success.opacity(0.10), .white.opacity(0.76)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .bottomLeading) {
                    Image(systemName: "suitcase.rolling.fill")
                        .font(.system(size: 42, weight: .bold))
                        .foregroundStyle(tint.opacity(0.62))
                        .padding(14)
                }
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 5) {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 10, weight: .bold))
                        Text("Checked")
                            .font(Theme.font(size: 10, weight: .black))
                    }
                    .foregroundStyle(tint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.78), in: Capsule())
                    .padding(9)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(.white.opacity(0.62), lineWidth: 1)
                }

            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(isSelected ? Theme.brand : Theme.muted.opacity(0.45))
                .background(.white, in: Circle())
                .padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CheckInCustodyPreview: View {
    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            MoverMetricPill(title: "Custody", value: "\(count)", color: Theme.brand)
            MoverMetricPill(title: "Ready", value: "3", color: Theme.success)
            MoverMetricPill(title: "Issues", value: "0", color: Theme.warning)
        }
    }
}

private struct CheckInDispatchConfirmSheet: View {
    let count: Int
    let onCancel: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Dispatch luggage")
                .font(Theme.font(.title3, weight: .black))
            Text("Make sure you deliver the right luggage bags to the right airline desk.")
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(.secondary)

            Button(action: onConfirm) {
                Text("Dispatch selected luggage (\(count))")
                    .font(Theme.font(.headline, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: onCancel) {
                Text("Cancel")
                    .font(Theme.font(.headline, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(.white.opacity(0.45), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous).stroke(Theme.brand, lineWidth: 1.4))
            }
            .buttonStyle(.plain)
        }
        .padding(24)
    }
}

private struct CheckInSuccessToast: View {
    var body: some View {
        AppSuccessToast(message: "Luggage dispatched successfully")
    }
}

private struct CheckInReceiveSuccessToast: View {
    var body: some View {
        AppSuccessToast(message: "Bags received into custody")
    }
}

private struct CheckInBagDetailSheet: View {
    let bag: CheckInBag
    var photoIndex: Int = 0

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }

    var body: some View {
        VStack(spacing: 18) {
            Color.clear
                .frame(height: 240)
                .overlay {
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("Checked")
                            .font(Theme.font(.caption, weight: .black))
                    }
                    .foregroundStyle(Theme.success)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.92), in: Capsule())
                    .padding(12)
                }

            HStack(spacing: 6) {
                Text("Bag ID")
                    .font(Theme.font(.title3, weight: .bold))
                    .foregroundStyle(Theme.muted)
                Text(bag.code)
                    .font(Theme.font(.title3, weight: .black))
            }
        }
        .padding(24)
    }
}

private struct CheckInPassenger: Hashable {
    let name: String
    let passportNumber: String
    let bookingID: String
    let qrValidity: String
    let travelClass: String
    let totalAllowance: String
    let individualBagWeight: String

    var initials: String {
        name.split(separator: " ").compactMap(\.first).prefix(2).map(String.init).joined()
    }

    var maskedPassport: String {
        guard passportNumber.count > 3 else {
            return passportNumber
        }

        return "•••••" + passportNumber.suffix(3)
    }

    static let sample = CheckInPassenger(
        name: "Hina tarqi",
        passportNumber: "192278507",
        bookingID: "09727656166",
        qrValidity: "Till 12 Apr 2025",
        travelClass: "Economy",
        totalAllowance: "100 KG",
        individualBagWeight: "21.51 KG"
    )
}

private struct CheckInFlight: Identifiable, Hashable {
    let id = UUID()
    let airline: String
    let from: String
    let to: String
    let departureTime: String
    let arrivalTime: String
    let departureDate: String
    let arrivalDate: String
    let number: String
    let bagCount: Int

    static let samples: [CheckInFlight] = [
        .init(airline: "Saudi Arabia Airlines", from: "RUH", to: "JED", departureTime: "21:30", arrivalTime: "05:55", departureDate: "Feb 10", arrivalDate: "Feb 11", number: "BA2490", bagCount: 2),
        .init(airline: "Saudi Arabia Airlines", from: "RUH", to: "JED", departureTime: "21:30", arrivalTime: "05:55", departureDate: "Feb 10", arrivalDate: "Feb 11", number: "BA2490", bagCount: 4),
        .init(airline: "Saudi Arabia Airlines", from: "RUH", to: "JED", departureTime: "21:30", arrivalTime: "05:55", departureDate: "Feb 10", arrivalDate: "Feb 11", number: "BA2490", bagCount: 3)
    ]
}

private struct CheckInBag: Identifiable, Hashable {
    let id = UUID()
    let code: String

    static let receiveBags: [CheckInBag] = (0..<3).map { _ in .init(code: "14184915r") }
    static let dispatchBags: [CheckInBag] = (0..<16).map { _ in .init(code: "14184915r") }
    static let custodyBags: [CheckInBag] = (0..<6).map { _ in .init(code: "14184915r") }
}

private extension View {
    func checkInScrollTransition() -> some View {
        scrollTransition { content, phase in
            content
                .opacity(phase.isIdentity ? 1 : 0.78)
                .scaleEffect(phase.isIdentity ? 1 : 0.98)
        }
    }
}

#Preview {
    CheckInFlowView {}
}

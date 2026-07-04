import SwiftUI

struct CheckoutFlowView: View {
    let onClose: () -> Void

    @State private var path: [CheckoutRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            CheckoutHubView(
                onClose: onClose,
                onReceive: { path.append(.receiveFromMover) },
                onDispatch: { path.append(.dispatchToDriver) },
                onRecovered: { path.append(.receiveRecoveredBags) },
                onCustody: { path.append(.bagsInCustody) }
            )
            .navigationDestination(for: CheckoutRoute.self) { route in
                switch route {
                case .receiveFromMover:
                    CheckoutReceiveMoverView(onBack: { path.removeLast() })
                case .dispatchToDriver:
                    CheckoutDispatchDriverView(onBack: { path.removeLast() })
                case .receiveRecoveredBags:
                    CheckoutRecoveredBagsView(onBack: { path.removeLast() })
                case .bagsInCustody:
                    CheckoutCustodyView(onBack: { path.removeLast() })
                }
            }
        }
        .tint(Theme.brand)
    }
}

private enum CheckoutRoute: Hashable {
    case receiveFromMover
    case dispatchToDriver
    case receiveRecoveredBags
    case bagsInCustody
}

private struct CheckoutHubView: View {
    let onClose: () -> Void
    let onReceive: () -> Void
    let onDispatch: () -> Void
    let onRecovered: () -> Void
    let onCustody: () -> Void

    @State private var scanIntent: CheckoutScanIntent?

    var body: some View {
        ZStack {
            CheckoutBackground()

            VStack(spacing: 0) {
                CheckoutTopBar(title: "Check-out", subtitle: "Desk operations", onBack: onClose) {
                    Button {
                        // Standalone barcode scan from the desk header.
                        scanIntent = CheckoutScanIntent(isQR: false, proceed: false)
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

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        CheckoutCommandPanel()
                            .checkoutScrollTransition()

                        CheckoutQuickActions(
                            onReceive: {
                                // Mover handoff → scan the bag barcodes first.
                                scanIntent = CheckoutScanIntent(isQR: false, proceed: true)
                            },
                            onDispatch: {
                                // Driver release → scan the driver's QR code first.
                                scanIntent = CheckoutScanIntent(isQR: true, proceed: true)
                            }
                        )
                        .checkoutScrollTransition()

                        CheckoutRecoveredCard(action: onRecovered)
                            .checkoutScrollTransition()

                        CheckoutUtilityRow(
                            icon: "suitcase.rolling.fill",
                            title: "Bags in custody",
                            subtitle: "3 bags ready for driver assignment",
                            badge: "3",
                            tint: Theme.warning,
                            action: onCustody
                        )
                        .checkoutScrollTransition()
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
        .fullScreenCover(item: $scanIntent) { intent in
            CheckoutScannerView(
                isQR: intent.isQR,
                onBack: { scanIntent = nil },
                onComplete: {
                    let proceed = intent.proceed
                    let wasQR = intent.isQR
                    scanIntent = nil
                    if proceed {
                        if wasQR {
                            onDispatch()
                        } else {
                            onReceive()
                        }
                    }
                }
            )
        }
    }
}

private struct CheckoutScanIntent: Identifiable {
    let id = UUID()
    /// QR for driver dispatch, barcode for mover receive.
    let isQR: Bool
    /// Whether a successful scan should continue into the next screen.
    let proceed: Bool
}

private struct CheckoutScannerView: View {
    let isQR: Bool
    let onBack: () -> Void
    let onComplete: () -> Void

    private var title: String { isQR ? "Scan driver QR" : "Scan bags" }
    private var subtitle: String {
        isQR
        ? "Scan the QR code shown in the driver's app to release custody."
        : "Align each bag tag inside the frame to receive it from the mover."
    }
    private var headerIcon: String { isQR ? "qrcode.viewfinder" : "barcode.viewfinder" }
    private var previewIcon: String { isQR ? "qrcode" : "suitcase.rolling.fill" }
    private var actionTitle: String { isQR ? "Scan QR code" : "Scan bag" }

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
                        Text(title)
                            .font(Theme.font(.title3, weight: .black))
                            .foregroundStyle(.white)
                        Text(isQR ? "Live QR scanner" : "Live luggage scanner")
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
                                Image(systemName: previewIcon)
                                    .font(.system(size: 64, weight: .bold))
                                    .foregroundStyle(Theme.brand.opacity(0.85))
                            }
                            .padding(.horizontal, 24)

                        Rectangle()
                            .fill(Theme.brand.opacity(0.85))
                            .frame(height: 3)
                            .shadow(color: Theme.brand.opacity(0.8), radius: 10, y: 0)
                            .padding(.horizontal, 38)

                        CheckoutScannerCorners()
                            .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .frame(height: 314)
                            .padding(.horizontal, 12)
                    }

                    VStack(spacing: 8) {
                        Label("Camera permission ready", systemImage: headerIcon)
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(.white)
                        Text(subtitle)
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
                    Text(actionTitle)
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

private struct CheckoutScannerCorners: Shape {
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

private struct CheckoutReceiveMoverView: View {
    let onBack: () -> Void

    @State private var selectedIDs: Set<UUID> = Set(CheckoutBag.samples.map(\.id))
    @State private var showsSuccess = false
    @State private var showsCheckoutDone = false

    private let mover = CheckoutMover.sample
    private let bags = CheckoutBag.samples

    private var indexedBags: [(index: Int, bag: CheckoutBag)] {
        bags.enumerated().map { (index: $0.offset, bag: $0.element) }
    }
    private var selectedBags: [(index: Int, bag: CheckoutBag)] {
        indexedBags.filter { selectedIDs.contains($0.bag.id) }
    }
    private var remainingBags: [(index: Int, bag: CheckoutBag)] {
        indexedBags.filter { !selectedIDs.contains($0.bag.id) }
    }

    private func toggle(_ bag: CheckoutBag) {
        if selectedIDs.contains(bag.id) {
            selectedIDs.remove(bag.id)
        } else {
            selectedIDs.insert(bag.id)
        }
    }

    @ViewBuilder
    private func bagGrid(_ items: [(index: Int, bag: CheckoutBag)]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
            ForEach(items, id: \.bag.id) { item in
                CheckoutBagTile(
                    bag: item.bag,
                    isSelected: selectedIDs.contains(item.bag.id),
                    photoIndex: item.index
                ) {
                    toggle(item.bag)
                }
                .checkoutScrollTransition()
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            CheckoutBackground()

            VStack(spacing: 0) {
                CheckoutTopBar(title: "Receive", subtitle: "Mover handoff", onBack: onBack)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        CheckoutReceiveSummary(selected: selectedIDs.count, total: bags.count)
                            .checkoutScrollTransition()

                        CheckoutHandoffQRCard()
                            .checkoutScrollTransition()

                        CheckoutFlightCard()
                            .checkoutScrollTransition()

                        CheckoutMoverCard(mover: mover)
                            .checkoutScrollTransition()

                        SectionHeader(title: "Bags from mover", actionTitle: selectedIDs.count == bags.count ? "Clear" : "Select all") {
                            if selectedIDs.count == bags.count {
                                selectedIDs.removeAll()
                            } else {
                                selectedIDs = Set(bags.map(\.id))
                            }
                        }
                        .checkoutScrollTransition()

                        if !selectedBags.isEmpty {
                            CheckoutBagCountHeader(title: "Selected", count: selectedBags.count, tint: Theme.success)
                            bagGrid(selectedBags)
                        }

                        if !remainingBags.isEmpty {
                            CheckoutBagCountHeader(title: "Remaining", count: remainingBags.count, tint: Theme.brand)
                            bagGrid(remainingBags)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 128)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }

            Button {
                showsCheckoutDone = true
            } label: {
                Text(selectedIDs.isEmpty ? "Select bags to checkout" : "Checkout Bags")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(selectedIDs.isEmpty ? Color.primary.opacity(0.4) : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(selectedIDs.isEmpty ? Theme.muted.opacity(0.28) : Theme.success, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: selectedIDs.isEmpty ? .clear : Theme.success.opacity(0.24), radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
            .disabled(selectedIDs.isEmpty)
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
                CheckoutSuccessToast()
                    .padding(.bottom, 126)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsCheckoutDone) {
            CheckoutSuccessSheet(
                count: selectedIDs.count,
                onDone: {
                    showsCheckoutDone = false
                    onBack()
                }
            )
            .presentationDetents([.height(400)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .presentationCornerRadius(36)
        }
    }
}

private struct CheckoutSuccessSheet: View {
    let count: Int
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            ZStack {
                Circle()
                    .fill(Theme.success.opacity(0.14))
                    .frame(width: 96, height: 96)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 48, weight: .bold))
                    .foregroundStyle(Theme.success)
            }

            Text("Checkout Successful")
                .font(Theme.font(.title2, weight: .black))
                .foregroundStyle(.primary)
                .padding(.top, 20)

            Text("\(count) bag\(count == 1 ? "" : "s") received into custody and the handoff is logged.")
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .padding(.horizontal, 12)

            Spacer(minLength: 0)

            Button(action: onDone) {
                Text("Done")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct CheckoutDispatchDriverView: View {
    let onBack: () -> Void

    @State private var scannedIDs: Set<UUID> = Set(CheckoutBag.dispatchSamples.map(\.id))
    @State private var showsCheckoutToast = false

    private let driver = CheckoutDriver.sample
    private let bags = CheckoutBag.dispatchSamples

    private var scannedBags: [CheckoutBag] {
        bags.filter { scannedIDs.contains($0.id) }
    }

    private var pendingBags: [CheckoutBag] {
        bags.filter { !scannedIDs.contains($0.id) }
    }

    private var canCheckout: Bool {
        scannedIDs.count == bags.count
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            CheckoutBackground()

            VStack(spacing: 0) {
                CheckoutTopBar(title: "Dispatch", subtitle: "Dispatch bags", onBack: onBack)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        CheckoutDispatchSummary(scanned: scannedIDs.count, total: bags.count)
                            .checkoutScrollTransition()

                        CheckoutDriverCard(driver: driver)
                            .checkoutScrollTransition()

                        SectionHeader(title: "Custody bags")
                            .checkoutScrollTransition()

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                            ForEach(Array(bags.enumerated()), id: \.element.id) { index, bag in
                                CheckoutDispatchBagTile(bag: bag, photoIndex: index)
                                    .checkoutScrollTransition()
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 44)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }

            if showsCheckoutToast {
                VStack {
                    Spacer()
                    CheckoutSuccessToast(message: "Luggage checked out to driver")
                        .padding(.bottom, 92)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: showsCheckoutToast)
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CheckoutTopBar<Trailing: View>: View {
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
            HStack(spacing: 14) {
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

private struct CheckoutCommandPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Checkout luggage services")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Receive bags from movers, keep custody accurate, then release them to drivers.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 10)

                Image(systemName: "rectangle.and.hand.point.up.left.fill")
                    .font(.system(size: 23, weight: .bold))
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

private struct CheckoutQuickActions: View {
    let onReceive: () -> Void
    let onDispatch: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            CheckoutActionTile(
                title: "Receive",
                subtitle: "From mover",
                metric: "3 bags",
                icon: "figure.walk.motion",
                tint: Theme.success,
                action: onReceive
            )

            CheckoutActionTile(
                title: "Dispatch",
                subtitle: "To driver",
                metric: "Next step",
                icon: "car.fill",
                tint: Theme.brand,
                action: onDispatch
            )
        }
    }
}

private struct CheckoutActionTile: View {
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

private struct CheckoutRecoveredCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.cyan)
                    .frame(width: 48, height: 48)
                    .background(Theme.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Receive Recovered Bags")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Confirm availability of recovered luggage")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Theme.cyan.opacity(0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Receive recovered bags

private struct CheckoutRecoveredBag: Identifiable {
    let id = UUID()
    let code: String
    let photoIndex: Int
    var confirmedMethod: String?

    static let samples: [CheckoutRecoveredBag] = [
        .init(code: "22121210000", photoIndex: 0, confirmedMethod: nil),
        .init(code: "22121210018", photoIndex: 2, confirmedMethod: nil),
        .init(code: "22121210042", photoIndex: 4, confirmedMethod: nil)
    ]
}

private struct CheckoutRecoveredBagsView: View {
    let onBack: () -> Void

    @State private var bags = CheckoutRecoveredBag.samples
    @State private var confirming: CheckoutRecoveredBag?
    @State private var showsToast = false

    private var confirmedCount: Int { bags.filter { $0.confirmedMethod != nil }.count }
    private var allConfirmed: Bool { confirmedCount == bags.count && !bags.isEmpty }

    var body: some View {
        ZStack(alignment: .bottom) {
            CheckoutBackground()

            VStack(spacing: 0) {
                CheckoutTopBar(title: "Recovered bags", subtitle: "Confirm availability", onBack: onBack) {
                    Text("\(confirmedCount)/\(bags.count)")
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(allConfirmed ? Theme.success : Theme.cyan)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .glassEffect(.regular.interactive(), in: .capsule)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        CheckoutRecoveredSummary(total: bags.count, confirmed: confirmedCount)
                            .checkoutScrollTransition()

                        SectionHeader(title: "Recovered luggage")
                            .checkoutScrollTransition()

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                            ForEach(bags) { bag in
                                CheckoutRecoveredBagCard(bag: bag) {
                                    confirming = bag
                                }
                                .checkoutScrollTransition()
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
                .scrollBounceBehavior(.always)
            }

            Button(action: receive) {
                Text(allConfirmed ? "Receive \(bags.count) bags" : "Confirm all bags to continue")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(allConfirmed ? .white : Color.primary.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(allConfirmed ? Theme.success : Theme.muted.opacity(0.28), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: allConfirmed ? Theme.success.opacity(0.24) : .clear, radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
            .disabled(!allConfirmed)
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
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $confirming) { bag in
            CheckoutAvailabilitySheet(
                onConfirm: { method in
                    confirm(bag, method: method)
                    confirming = nil
                },
                onCancel: { confirming = nil }
            )
            .presentationDetents([.height(396)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .presentationCornerRadius(34)
        }
        .successToast(isPresented: $showsToast, message: "Recovered bags received into custody")
    }

    private func confirm(_ bag: CheckoutRecoveredBag, method: String) {
        guard let index = bags.firstIndex(where: { $0.id == bag.id }) else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            bags[index].confirmedMethod = method
        }
    }

    private func receive() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { showsToast = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { onBack() }
    }
}

private struct CheckoutRecoveredSummary: View {
    let total: Int
    let confirmed: Int

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 58, height: 58)
                .background(Theme.cyan, in: RoundedRectangle(cornerRadius: 19, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text("Receive recovered bags")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("Verify each recovered bag's availability, then move them into custody.")
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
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

private struct CheckoutRecoveredBagCard: View {
    let bag: CheckoutRecoveredBag
    let onConfirm: () -> Void

    private var photo: String { "BagPhoto\((abs(bag.photoIndex) % 5) + 1)" }
    private var isConfirmed: Bool { bag.confirmedMethod != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Color.clear
                .aspectRatio(1.1, contentMode: .fit)
                .overlay {
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                        .saturation(isConfirmed ? 1 : 0.95)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if isConfirmed {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Theme.success)
                            .background(.white, in: Circle())
                            .padding(9)
                    }
                }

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

            if let method = bag.confirmedMethod {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text(method)
                        .font(Theme.font(size: 10, weight: .black))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(Theme.success)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(Theme.success.opacity(0.10), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            } else {
                Button(action: onConfirm) {
                    Text("Confirm availability")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(.white.opacity(isConfirmed ? 0.62 : 0.78), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(isConfirmed ? Theme.success.opacity(0.26) : .white.opacity(0.72), lineWidth: 1)
        )
    }
}

private struct CheckoutAvailabilitySheet: View {
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @State private var selected: String?

    private let methods = [
        "WorldTracer",
        "Airline desk confirmation",
        "Physical transfer",
        "Other"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("How was availability confirmed?")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("Pick how you verified this recovered bag is available.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 8) {
                ForEach(methods, id: \.self) { method in
                    Button {
                        selected = method
                    } label: {
                        Text(method)
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(selected == method ? Theme.brand : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 14)
                            .padding(.horizontal, 16)
                            .background(
                                (selected == method ? Theme.brand.opacity(0.10) : Color(hex: 0xF3F4F7)),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Theme.brand, lineWidth: selected == method ? 1.6 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 12) {
                Button(action: onCancel) {
                    Text("Cancel")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 110)
                        .frame(height: Theme.buttonHeight)
                        .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    if let selected { onConfirm(selected) }
                } label: {
                    Text("Confirm")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(selected == nil ? Color.primary.opacity(0.4) : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(selected == nil ? Theme.muted.opacity(0.28) : Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(selected == nil)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

// MARK: - Bags in custody

private struct CheckoutCustodyBag: Identifiable {
    let id = UUID()
    let code: String
    let photoIndex: Int
    var isDelayed = false
    var reason: String?
    var custodyTime: String

    static let samples: [CheckoutCustodyBag] = [
        .init(code: "22121210000", photoIndex: 0, custodyTime: "Since 02:15 AM"),
        .init(code: "22121210018", photoIndex: 1, custodyTime: "Since 02:40 AM"),
        .init(code: "22121210042", photoIndex: 2, custodyTime: "Since 03:05 AM"),
        .init(code: "22121210067", photoIndex: 3, isDelayed: true, reason: "Bag not arrived", custodyTime: "Expected 04:30 AM")
    ]
}

private struct CheckoutCustodyView: View {
    let onBack: () -> Void

    private let bags = CheckoutCustodyBag.samples
    @State private var selectedBag: CheckoutCustodyBag?
    @State private var requestedIDs: Set<UUID> = []
    @State private var showsRequestToast = false

    private var canRequest: Bool { !requestedIDs.isEmpty }

    var body: some View {
        ZStack(alignment: .bottom) {
            CheckoutBackground()

            VStack(spacing: 0) {
                CheckoutTopBar(title: "Bags in custody", subtitle: "Held luggage", onBack: onBack)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        SectionHeader(title: "Total bags")
                            .checkoutScrollTransition()

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                            ForEach(bags) { bag in
                                CheckoutCustodyTile(bag: bag, isSelected: requestedIDs.contains(bag.id)) {
                                    if bag.isDelayed {
                                        toggle(bag)
                                    } else {
                                        selectedBag = bag
                                    }
                                }
                                .checkoutScrollTransition()
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 104)
                }
                .scrollBounceBehavior(.always)
            }

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    showsRequestToast = true
                    requestedIDs.removeAll()
                }
            } label: {
                Text(canRequest ? "Request Delivery (\(requestedIDs.count))" : "Select bags to request")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(canRequest ? .white : Color.primary.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(canRequest ? Theme.brand : Theme.muted.opacity(0.28), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: canRequest ? Theme.brand.opacity(0.24) : .clear, radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
            .disabled(!canRequest)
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
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .successToast(isPresented: $showsRequestToast, message: "Delivery requested for custody bags")
        .sheet(item: $selectedBag) { bag in
            CheckoutCustodyDetailSheet(code: bag.code, photoIndex: bag.photoIndex)
                .presentationDetents([.height(420)])
                .presentationDragIndicator(.visible)
                .presentationBackground(Color(hex: 0xE8F2FF))
        }
    }

    private func toggle(_ bag: CheckoutCustodyBag) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            if requestedIDs.contains(bag.id) {
                requestedIDs.remove(bag.id)
            } else {
                requestedIDs.insert(bag.id)
            }
        }
    }
}

private struct CheckoutCustodyDetailSheet: View {
    let code: String
    let photoIndex: Int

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
                        Text("In custody")
                            .font(Theme.font(.caption, weight: .black))
                    }
                    .foregroundStyle(Theme.warning)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.92), in: Capsule())
                    .padding(12)
                }

            HStack(spacing: 6) {
                Text("Bag ID")
                    .font(Theme.font(.title3, weight: .bold))
                    .foregroundStyle(Theme.muted)
                Text(code)
                    .font(Theme.font(.title3, weight: .black))
            }
        }
        .padding(24)
    }
}

private struct CheckoutCustodyTile: View {
    let bag: CheckoutCustodyBag
    var isSelected: Bool = false
    let action: () -> Void

    private var photo: String { "BagPhoto\((abs(bag.photoIndex) % 5) + 1)" }
    private var statusTint: Color { bag.isDelayed ? Theme.rejected : Theme.warning }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Color.clear
                    .aspectRatio(1.1, contentMode: .fit)
                    .overlay {
                        Image(photo)
                            .resizable()
                            .scaledToFill()
                            .saturation(bag.isDelayed ? 0.7 : 1)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 5) {
                            Image(systemName: bag.isDelayed ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                                .font(.system(size: 11, weight: .bold))
                            Text(bag.isDelayed ? "Delayed" : "In custody")
                                .font(Theme.font(size: 10, weight: .black))
                        }
                        .foregroundStyle(statusTint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.92), in: Capsule())
                        .padding(9)
                    }
                    .overlay(alignment: .topLeading) {
                        if bag.isDelayed {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(isSelected ? Theme.brand : .white)
                                .background(Circle().fill(isSelected ? .white : .black.opacity(0.2)).padding(2))
                                .padding(9)
                        }
                    }

                // Fixed-height info block keeps every card the same height.
                VStack(alignment: .leading, spacing: 6) {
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

                    HStack(spacing: 5) {
                        Image(systemName: "clock")
                            .font(.system(size: 10, weight: .bold))
                        Text(bag.custodyTime)
                            .font(Theme.font(size: 10, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(Theme.muted)

                    if let reason = bag.reason {
                        Text(reason)
                            .font(Theme.font(size: 10, weight: .black))
                            .foregroundStyle(Theme.rejected)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.rejected.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    Spacer(minLength: 0)
                }
                .frame(height: 78, alignment: .top)
            }
            .padding(13)
            .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isSelected ? Theme.brand : .white.opacity(0.72), lineWidth: isSelected ? 1.8 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct CheckoutUtilityRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let badge: String?
    let tint: Color
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 48, height: 48)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
                }

                Spacer()

                if let badge {
                    Text(badge)
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(.white)
                        .frame(minWidth: 28, minHeight: 26)
                        .background(Theme.brand, in: Capsule())
                }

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

private struct CheckoutReceiveSummary: View {
    let selected: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "hands.sparkles.fill")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Theme.success, in: RoundedRectangle(cornerRadius: 19, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Receive luggage from mover")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Confirm the mover identity, select the bags received, and create a custody audit event.")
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

private struct CheckoutDispatchSummary: View {
    let scanned: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "car.fill")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 19, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("Bags to be handed over")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Scan every custody bag, then release the batch to the assigned driver.")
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

/// Flight details card matching the Check-in receive flight card.
private struct CheckoutFlightCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image("SaudiaLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 22)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Saudi Arabia Airlines")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("BA2490")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                HStack(spacing: 5) {
                    Text("3")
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
                checkoutAirportNode(code: "RUH", time: "21:30", date: "Feb 10", alignment: .leading)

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

                checkoutAirportNode(code: "JED", time: "05:55", date: "Feb 11", alignment: .trailing)
            }
        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.80), lineWidth: 1)
        )
        .shadow(color: Theme.brand.opacity(0.08), radius: 18, x: 0, y: 10)
    }

    private func checkoutAirportNode(code: String, time: String, date: String, alignment: HorizontalAlignment) -> some View {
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

/// Passenger verification card (QR + validity + Verified badge) shown on the
/// mover-handoff screen, matching the Check-in receive passenger card.
private struct CheckoutHandoffQRCard: View {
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
                    Text("HT")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                }
                .frame(width: 54, height: 54)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Passenger")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text("Hina tariq")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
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
                Image("ClaimQR")
                    .resizable()
                    .scaledToFit()
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 132)
                    .padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.brand.opacity(0.10), lineWidth: 1))

                VStack(spacing: 0) {
                    handoffRow(title: "Booking", value: "09727656166")
                    Divider().opacity(0.5)
                    handoffRow(title: "Ticket", value: "065-2447891023")
                    Divider().opacity(0.5)
                    handoffRow(title: "QR validity", value: "Till 12 Apr 2025")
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

    private func handoffRow(title: String, value: String) -> some View {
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
                .minimumScaleFactor(0.7)
        }
        .padding(.vertical, 12)
    }
}

private struct CheckoutMoverCard: View {
    let mover: CheckoutMover

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0x6B4CFF), Theme.brand],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Text(mover.initials)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                }
                .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Mover")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(mover.name)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer()

                Button(action: {}) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 48, height: 48)
                        .background(Theme.brand.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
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

private struct CheckoutDriverCard: View {
    let driver: CheckoutDriver

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Theme.brand, Theme.cyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Text(driver.initials)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                }
                .frame(width: 56, height: 56)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Assigned driver")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(driver.name)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(driver.phone)
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .lineLimit(1)
                }

                Spacer()

                Button(action: {}) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 48, height: 48)
                        .background(Theme.brand.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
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

private struct CheckoutScanProgressCard: View {
    let scanned: Int
    let total: Int

    private var progress: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(scanned) / CGFloat(total)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Scan progress")
                        .font(Theme.font(.headline, weight: .black))
                    Text(scanned == total ? "All bags scanned. Ready to check out." : "Scan \(total - scanned) more before checkout.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                Text("\(scanned)/\(total)")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(scanned == total ? Theme.success : Theme.warning)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background((scanned == total ? Theme.success : Theme.warning).opacity(0.12), in: Capsule())
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.brand, Theme.success], startPoint: .leading, endPoint: .trailing))
                        .frame(width: proxy.size.width * progress)
                }
            }
            .frame(height: 8)
        }
        .padding(18)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct CheckoutAttentionBanner: View {
    let message: String

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16, weight: .bold))
            Text(message)
                .font(Theme.font(.caption, weight: .black))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color(hex: 0x8A5A00))
        .padding(14)
        .background(Color(hex: 0xFFE7A1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CheckoutBagSectionHeader: View {
    let title: String
    let count: Int
    let tint: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(Theme.font(.title3, weight: .black))
            Text("\(count)")
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(.white)
                .frame(minWidth: 26, minHeight: 24)
                .background(tint, in: Capsule())
            Spacer()
        }
    }
}

private struct CheckoutChecklistCard: View {
    private let items = [
        ("Mover identity verified", "person.crop.circle.badge.checkmark"),
        ("Bag count matches handoff", "suitcase.rolling.fill"),
        ("Custody audit will be recorded", "list.clipboard.fill")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Handoff checklist")

            ForEach(items, id: \.0) { item in
                HStack(spacing: 12) {
                    Image(systemName: item.1)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.success)
                        .frame(width: 32, height: 32)
                        .background(Theme.success.opacity(0.12), in: Circle())
                    Text(item.0)
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Theme.success)
                }
            }
        }
        .padding(18)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

/// Scanned-bags panel modeled on the Driver flow's "Intake" section — a single
/// card with a header, count, progress bar, and the bag grid inside.
private struct CheckoutScannedBagsPanel: View {
    let bags: [CheckoutBag]
    let scanned: Int
    let total: Int
    let isScanned: (CheckoutBag) -> Bool
    let photoIndex: (CheckoutBag) -> Int
    let onScan: (CheckoutBag) -> Void

    private var complete: Bool { scanned == total }
    private var tint: Color { complete ? Theme.success : Theme.warning }
    private var progress: Double { total == 0 ? 0 : Double(scanned) / Double(total) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                ForEach(bags) { bag in
                    CheckoutDispatchBagTile(
                        bag: bag,
                        isScanned: isScanned(bag),
                        photoIndex: photoIndex(bag)
                    ) {
                        onScan(bag)
                    }
                    .checkoutScrollTransition()
                }
            }
        }
        .padding(18)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(complete ? Theme.success.opacity(0.28) : .white.opacity(0.72), lineWidth: 1)
        )
    }
}

private enum CheckoutDispatchBagStatus {
    case scanned
    case pending
}

private struct CheckoutDispatchBagTile: View {
    let bag: CheckoutBag
    var isScanned: Bool = true
    var photoIndex: Int = 0
    var onScan: () -> Void = {}

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Color.clear
                .aspectRatio(1.1, contentMode: .fit)
                .overlay {
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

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
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(13)
        .background(.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        )
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct CheckoutDispatchBagRow: View {
    let bag: CheckoutBag
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                CheckoutBagVisual(isSelected: false)
                    .frame(width: 70, height: 70)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Bag ID")
                        .font(Theme.font(size: 10, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(bag.code)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Tap to mark scanned")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.brand)
                }

                Spacer()

                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 42, height: 42)
                    .background(Theme.brand.opacity(0.10), in: Circle())
            }
            .padding(12)
            .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
}

/// Section sub-header with a count chip — matches the Check-in / Mover flows
/// so Selected vs Remaining state reads consistently across the app.
private struct CheckoutBagCountHeader: View {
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

private struct CheckoutBagTile: View {
    let bag: CheckoutBag
    let isSelected: Bool
    var photoIndex: Int = 0
    let action: () -> Void

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                // Clean bag photo — no on-image checkbox.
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
                            Text("Mover")
                                .font(Theme.font(size: 10, weight: .black))
                                .foregroundStyle(Theme.success)
                            Text(bag.code)
                                .font(Theme.font(.subheadline, weight: .black))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }

                        Text(isSelected ? "Receive to custody" : "Not selected")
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

private struct CheckoutBagVisual: View {
    let isSelected: Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Theme.success.opacity(0.16), Theme.brand.opacity(0.10), .white.opacity(0.76)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .bottomLeading) {
                    Image(systemName: "suitcase.rolling.fill")
                        .font(.system(size: 42, weight: .bold))
                        .foregroundStyle(Theme.brand.opacity(0.62))
                        .padding(14)
                }
                .overlay(alignment: .topLeading) {
                    Text("Mover")
                        .font(Theme.font(size: 10, weight: .black))
                        .foregroundStyle(Theme.success)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.78), in: Capsule())
                        .padding(9)
                }

            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(isSelected ? Theme.success : Theme.muted.opacity(0.45))
                .background(.white, in: Circle())
                .padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct CheckoutMetricPill: View {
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct CheckoutInfoChip: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(Theme.font(size: 10, weight: .black))
                .foregroundStyle(Theme.muted)
            Text(value)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

private struct CheckoutSuccessToast: View {
    var message: String = "Mover handoff received"

    var body: some View {
        AppSuccessToast(message: message)
    }
}

private struct CheckoutDriverSuccessSheet: View {
    let onBackToServices: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(Theme.brand.opacity(0.12))
                    .frame(width: 112, height: 112)
                Circle()
                    .fill(Theme.brand)
                    .frame(width: 86, height: 86)
                Image(systemName: "checkmark")
                    .font(.system(size: 42, weight: .black))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 6) {
                Text("Checkout successful")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("All scanned bags were released to the assigned driver and recorded in audit logs.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: onBackToServices) {
                Text("Back to services")
                    .font(Theme.font(.headline, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
    }
}

private struct CheckoutBackground: View {
    var body: some View {
        Theme.canvas.ignoresSafeArea()
    }
}

private struct CheckoutMover: Hashable {
    let name: String
    let batchID: String
    let origin: String
    let arrivalWindow: String

    var initials: String {
        name.split(separator: " ").compactMap(\.first).prefix(2).map(String.init).joined()
    }

    static let sample = CheckoutMover(
        name: "Mohammed Babikir",
        batchID: "MX-240",
        origin: "Arrival Hall",
        arrivalWindow: "Now"
    )
}

private struct CheckoutDriver: Hashable {
    let name: String
    let phone: String
    let vehicle: String
    let route: String
    let eta: String

    var initials: String {
        name.split(separator: " ").compactMap(\.first).prefix(2).map(String.init).joined()
    }

    static let sample = CheckoutDriver(
        name: "Ahmed Yousri",
        phone: "+971 58 627 2193",
        vehicle: "DXB 4218",
        route: "Customer",
        eta: "Now"
    )
}

private struct CheckoutBag: Identifiable, Hashable {
    let id = UUID()
    let code: String

    static let samples: [CheckoutBag] = [
        .init(code: "14184915"),
        .init(code: "14184915"),
        .init(code: "14184915")
    ]

    static let dispatchSamples: [CheckoutBag] = [
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r")
    ]
}

private extension View {
    func checkoutScrollTransition() -> some View {
        scrollTransition { content, phase in
            content
                .opacity(phase.isIdentity ? 1 : 0.78)
                .scaleEffect(phase.isIdentity ? 1 : 0.98)
        }
    }
}

#Preview {
    CheckoutFlowView {}
}

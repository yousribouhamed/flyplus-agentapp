import SwiftUI
import MapKit

struct DriverFlowView: View {
    var onClose: () -> Void

    @State private var path: [DriverRoute] = []
    @State private var collectedBags: [DriverCollectedBag] = []
    @State private var deliveredBagIDs: Set<UUID> = []
    @State private var proof = DriverProofState()
    @State private var isOnline = true
    @State private var queueDecisions: [String: DriverQueueDecision] = [:]
    @State private var reportedAttemptCount = 0
    @State private var showsPickupConsent = false

    private let job: DriverJob
    private let queueJobs = DriverQueueJob.samples

    init(direction: DriverBookingDirection = .doorToAirport, onClose: @escaping () -> Void) {
        self.onClose = onClose
        self.job = DriverJob.sample(for: direction)
    }

    var body: some View {
        NavigationStack(path: $path) {
            DriverDashboardView(
                job: job,
                queueJobs: queueJobs,
                queueDecisions: queueDecisions,
                pickedCount: collectedBags.filter(\.isComplete).count,
                deliveredCount: deliveredBagIDs.count,
                isOnline: $isOnline,
                onClose: onClose,
                onAccept: acceptQueueJob,
                onDecline: declineQueueJob
            )
            .navigationDestination(for: DriverRoute.self) { route in
                switch route {
                case .routeToAirport:
                    DriverTaggingPickupLocationView(
                        job: job,
                        title: "Pickup",
                        subtitle: "Navigate to terminal",
                        onBack: { path.removeLast() },
                        onArrived: { showsPickupConsent = true }
                    )
                case .pickup:
                    DriverPickupView(
                        job: job,
                        collectedBags: $collectedBags,
                        onBack: { path.removeLast() },
                        onContinue: { path.append(.routeToCustomer) }
                    )
                case .routeToCustomer:
                    DriverRouteMapView(
                        job: job,
                        pickedCount: collectedBags.filter(\.isComplete).count,
                        totalCount: max(job.expectedPickupBagCount, collectedBags.filter(\.isComplete).count),
                        onBack: { path.removeLast() },
                        onArrived: { path.append(.dropoff) },
                        onSummary: { path.removeAll() },
                        onAttemptsReported: { reportedAttemptCount = $0 }
                    )
                case .dropoff:
                    DriverDropoffView(
                        job: job,
                        selectedIDs: $deliveredBagIDs,
                        onBack: { path.removeLast() },
                        onProof: { path.append(.proof) },
                        onUnableRegistered: { path.removeAll() },
                        onAttemptsReported: { reportedAttemptCount = $0 }
                    )
                case .proof:
                    DriverProofView(
                        job: job,
                        proof: $proof,
                        onBack: { path.removeLast() },
                        onComplete: { path.append(.complete) }
                    )
                case .complete:
                    DriverCompletionView(job: job, reportedAttemptCount: reportedAttemptCount, onDone: onClose)
                }
            }
        }
        .tint(Theme.brand)
        .sheet(isPresented: $showsPickupConsent) {
            DriverConsentSheet(
                onProceed: {
                    showsPickupConsent = false
                    path.append(.pickup)
                }
            )
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
    }

    private func acceptQueueJob(_ queueJob: DriverQueueJob) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            queueDecisions[queueJob.id] = .accepted
        }

        // Every job is a full pickup + drop-off: start by routing to the terminal.
        path.append(.routeToAirport)
    }

    private func declineQueueJob(_ queueJob: DriverQueueJob) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            queueDecisions[queueJob.id] = .declined
        }
    }
}

struct DriverTaggingFlowView: View {
    var onClose: () -> Void

    @State private var path: [DriverTaggingRoute] = []
    @State private var passportScanned = false
    @State private var totalAllowance = "100"
    @State private var bagWeights = Array(repeating: "", count: DriverJob.sample.bags.count)
    @State private var generatedBagIDs: Set<UUID> = []
    @State private var photographedBagIDs: Set<UUID> = []
    @State private var activeQRBag: DriverBag?
    @State private var activePhotoBag: DriverBag?

    private let job = DriverJob.sample

    private var totalWeight: Double {
        bagWeights.compactMap(Double.init).reduce(0, +)
    }

    private var allowanceValue: Double {
        Double(totalAllowance) ?? 0
    }

    private var isOverweight: Bool {
        allowanceValue > 0 && totalWeight > allowanceValue
    }

    private var allQRCodesGenerated: Bool {
        generatedBagIDs.count == job.bags.count
    }

    private var allPhotosCaptured: Bool {
        photographedBagIDs.count == job.bags.count
    }

    var body: some View {
        NavigationStack(path: $path) {
            DriverTaggingPickupLocationView(job: job, onBack: onClose) {
                path.append(.passportIntro)
            }
            .navigationDestination(for: DriverTaggingRoute.self) { route in
                switch route {
                case .passportIntro:
                    DriverTaggingIntroView(
                        title: "Scan Passport",
                        subtitle: "Verify passenger identity before tagging bags.",
                        symbol: "checkmark.shield.fill",
                        buttonTitle: "Start scanning",
                        buttonIcon: "viewfinder",
                        onBack: { path.removeLast() },
                        onStart: { path.append(.passportScanner) }
                    )
                case .passportScanner:
                    DriverTaggingScannerView(
                        title: "Scan Passport",
                        subtitle: "Place the passport barcode inside the frame.",
                        icon: "qrcode.viewfinder",
                        onBack: { path.removeLast() },
                        onComplete: {
                            passportScanned = true
                            path.append(.passportReview)
                        }
                    )
                case .passportReview:
                    DriverPassportReviewView(
                        isScanned: $passportScanned,
                        onBack: { path.removeLast() },
                        onRescan: { path.append(.passportScanner) },
                        onNext: { path.append(.allowance) }
                    )
                case .allowance:
                    DriverAllowanceView(
                        totalAllowance: $totalAllowance,
                        bagCount: job.bags.count,
                        onBack: { path.removeLast() },
                        onNext: { path.append(.weightIntro) }
                    )
                case .weightIntro:
                    DriverTaggingIntroView(
                        title: "Bags Weight",
                        subtitle: "Weigh each bag one by one and enter the exact weight.",
                        symbol: "scalemass.fill",
                        buttonTitle: "Start weighing",
                        buttonIcon: "suitcase.rolling.fill",
                        onBack: { path.removeLast() },
                        onStart: { path.append(.weights) }
                    )
                case .weights:
                    DriverBagWeightsView(
                        weights: $bagWeights,
                        allowance: allowanceValue,
                        totalWeight: totalWeight,
                        isOverweight: isOverweight,
                        onBack: { path.removeLast() },
                        onNext: { path.append(.qrCodes) }
                    )
                case .qrCodes:
                    DriverGenerateQRCodesView(
                        bags: job.bags,
                        generatedBagIDs: $generatedBagIDs,
                        onBack: { path.removeLast() },
                        onGenerate: { bag in
                            generatedBagIDs.insert(bag.id)
                            activeQRBag = bag
                        },
                        onNext: { path.append(.photoIntro) }
                    )
                case .photoIntro:
                    DriverTaggingIntroView(
                        title: "Upload Pictures",
                        subtitle: "Take a clear picture for each bag with the attached tag.",
                        symbol: "camera.fill",
                        buttonTitle: "Start taking pictures",
                        buttonIcon: "camera.fill",
                        onBack: { path.removeLast() },
                        onStart: { path.append(.photos) }
                    )
                case .photos:
                    DriverTaggingPhotosView(
                        bags: job.bags,
                        photographedBagIDs: $photographedBagIDs,
                        onBack: { path.removeLast() },
                        onPhoto: { activePhotoBag = $0 },
                        onNext: { path.append(.readyForRoute) }
                    )
                case .readyForRoute:
                    DriverTaggingReadyView(
                        job: job,
                        totalWeight: totalWeight,
                        onBack: { path.removeLast() },
                        onContinue: { path.append(.routeMap) }
                    )
                case .routeMap:
                    DriverRouteMapView(
                        job: job,
                        pickedCount: job.bags.count,
                        totalCount: job.bags.count,
                        onBack: { path.removeLast() },
                        onArrived: { path.append(.dropoff) },
                        onSummary: { path.removeAll() }
                    )
                case .dropoff:
                    DriverDropoffView(
                        job: job,
                        selectedIDs: .constant(Set(job.bags.map(\.id))),
                        onBack: { path.removeLast() },
                        onProof: { path.append(.proof) }
                    )
                case .proof:
                    DriverProofView(
                        job: job,
                        proof: .constant(DriverProofState(photo: true, qr: true, signature: true)),
                        onBack: { path.removeLast() },
                        onComplete: { path.append(.complete) }
                    )
                case .complete:
                    DriverCompletionView(job: job, onDone: onClose)
                }
            }
        }
        .tint(Theme.brand)
        .sheet(item: $activeQRBag) { bag in
            DriverGeneratedQRSheet(bag: bag) {
                generatedBagIDs.insert(bag.id)
                activeQRBag = nil
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
        .confirmationDialog("Bag picture", isPresented: Binding(
            get: { activePhotoBag != nil },
            set: { if !$0 { activePhotoBag = nil } }
        ), titleVisibility: .visible) {
            Button(activePhotoBag.map { photographedBagIDs.contains($0.id) } == true ? "Retake picture" : "Take picture") {
                if let activePhotoBag {
                    photographedBagIDs.insert(activePhotoBag.id)
                }
                activePhotoBag = nil
            }

            Button("Choose from library") {
                if let activePhotoBag {
                    photographedBagIDs.insert(activePhotoBag.id)
                }
                activePhotoBag = nil
            }

            if let selectedBag = activePhotoBag, photographedBagIDs.contains(selectedBag.id) {
                Button("Remove picture", role: .destructive) {
                    photographedBagIDs.remove(selectedBag.id)
                    activePhotoBag = nil
                }
            }

            Button("Cancel", role: .cancel) {
                activePhotoBag = nil
            }
        } message: {
            Text("Capture the bag with the printed QR tag clearly attached.")
        }
    }
}

private enum DriverRoute: Hashable {
    case routeToAirport
    case pickup
    case routeToCustomer
    case dropoff
    case proof
    case complete
}

private enum DriverTaggingRoute: Hashable {
    case passportIntro
    case passportScanner
    case passportReview
    case allowance
    case weightIntro
    case weights
    case qrCodes
    case photoIntro
    case photos
    case readyForRoute
    case routeMap
    case dropoff
    case proof
    case complete
}

private struct DriverTaggingPickupLocationView: View {
    let job: DriverJob
    var title = "Pickup Location"
    var subtitle = "Door-to-airport tagging"
    let onBack: () -> Void
    let onArrived: () -> Void

    @State private var isSheetExpanded = true
    @GestureState private var sheetDrag: CGFloat = 0

    private let collapsedSheetOffset: CGFloat = 220

    private var sheetOffset: CGFloat {
        min(max((isSheetExpanded ? 0 : collapsedSheetOffset) + sheetDrag, 0), collapsedSheetOffset)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverMapCard(job: job, isFullScreen: true)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                DriverNavBar(title: title, subtitle: subtitle, onBack: onBack) {
                    DriverGlassMoreButton()
                }

                Spacer(minLength: 0)
            }

            DriverPickupLocationBottomSheet(job: job, onArrived: onArrived)
                .offset(y: sheetOffset)
                .gesture(sheetDragGesture)
                .animation(.spring(response: 0.34, dampingFraction: 0.86), value: isSheetExpanded)
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }

    private var sheetDragGesture: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .updating($sheetDrag) { value, state, _ in
                state = value.translation.height
            }
            .onEnded { value in
                let baseOffset = isSheetExpanded ? CGFloat.zero : collapsedSheetOffset
                let projectedOffset = baseOffset + value.predictedEndTranslation.height
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    isSheetExpanded = projectedOffset < collapsedSheetOffset * 0.55
                }
            }
    }
}

private struct DriverPickupLocationBottomSheet: View {
    let job: DriverJob
    let onArrived: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule()
                .fill(Theme.muted.opacity(0.35))
                .frame(width: 48, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)

            HStack(spacing: 12) {
                DriverDeskAvatar(size: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Airport desk")
                        .font(Theme.font(.caption2, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(job.pickupDeskName)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Button(action: {}) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                        .background(Theme.brand.opacity(0.10), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Call \(job.pickupDeskName)")
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.warning)
                    Text(job.pickupDetailTitle)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                }

                Text(job.pickup.address)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(job.pickupNote)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .background(Theme.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            DriverPrimaryButton(title: "Arrived", icon: "mappin.and.ellipse", action: onArrived)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                .fill(.white)
                .shadow(color: .black.opacity(0.14), radius: 26, x: 0, y: -8)
                // Extend the white far below the content so the map never shows
                // through at the bottom, even while the sheet is dragged.
                .padding(.bottom, -600)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

private struct DriverTaggingStepProgress: View {
    let current: Int
    let total: Int

    private var progress: Double {
        Double(current) / Double(max(total, 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Step \(current) of \(total)")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.brand)
                Spacer()
                Text("\(Int(progress * 100))%")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.muted)
            }

            HStack(spacing: 8) {
                ForEach(0..<total, id: \.self) { index in
                    Capsule()
                        .fill(index < current ? Theme.brand : Theme.brand.opacity(0.14))
                        .frame(height: 8)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
    }
}

private struct DriverTaggingIntroView: View {
    let title: String
    let subtitle: String
    let symbol: String
    let buttonTitle: String
    let buttonIcon: String
    let onBack: () -> Void
    let onStart: () -> Void

    private var stepIndex: Int {
        switch title {
        case "Scan Passport": return 1
        case "Bags Weight": return 3
        case "Upload Pictures": return 5
        default: return 1
        }
    }

    private var usesCompactSteps: Bool {
        title == "Scan Passport" || title == "Bags Weight" || title == "Upload Pictures"
    }

    /// 3D asset that replaces the SF Symbol hero icon for known tagging steps.
    private var heroImageAsset: String? {
        switch symbol {
        case "checkmark.shield.fill": return "PassportShield"
        case "scalemass.fill": return "BagWeightIcon"
        case "camera.fill": return "CameraIcon"
        default: return nil
        }
    }

    private var checklist: [(String, String, String)] {
        switch title {
        case "Scan Passport":
            return [
                ("Open scanner", "Read passport barcode or QR", "viewfinder"),
                ("Verify identity", "Confirm passenger and booking", "person.text.rectangle.fill"),
                ("Continue tagging", "Allowance and bag records unlock", "lock.open.fill")
            ]
        case "Bags Weight":
            return [
                ("Weigh bags", "Enter every bag weight separately", "scalemass.fill"),
                ("Check allowance", "Prevent overweight pickup before tagging", "gauge.with.dots.needle.50percent"),
                ("Continue only when valid", "Next stays disabled if total exceeds allowance", "checkmark.seal.fill")
            ]
        case "Upload Pictures":
            return [
                ("Capture every bag", "Photo must show the QR tag on the bag", "camera.fill"),
                ("Retake when needed", "Each bag can be updated before routing", "arrow.triangle.2.circlepath.camera.fill"),
                ("Release to route", "Airport handoff starts after all evidence is ready", "location.north.fill")
            ]
        default:
            return []
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: title, subtitle: "Door-to-airport", onBack: onBack) {
                    DriverGlassMoreButton()
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverTaggingStepProgress(current: stepIndex, total: 5)

                        VStack(alignment: .leading, spacing: 20) {
                            HStack(alignment: .top, spacing: 16) {
                                Group {
                                    if let asset = heroImageAsset {
                                        Image(asset)
                                            .resizable()
                                            .scaledToFit()
                                    } else {
                                        Image(systemName: symbol)
                                            .font(.system(size: 34, weight: .bold))
                                            .foregroundStyle(Theme.brand)
                                    }
                                }
                                .frame(width: 48, height: 48)

                                VStack(alignment: .leading, spacing: 8) {
                                    Text(title)
                                        .font(Theme.font(.title2, weight: .black))
                                        .foregroundStyle(.primary)
                                    Text(subtitle)
                                        .font(Theme.font(.subheadline, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }

                            if usesCompactSteps {
                                HStack(spacing: 10) {
                                    ForEach(Array(checklist.enumerated()), id: \.offset) { index, item in
                                        DriverTaggingCompactStep(
                                            number: index + 1,
                                            title: item.0,
                                            icon: item.2
                                        )
                                    }
                                }
                            } else {
                                VStack(spacing: 10) {
                                    ForEach(Array(checklist.enumerated()), id: \.offset) { index, item in
                                        DriverTaggingChecklistRow(
                                            number: index + 1,
                                            title: item.0,
                                            subtitle: item.1,
                                            icon: item.2
                                        )
                                    }
                                }
                            }
                        }
                        .padding(20)
                        .background(.white.opacity(0.80), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                        .glassEffect(.regular, in: .rect(cornerRadius: 30))
                        .padding(.horizontal, 20)

                        DriverTaggingWorkSummary()
                            .padding(.horizontal, 20)
                    }
                    .padding(.bottom, 120)
                }
                .scrollBounceBehavior(.always)
            }

            DriverBottomBar {
                DriverPrimaryButton(title: buttonTitle, icon: buttonIcon, action: onStart)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct DriverTaggingScannerView: View {
    let title: String
    let subtitle: String
    let icon: String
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
                        Text(title)
                            .font(Theme.font(.title3, weight: .black))
                            .foregroundStyle(.white)
                        Text("Live passport scanner")
                            .font(Theme.font(.caption, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.68))
                    }

                    Spacer()

                    DriverGlassMoreButton(tint: .white.opacity(0.92))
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
                                HStack(spacing: 18) {
                                    Image(systemName: "person.text.rectangle.fill")
                                        .font(.system(size: 52, weight: .bold))
                                    VStack(alignment: .leading, spacing: 10) {
                                        Capsule().fill(.black).frame(width: 150, height: 16)
                                        Capsule().fill(.black.opacity(0.58)).frame(width: 118, height: 10)
                                        Capsule().fill(.black.opacity(0.42)).frame(width: 164, height: 10)
                                        HStack(spacing: 8) {
                                            ForEach(0..<4, id: \.self) { _ in
                                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                                    .fill(.black.opacity(0.72))
                                                    .frame(width: 34, height: 34)
                                            }
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                                .foregroundStyle(.black)
                                .padding(18)
                            }
                            .padding(.horizontal, 24)

                        Rectangle()
                            .fill(Theme.brand.opacity(0.85))
                            .frame(height: 3)
                            .shadow(color: Theme.brand.opacity(0.8), radius: 10, y: 0)
                            .padding(.horizontal, 38)

                        ScannerCorners()
                            .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .frame(height: 314)
                            .padding(.horizontal, 12)
                    }

                    VStack(spacing: 8) {
                        Label("Camera permission ready", systemImage: icon)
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

            DriverBottomBar {
                DriverPrimaryButton(title: "Capture passport", icon: "viewfinder", action: onComplete)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct DriverPassportReviewView: View {
    @Binding var isScanned: Bool
    let onBack: () -> Void
    let onRescan: () -> Void
    let onNext: () -> Void

    @State private var passenger = "Hina Tariq"
    @State private var passportNumber = "192278507"
    @State private var bookingID = "09727656166"
    @State private var qrValidity = "Till 12 April, 2025"
    @State private var travelClass = "Economy"

    var body: some View {
        DriverTaggingFormScreen(title: "Passport", step: 1, onBack: onBack, bottomTitle: "Next", bottomDisabled: !isScanned, onBottom: onNext) {
            DriverTaggingStepProgress(current: 1, total: 5)

            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    DriverTaggingStateGlyph(isComplete: isScanned, icon: "person.text.rectangle.fill")
                    VStack(alignment: .leading, spacing: 5) {
                        Text(isScanned ? "Passport verified" : "Review passport")
                            .font(Theme.font(.title3, weight: .black))
                            .foregroundStyle(.primary)
                        Text("Use the extracted travel document data for this pickup.")
                            .font(Theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                VStack(spacing: 12) {
                    DriverPassportField(title: "Passenger", value: $passenger)
                    DriverPassportField(title: "Passport number", value: $passportNumber)
                    DriverPassportField(title: "Booking ID", value: $bookingID)
                    DriverPassportField(title: "QR validity", value: $qrValidity)
                    DriverPassportField(title: "Travel class", value: $travelClass)
                }

                HStack(spacing: 12) {
                    Button(action: onRescan) {
                        Text("Rescan")
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(Theme.brand)
                            .frame(maxWidth: .infinity)
                            .frame(height: Theme.buttonHeight)
                            .background(.white.opacity(0.58), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Theme.brand, lineWidth: 1.4)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(18)
            .background(.white.opacity(0.80), in: RoundedRectangle(cornerRadius: 30, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 30))
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .onAppear {
            if !isScanned {
                isScanned = true
            }
        }
    }
}

private struct DriverAllowanceView: View {
    @Binding var totalAllowance: String
    let bagCount: Int
    let onBack: () -> Void
    let onNext: () -> Void

    var body: some View {
        DriverTaggingFormScreen(title: "Total bag allowance", step: 2, onBack: onBack, bottomTitle: "Next", bottomDisabled: totalAllowance.isEmpty, onBottom: onNext) {
            DriverTaggingStepProgress(current: 2, total: 5)

            DriverTaggingPanel(title: "Allowance check", subtitle: "Confirm the ticket allowance before weighing and tagging.") {
                HStack(spacing: 12) {
                    DriverTaggingMetricTile(title: "Bags", value: "\(bagCount)", icon: "suitcase.rolling.fill", color: Theme.brand)
                    DriverTaggingMetricTile(title: "Max each", value: "32 KG", icon: "scalemass.fill", color: Theme.warning)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)

            VStack(alignment: .leading, spacing: 10) {
                Text("Total bags weight")
                    .font(Theme.font(.headline, weight: .black))

                HStack(spacing: 10) {
                    TextField("100", text: $totalAllowance)
                        .keyboardType(.decimalPad)
                        .font(Theme.font(.headline, weight: .semibold))
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: .infinity)

                    Text("KG")
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 42, height: 44)
                        .background(Theme.background.opacity(0.86), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            .padding(18)
            .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
            .padding(.horizontal, 20)
        }
    }
}

private struct DriverBagWeightsView: View {
    @Binding var weights: [String]
    let allowance: Double
    let totalWeight: Double
    let isOverweight: Bool
    let onBack: () -> Void
    let onNext: () -> Void

    private var remainingAllowanceText: String {
        String(format: "%.1f KG", max(allowance - totalWeight, 0))
    }

    private var usedAllowanceText: String {
        String(format: "%.0f%%", min(totalWeight / max(allowance, 1), 1) * 100)
    }

    var body: some View {
        DriverTaggingFormScreen(title: "Bags Weight", step: 3, onBack: onBack, bottomTitle: "Next", bottomDisabled: isOverweight, onBottom: onNext) {
            DriverTaggingStepProgress(current: 3, total: 5)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    Image("BagWeightIcon")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Bags Weight")
                            .font(Theme.font(.title3, weight: .black))
                            .foregroundStyle(.primary)
                        Text("Weigh each bag separately and enter its exact weight in KG.")
                            .font(Theme.font(.subheadline, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                ForEach(weights.indices, id: \.self) { index in
                    DriverWeightInputRow(title: "Bag \(index + 1)", value: $weights[index])
                }
            }
            .padding(16)
            .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 22))
            .padding(.horizontal, 20)
            .padding(.top, 16)

            VStack(spacing: 10) {
                HStack {
                    Text("Total bag weight")
                        .font(Theme.font(.subheadline, weight: .black))
                    Spacer()
                    Text("\(totalWeight, specifier: "%.2f") KG")
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(Theme.brand)
                }

                if isOverweight {
                    Text("The luggage is overweight. Please remove a few items from the bag or adjust the weight to proceed.")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack {
                        Text("Allowance left")
                        Spacer()
                        Text("\(remainingAllowanceText) · \(usedAllowanceText) used")
                    }
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                }
            }
            .padding(16)
            .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 20))
            .padding(.horizontal, 20)
        }
    }
}

private struct DriverGenerateQRCodesView: View {
    let bags: [DriverBag]
    @Binding var generatedBagIDs: Set<UUID>
    let onBack: () -> Void
    let onGenerate: (DriverBag) -> Void
    let onNext: () -> Void

    private var isComplete: Bool { generatedBagIDs.count == bags.count }

    var body: some View {
        DriverTaggingFormScreen(title: "Generate QR Code", step: 4, onBack: onBack, bottomTitle: "Next", bottomDisabled: !isComplete, onBottom: onNext) {
            DriverTaggingStepProgress(current: 4, total: 5)

            DriverTaggingPanel(title: "QR bag tags", subtitle: "Generate a separate QR tag for every bag and print it before photos.", headerImage: "QRCodeIcon") {
                ForEach(Array(bags.enumerated()), id: \.element.id) { index, bag in
                    DriverTaggingBagActionRow(
                        title: "Bag \(index + 1)",
                        subtitle: bag.code,
                        icon: "qrcode",
                        isComplete: generatedBagIDs.contains(bag.id),
                        actionTitle: generatedBagIDs.contains(bag.id) ? "Reprint" : "Generate",
                        action: { onGenerate(bag) }
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
        }
    }
}

private struct DriverTaggingPhotosView: View {
    let bags: [DriverBag]
    @Binding var photographedBagIDs: Set<UUID>
    let onBack: () -> Void
    let onPhoto: (DriverBag) -> Void
    let onNext: () -> Void

    private var isComplete: Bool { photographedBagIDs.count == bags.count }

    var body: some View {
        DriverTaggingFormScreen(title: "Upload Pictures", step: 5, onBack: onBack, bottomTitle: "Next", bottomDisabled: !isComplete, onBottom: onNext) {
            DriverTaggingStepProgress(current: 5, total: 5)

            DriverTaggingPanel(title: "Bag photos", subtitle: "Each picture must show the physical bag and its QR tag together.", headerImage: "CameraIcon") {
                ForEach(Array(bags.enumerated()), id: \.element.id) { index, bag in
                    DriverTaggingBagActionRow(
                        title: "Bag \(index + 1)",
                        subtitle: bag.code,
                        icon: "camera.fill",
                        isComplete: photographedBagIDs.contains(bag.id),
                        actionTitle: photographedBagIDs.contains(bag.id) ? "Retake" : "Photo",
                        showsSubtitle: false,
                        action: { onPhoto(bag) }
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
        }
    }
}

private struct DriverTaggingReadyView: View {
    let job: DriverJob
    let totalWeight: Double
    let onBack: () -> Void
    let onContinue: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()
            VStack(spacing: 0) {
                DriverNavBar(title: "Ready for route", subtitle: "Door-to-airport", onBack: onBack) {
                    DriverCounterPill(value: "\(job.bags.count)/\(job.bags.count)")
                }

                VStack(spacing: 18) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 82, weight: .bold))
                        .foregroundStyle(Theme.success)
                        .padding(.top, 70)

                    Text("Bags tagged and documented")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Passport, allowance, weights, QR tags, and bag photos are ready. Continue to the airport desk route.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)

                    HStack(spacing: 12) {
                        DriverRouteSheetChip(title: "Bags", value: "\(job.bags.count)", icon: "suitcase.rolling.fill", color: Theme.brand)
                        DriverRouteSheetChip(title: "Weight", value: String(format: "%.2f kg", totalWeight), icon: "scalemass.fill", color: Theme.success)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                    Spacer()
                }
            }

            DriverBottomBar {
                DriverPrimaryButton(title: "Navigate to airport desk", icon: "location.north.fill", action: onContinue)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct DriverTaggingFormScreen<Content: View>: View {
    let title: String
    let step: Int
    let onBack: () -> Void
    let bottomTitle: String
    let bottomDisabled: Bool
    let onBottom: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: title, subtitle: "Step \(step) of 5", onBack: onBack) {
                    DriverGlassMoreButton()
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        content
                    }
                    .padding(.bottom, 120)
                }
                .scrollBounceBehavior(.always)
            }

            DriverBottomBar {
                DriverPrimaryButton(title: bottomTitle, isDisabled: bottomDisabled, action: onBottom)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct DriverTaggingPanel<Content: View>: View {
    let title: String
    let subtitle: String
    var headerImage: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 14) {
                if let headerImage {
                    Image(headerImage)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            content
        }
        .padding(18)
        .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct DriverTaggingChecklistRow: View {
    let number: Int
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.brand.opacity(0.10))
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Text("\(number)")
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(Theme.brand)
                .frame(width: 28, height: 28)
                .background(Theme.brand.opacity(0.10), in: Circle())
        }
        .padding(12)
        .background(Theme.background.opacity(0.70), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct DriverTaggingCompactStep: View {
    let number: Int
    let title: String
    let icon: String

    var body: some View {
        VStack(spacing: 9) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 34, height: 34)

                Text("\(number)")
                    .font(Theme.font(size: 9, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 18, height: 18)
                    .background(Theme.brand, in: Circle())
                    .offset(x: 5, y: -5)
            }

            Text(title)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.78)
                .frame(minHeight: 32, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(Theme.background.opacity(0.74), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct DriverTaggingWorkSummary: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Booking context")
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.primary)

            VStack(spacing: 0) {
                DriverUnsuccessfulReceiptRow(title: "Booking", value: "09727656166")
                Divider().opacity(0.5)
                DriverUnsuccessfulReceiptRow(title: "Bags", value: "4")
            }
        }
        .padding(20)
        .background(.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct DriverTaggingMetricTile: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                Text(title)
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.background.opacity(0.78), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct DriverTaggingStateGlyph: View {
    let isComplete: Bool
    let icon: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill((isComplete ? Theme.success : Theme.brand).opacity(0.13))
            Image(systemName: isComplete ? "checkmark.seal.fill" : icon)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(isComplete ? Theme.success : Theme.brand)
        }
        .frame(width: 66, height: 66)
    }
}

private struct DriverPassportField: View {
    let title: String
    @Binding var value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 16)
            // Editable in case the scanner captured the wrong characters.
            TextField("", text: $value)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
                .tint(Theme.brand)
                .autocorrectionDisabled()
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.brand.opacity(0.08))
                .frame(height: 1)
        }
    }
}

private struct DriverWeightInputRow: View {
    let title: String
    @Binding var value: String

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(.primary)

            Spacer()

            HStack(spacing: 8) {
                TextField("Weight", text: $value)
                    .keyboardType(.decimalPad)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .multilineTextAlignment(.trailing)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 92)
                Text("KG")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.vertical, 6)
    }
}

private struct DriverTaggingBagActionRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let isComplete: Bool
    let actionTitle: String
    var showsSubtitle = true
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isComplete ? "checkmark.circle.fill" : icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(isComplete ? Theme.success : Theme.brand)
                .frame(width: 34, height: 34)
                .background((isComplete ? Theme.success : Theme.brand).opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(.primary)

                if showsSubtitle {
                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
            }

            Spacer(minLength: 8)

            Button(action: action) {
                Text(actionTitle)
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.brand)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 84, height: 38)
                    .background(Theme.brand.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 7)
    }
}

private struct DriverWeightDonut: View {
    let total: Double
    let allowance: Double

    private var left: Double {
        max(allowance - total, 0)
    }

    private var progress: Double {
        guard allowance > 0 else { return 0 }
        return min(total / allowance, 1)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.success.opacity(0.22), lineWidth: 28)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.success, style: StrokeStyle(lineWidth: 28, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 4) {
                Image(systemName: "suitcase.rolling.fill")
                    .font(.system(size: 20, weight: .bold))
                Text("\(left, specifier: "%.1f") KG")
                    .font(Theme.font(.title2, weight: .black))
                Text("Left")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 190, height: 190)
        .frame(maxWidth: .infinity)
    }
}

private struct DriverGeneratedQRSheet: View {
    let bag: DriverBag
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Image("ClaimQR")
                .resizable()
                .scaledToFit()
                .frame(width: 210, height: 210)
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.white)
                        .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
                )
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text("Generated QR code")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("Print this QR label and attach it securely to bag \(bag.code).")
                    .font(Theme.font(.subheadline, weight: .bold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
            }

            DriverPrimaryButton(title: "Print QR Code", icon: "printer.fill", action: onDone)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
    }
}

private struct ScannerCorners: Shape {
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

private struct DriverDashboardView: View {
    let job: DriverJob
    let queueJobs: [DriverQueueJob]
    let queueDecisions: [String: DriverQueueDecision]
    let pickedCount: Int
    let deliveredCount: Int
    @Binding var isOnline: Bool
    let onClose: () -> Void
    let onAccept: (DriverQueueJob) -> Void
    let onDecline: (DriverQueueJob) -> Void
    @State private var showsShiftChangeRequest = false
    @State private var showsDriverOptions = false
    @State private var showsBreakSheet = false
    @StateObject private var live = LiveUpdateCenter()

    private var progress: Double {
        Double(job.completedTaskCount) / Double(job.totalTaskCount)
    }

    private var pendingCount: Int {
        queueJobs.filter { queueDecisions[$0.id] == nil }.count
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Driver", subtitle: "Active delivery route", onBack: onClose) {
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            showsDriverOptions.toggle()
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Theme.brand)
                            .frame(width: 44, height: 44)
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Driver options")
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverJobHero(job: job, progress: progress)
                        .driverScrollTransition()

                        // Realtime queue updates (online + on screen only).
                        if let banner = live.pendingBanner {
                            LivePendingBanner(update: banner) { live.dismissPending() }
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        SectionHeader(title: "Job queue")
                            .driverScrollTransition()

                        VStack(spacing: 12) {
                            ForEach(queueJobs) { queueJob in
                                DriverQueueJobCard(
                                    queueJob: queueJob,
                                    decision: queueDecisions[queueJob.id],
                                    onAccept: { onAccept(queueJob) },
                                    onDecline: { onDecline(queueJob) }
                                )
                                .driverScrollTransition()
                            }
                        }
                        .driverScrollTransition()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 44)
                }
                .scrollBounceBehavior(.always)
            }

            if showsDriverOptions {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.9)) {
                            showsDriverOptions = false
                        }
                    }

                DriverShiftOptionsMenu(
                    isOnline: driverOnlineToggleBinding,
                    onTakeBreak: {
                        showsDriverOptions = false
                        showsBreakSheet = true
                    }
                )
                .padding(.top, 94)
                .padding(.trailing, 20)
                .transition(.scale(scale: 0.96, anchor: .topTrailing).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: live.pendingBanner)
        // Realtime queue updates run only while online AND on this screen.
        .onAppear { if isOnline { live.start(scope: .pendingList, role: .driver) } }
        .onDisappear { live.stop() }
        .onChange(of: isOnline) { _, online in
            if online { live.start(scope: .pendingList, role: .driver) }
            else { live.stop(); live.dismissPending() }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsShiftChangeRequest) {
            ShiftChangeRequestSheet {
                showsShiftChangeRequest = false
            }
            .presentationDetents([.height(340)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
        .sheet(isPresented: $showsBreakSheet) {
            DriverBreakSheet()
                .presentationDetents([.height(516)])
                .presentationDragIndicator(.visible)
                .presentationBackground(.white)
                .presentationCornerRadius(34)
        }
    }

    private var driverOnlineToggleBinding: Binding<Bool> {
        Binding(
            get: { isOnline },
            set: { newValue in
                if newValue {
                    isOnline = true
                } else {
                    showsShiftChangeRequest = true
                }
            }
        )
    }
}

/// Liquid-glass dropdown (iOS 26 `.glassEffect`) styled like a context menu,
/// but able to host a real toggle switch — which the system `Menu` cannot.
private struct DriverShiftOptionsMenu: View {
    @Binding var isOnline: Bool
    let onTakeBreak: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Text("Online")
                    .font(Theme.font(.headline, weight: .semibold))
                    .foregroundStyle(.primary)

                Spacer(minLength: 16)

                Toggle("Online", isOn: $isOnline)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(Theme.success)
            }
            .frame(height: 44)

            Button(action: onTakeBreak) {
                Text("Take a break")
                    .font(Theme.font(.headline, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()
                .padding(.vertical, 8)

            VStack(alignment: .leading, spacing: 14) {
                shiftRow("Shift name: Alex")
                shiftRow("Type: Morning")
                shiftRow("Timing: 0:30 PM - 6:00 AM")
                shiftRow("Days-off: Fri, Sun")
            }
            .padding(.bottom, 4)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(width: 288)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26))
        .shadow(color: .black.opacity(0.12), radius: 24, x: 0, y: 14)
    }

    private func shiftRow(_ title: String) -> some View {
        Text(title)
            .font(Theme.font(.subheadline, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Break manager: a driver gets 3 breaks per shift, 30 minutes each. Start a
/// break to run a live countdown; resume driving to bank it and free the next.
private struct DriverBreakSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let totalBreaks = 3
    private let breakLength = 30 * 60 // seconds

    @State private var completed = 0        // finished breaks (0...3)
    @State private var isOnBreak = false
    @State private var remaining = 30 * 60  // seconds left in the running break

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var breaksLeft: Int { totalBreaks - completed }
    private var canStart: Bool { !isOnBreak && breaksLeft > 0 }

    /// Ring fills as the break elapses.
    private var ringProgress: CGFloat {
        guard isOnBreak else { return 0 }
        return 1 - CGFloat(remaining) / CGFloat(breakLength)
    }

    private var timeLabel: String {
        let secs = isOnBreak ? remaining : breakLength
        return String(format: "%02d:%02d", secs / 60, secs % 60)
    }

    /// Minutes of the total 90-min allowance already used (banked + running).
    private var usedMinutes: Int {
        let running = isOnBreak ? (breakLength - remaining) : 0
        return (completed * breakLength + running) / 60
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header

            timerRing
                .frame(maxWidth: .infinity)

            breakSteps

            allowanceBar

            actionButtons
        }
        .padding(.horizontal, 22)
        .padding(.top, 20)
        .padding(.bottom, 16)
        .background(Color.white.ignoresSafeArea())
        .onReceive(ticker) { _ in
            guard isOnBreak else { return }
            if remaining > 1 {
                remaining -= 1
            } else {
                endBreak()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Take a break")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("3 breaks per shift · 30 min each")
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }

            Spacer()

            Text("\(breaksLeft) left")
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(breaksLeft > 0 ? Theme.brand : Theme.muted)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background((breaksLeft > 0 ? Theme.brand : Theme.muted).opacity(0.12), in: Capsule())
        }
    }

    private var timerRing: some View {
        ZStack {
            Circle()
                .stroke(Theme.brand.opacity(0.12), lineWidth: 16)

            Circle()
                .trim(from: 0, to: ringProgress)
                .stroke(
                    LinearGradient(colors: [Theme.brand, Color(hex: 0x5BA0F0)], startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: 16, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: ringProgress)

            VStack(spacing: 2) {
                Text(timeLabel)
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                Text(isOnBreak ? "remaining" : "break length")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(width: 184, height: 184)
        .padding(.vertical, 4)
    }

    private var breakSteps: some View {
        HStack(spacing: 10) {
            ForEach(0..<totalBreaks, id: \.self) { index in
                breakChip(index)
            }
        }
    }

    @ViewBuilder
    private func breakChip(_ index: Int) -> some View {
        let isDone = index < completed
        let isActive = isOnBreak && index == completed

        HStack(spacing: 6) {
            Text("Break \(index + 1)")
                .font(Theme.font(.subheadline, weight: .bold))
            if isDone {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .bold))
            } else if isActive {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 14, weight: .bold))
            }
        }
        .foregroundStyle(isDone || isActive ? .white : .primary)
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .background(
            isActive ? AnyShapeStyle(Theme.brand)
                : isDone ? AnyShapeStyle(Theme.success)
                : AnyShapeStyle(Color(hex: 0xF3F6FB)),
            in: RoundedRectangle(cornerRadius: 15, style: .continuous)
        )
    }

    private var allowanceBar: some View {
        VStack(spacing: 9) {
            HStack {
                Text("Break allowance used")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Text("\(usedMinutes)/90 min")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(.primary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.muted.opacity(0.18))
                    Capsule()
                        .fill(Theme.brand)
                        .frame(width: max(10, geo.size.width * CGFloat(usedMinutes) / 90))
                        .animation(.easeInOut(duration: 0.25), value: usedMinutes)
                }
            }
            .frame(height: 10)
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        if isOnBreak {
            Button(action: endBreak) {
                Text("Resume driving")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        } else {
            Button(action: startBreak) {
                Text(breaksLeft > 0 ? "Start break" : "No breaks left")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(breaksLeft > 0 ? .white : Color.primary.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(
                        breaksLeft > 0 ? Theme.brand : Theme.muted.opacity(0.28),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .disabled(breaksLeft == 0)
        }
    }

    private func startBreak() {
        guard canStart else { return }
        remaining = breakLength
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            isOnBreak = true
        }
    }

    private func endBreak() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            isOnBreak = false
            completed = min(totalBreaks, completed + 1)
            remaining = breakLength
        }
    }
}

private struct DriverPickupView: View {
    let job: DriverJob
    @Binding var collectedBags: [DriverCollectedBag]
    let onBack: () -> Void
    let onContinue: () -> Void

    @State private var scanTarget: DriverBagScanTarget?
    @State private var showsExtraBagsFlow = false
    @State private var showsExtraToast = false
    /// Extra-bag payment is now owned by the bag-quantity reconciliation flow,
    /// which resolves payment in-sheet. This stays for a link left unsettled.
    @State private var pendingPayment: DriverPendingExtraPayment?

    // MARK: Bag quantity reconciliation (booked vs presented)
    @State private var showsQuantityCheck = false
    @State private var quantityVerified = false
    @State private var acceptedExtras = 0
    @State private var notHandedOver = 0
    @State private var quantityMessage = ""
    @State private var showsQuantityToast = false

    /// Extra bags become available once the booking's expected bags are documented.
    private var baseIntakeComplete: Bool {
        collectedBags.filter { $0.isComplete && !$0.isExtra }.count >= job.expectedPickupBagCount
    }

    private var completedCount: Int {
        collectedBags.filter(\.isComplete).count
    }

    private var hasIncompleteBag: Bool {
        collectedBags.contains { !$0.isComplete }
    }

    /// Bags actually expected in the vehicle: booked, minus anything the
    /// passenger never handed over, plus paid-for extras.
    private var requiredBagCount: Int {
        max(0, job.expectedPickupBagCount - notHandedOver) + acceptedExtras
    }

    private var canContinue: Bool {
        quantityVerified
            && completedCount >= requiredBagCount
            && !hasIncompleteBag
            && pendingPayment == nil
    }

    private var statusSubtitle: String {
        if collectedBags.isEmpty {
            return "Scan each assigned bag before leaving the pickup desk."
        }

        if hasIncompleteBag {
            return "Scan the remaining bag records before leaving the pickup desk."
        }

        return "All assigned bags are scanned and ready for the route."
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Pickup", subtitle: job.pickupHandoffSubtitle, onBack: onBack)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverPickupInfoCard(job: job)
                            .driverScrollTransition()

                        DriverBagQuantityCard(
                            bookedCount: job.expectedPickupBagCount,
                            acceptedExtras: acceptedExtras,
                            notHandedOver: notHandedOver,
                            isVerified: quantityVerified,
                            action: { showsQuantityCheck = true }
                        )
                        .driverScrollTransition()

                        DriverCollectedBagsPanel(
                            bags: $collectedBags,
                            expectedCount: requiredBagCount,
                            subtitle: statusSubtitle,
                            tint: canContinue ? Theme.success : Theme.brand,
                            onScan: { bagID in scanTarget = DriverBagScanTarget(bagID: bagID) },
                            onAddBag: addBagAndScan,
                            onAddExtra: { showsExtraBagsFlow = true },
                            showsPhotoActions: false,
                            allowsAddingBags: false
                        )
                        .driverScrollTransition()

                        if let pendingPayment {
                            DriverPendingPaymentCard(payment: pendingPayment) {
                                self.pendingPayment = nil
                                showsExtraToast = true
                            }
                            .driverScrollTransition()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
                .scrollBounceBehavior(.always)
            }

            DriverBottomBar {
                DriverPrimaryButton(
                    title: bottomActionTitle,
                    isDisabled: !canContinue,
                    action: onContinue
                )
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsExtraBagsFlow) {
            DriverExtraBagsFlowSheet(
                pricePerBag: 25,
                onPaid: { count in
                    addExtraBags(count)
                    pendingPayment = nil
                    showsExtraBagsFlow = false
                    showsExtraToast = true
                },
                onPending: { count, amount in
                    addExtraBags(count)
                    pendingPayment = DriverPendingExtraPayment(count: count, amount: amount)
                    showsExtraBagsFlow = false
                },
                onClose: { showsExtraBagsFlow = false }
            )
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .presentationCornerRadius(34)
        }
        .sheet(isPresented: $showsQuantityCheck) {
            DriverBagQuantitySheet(
                bookedCount: job.expectedPickupBagCount,
                onFinish: { result in
                    showsQuantityCheck = false
                    applyQuantityResult(result)
                },
                onClose: { showsQuantityCheck = false }
            )
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .presentationCornerRadius(34)
        }
        .successToast(isPresented: $showsQuantityToast, message: quantityMessage)
        .successToast(isPresented: $showsExtraToast, message: "Extra bags added")
        .sheet(item: $scanTarget) { target in
            DriverBagBarcodeSheet(existingCode: collectedBags.first(where: { $0.id == target.bagID })?.code) { code in
                updateBag(target.bagID) { bag in
                    bag.code = code
                }
                scanTarget = nil
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
        .onAppear {
            seedAssignedBagsIfNeeded()
        }
    }

    private var bottomActionTitle: String {
        if !quantityVerified { return "Verify bag quantity first" }
        if pendingPayment != nil { return "Awaiting extra-bag payment" }
        return canContinue ? "Bags picked up" : "Scan all luggage first"
    }

    /// Applies the reconciliation outcome to the intake list. Paid extras join
    /// the scan list; bags never handed over drop out of it. The booking's own
    /// quantity is never rewritten — this is a delta on top of it.
    private func applyQuantityResult(_ result: BagQtyResult) {
        quantityVerified = true

        if result.acceptedExtras > 0 {
            acceptedExtras += result.acceptedExtras
            addExtraBags(result.acceptedExtras)
        }

        if result.notHandedOver > 0 {
            notHandedOver += result.notHandedOver
            removeUncollectedPlaceholders(result.notHandedOver)
        }

        if !result.message.isEmpty {
            quantityMessage = result.message
            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                showsQuantityToast = true
            }
        }
    }

    /// Drops unscanned booked-bag placeholders for bags that never arrived.
    private func removeUncollectedPlaceholders(_ count: Int) {
        var remaining = count
        while remaining > 0,
              let index = collectedBags.lastIndex(where: { !$0.isComplete && !$0.isExtra }) {
            collectedBags.remove(at: index)
            remaining -= 1
        }
    }

    private func addBagAndScan() {
        let bag = DriverCollectedBag()
        collectedBags.append(bag)
        scanTarget = DriverBagScanTarget(bagID: bag.id)
    }

    private func seedAssignedBagsIfNeeded() {
        guard collectedBags.isEmpty else { return }
        collectedBags = job.bags.prefix(job.expectedPickupBagCount).map { DriverCollectedBag(expectedCode: $0.code) }
    }

    /// Appends paid extra bags. They join the intake as `isExtra` records that
    /// the driver still scans like any other bag.
    private func addExtraBags(_ count: Int) {
        for _ in 0..<max(count, 0) {
            collectedBags.append(DriverCollectedBag(isExtra: true))
        }
    }

    private func updateBag(_ id: UUID, mutate: (inout DriverCollectedBag) -> Void) {
        guard let index = collectedBags.firstIndex(where: { $0.id == id }) else { return }
        mutate(&collectedBags[index])
    }
}

// MARK: - Extra bags (paid add-on once base intake is complete)

private struct DriverAddExtraBagsCard: View {
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 52, height: 52)
                    .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Add extra bags")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Passenger has more bags than booked? Charge and add them here.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(16)
            .background(.white.opacity(0.7), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Theme.brand.opacity(0.16), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct DriverPendingExtraPayment: Hashable {
    let count: Int
    let amount: Int

    var link: String { "https://payment.example.com/pay?bags=\(count)&amount=\(amount)" }
}

/// Shown on the pickup screen while an extra-bag payment is still outstanding.
/// Surfaces the bag count, amount, and the shareable payment link, and lets the
/// driver confirm once the passenger has paid.
private struct DriverPendingPaymentCard: View {
    let payment: DriverPendingExtraPayment
    let onConfirmPaid: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: "clock.badge.exclamationmark.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.warning)
                    .frame(width: 48, height: 48)
                    .background(Theme.warning.opacity(0.16), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Payment pending")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Extra bags are added but not paid yet.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                HStack {
                    Text("Extra bags")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    HStack(spacing: 5) {
                        Text("\(payment.count)")
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(.primary)
                        Image(systemName: "suitcase.rolling.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                }
                .padding(.vertical, 11)
                Divider().opacity(0.5)
                HStack {
                    Text("Amount due")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Text("SAR \(payment.amount)")
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(Theme.brand)
                }
                .padding(.vertical, 11)
            }
            .padding(.horizontal, 14)
            .background(Theme.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            HStack(spacing: 12) {
                Image(systemName: "link")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.brand)
                Text(payment.link)
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.brand)
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.brand.opacity(0.18), lineWidth: 1))

            Button(action: onConfirmPaid) {
                Text("Pay Now")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.warning.opacity(0.3), lineWidth: 1)
        )
    }
}

/// Three-step extra-bags add-on: pre-check warning → configure bags/weights →
/// payment link. Steps are managed internally to avoid sheet re-presentation.
private struct DriverExtraBagsFlowSheet: View {
    let pricePerBag: Int
    /// Passenger paid immediately (count).
    let onPaid: (Int) -> Void
    /// Link shared, payment still pending (count, amount).
    let onPending: (Int, Int) -> Void
    let onClose: () -> Void

    private enum Step { case checklist, configure, payment }

    @State private var step: Step = .checklist
    @State private var count = 1
    @State private var weights: [String] = [""]

    private var total: Int { count * pricePerBag }

    /// Sheet height tuned to each step's content so there's no empty space below.
    private var detentHeight: CGFloat {
        switch step {
        case .checklist: 524
        case .configure: 426 + CGFloat(count) * 52
        case .payment: 452
        }
    }

    var body: some View {
        Group {
            switch step {
            case .checklist: checklist
            case .configure: configure
            case .payment: payment
            }
        }
        .presentationDetents([.height(detentHeight)])
        .animation(.smooth(duration: 0.25), value: step)
    }

    // Shared step-progress header

    private func stepHeader(_ index: Int, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(i <= index ? Theme.brand : Theme.brand.opacity(0.14))
                        .frame(height: 5)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Step \(index + 1) of 3")
                    .font(Theme.font(.caption2, weight: .black))
                    .foregroundStyle(Theme.brand)
                Text(title)
                    .font(Theme.font(.title2, weight: .black))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Step 1 — pre-add checklist

    private var checklist: some View {
        VStack(alignment: .leading, spacing: 20) {
            stepHeader(0, title: "Quick checks first", subtitle: "Confirm the airline allowance before charging extra bags.")

            VStack(spacing: 10) {
                checkRow(icon: "ticket.fill", title: "Ticket allowance", detail: "Check the passenger's baggage allowance")
                checkRow(icon: "airplane", title: "Airline policy", detail: "Confirm the airline permits extra bags")
                checkRow(icon: "scalemass.fill", title: "Weigh each bag", detail: "Weigh the bag(s) before proceeding")
            }

            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.warning)
                Text("Charges follow the airline's excess-baggage rules.")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                secondaryButton("Cancel", action: onClose)
                primaryButton("Proceed") { step = .configure }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func checkRow(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 44, height: 44)
                .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.success)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.black.opacity(0.05), lineWidth: 1))
    }

    // MARK: Step 2 — configure count + weights

    private var configure: some View {
        VStack(alignment: .leading, spacing: 22) {
            stepHeader(1, title: "How many bags?", subtitle: "Set the count and weight of each extra bag.")

            // Compact count stepper
            HStack(spacing: 14) {
                Text("Number of extra bags")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)

                Spacer(minLength: 8)

                HStack(spacing: 14) {
                    stepperButton(icon: "minus") {
                        if count > 1 { count -= 1; resizeWeights() }
                    }
                    .disabled(count <= 1)
                    .opacity(count <= 1 ? 0.4 : 1)

                    Text("\(count)")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                        .frame(minWidth: 22)
                        .contentTransition(.numericText())

                    stepperButton(icon: "plus") {
                        if count < 9 { count += 1; resizeWeights() }
                    }
                }
                .padding(6)
                .background(Color(hex: 0xF3F4F7), in: Capsule())
            }

            // Per-bag weights — design-system weight rows (no bag icon)
            VStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { index in
                    DriverWeightInputRow(title: "Bag \(index + 1)", value: binding(for: index))
                    if index < count - 1 {
                        Divider().opacity(0.5)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .background(.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(.black.opacity(0.05), lineWidth: 1))

            // Price breakdown
            VStack(spacing: 0) {
                HStack {
                    Text("\(count) × SAR \(pricePerBag)")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Text("SAR \(total)")
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                }
                .padding(.vertical, 11)
                Divider().opacity(0.5)
                HStack {
                    Text("Total")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("SAR \(total)")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(Theme.brand)
                }
                .padding(.vertical, 11)
            }
            .padding(.horizontal, 16)
            .background(Theme.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                secondaryButton("Back", action: { step = .checklist })
                primaryButton("Generate Link") { step = .payment }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func stepperButton(icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(Theme.brand)
                .frame(width: 36, height: 36)
                .background(.white, in: Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Step 3 — payment link

    private var payment: some View {
        VStack(alignment: .leading, spacing: 20) {
            stepHeader(2, title: "Payment link ready", subtitle: "Share it with the passenger to complete payment.")

            // Amount + bags
            VStack(spacing: 0) {
                HStack {
                    Text("Extra bags")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Text("\(count) bag\(count == 1 ? "" : "s")")
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                }
                .padding(.vertical, 12)
                Divider().opacity(0.5)
                HStack {
                    Text("Amount due")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Text("SAR \(total)")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(Theme.brand)
                }
                .padding(.vertical, 12)
            }
            .padding(.horizontal, 16)
            .background(.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.black.opacity(0.05), lineWidth: 1))

            // Payment link field (matches input style)
            VStack(alignment: .leading, spacing: 8) {
                Text("Payment link")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                HStack(spacing: 10) {
                    Text("payment.example.com/pay?b=\(count)")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.brand)
                }
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(Color(hex: 0xF3F4F7), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Text("Pickup stays locked until the passenger pays.")
                .font(Theme.font(.caption, weight: .semibold))
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            HStack(spacing: 12) {
                secondaryButton("Share") { onPending(count, total) }
                primaryButton("Pay Now") { onPaid(count) }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    // Shared buttons

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
        }
        .buttonStyle(.plain)
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.font(.headline, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 116)
                .frame(height: Theme.buttonHeight)
                .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: Helpers

    private func resizeWeights() {
        if weights.count < count {
            weights.append(contentsOf: Array(repeating: "", count: count - weights.count))
        } else if weights.count > count {
            weights.removeLast(weights.count - count)
        }
    }

    private func binding(for index: Int) -> Binding<String> {
        Binding(
            get: { index < weights.count ? weights[index] : "" },
            set: { newValue in
                if index < weights.count { weights[index] = newValue }
            }
        )
    }
}

// MARK: - Claim QR (shown to the check-out desk at the airport)

private struct DriverClaimQRCard: View {
    let onShow: () -> Void

    var body: some View {
        Button(action: onShow) {
            HStack(spacing: 14) {
                Image(systemName: "qrcode")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 52, height: 52)
                    .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Show claim QR code")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Present this to the check-out desk to receive the luggage.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.76), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct DriverClaimQRSheet: View {
    let job: DriverJob

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text("Claim QR code")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("Show this to the check-out desk representative.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }

            Image("ClaimQR")
                .resizable()
                .scaledToFit()
                .frame(width: 210, height: 210)
                .padding(14)
                .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Theme.brand.opacity(0.12), lineWidth: 1)
                )

            VStack(spacing: 0) {
                DriverClaimQRRow(label: "Passenger", value: job.customerName)
                Divider().opacity(0.5)
                DriverClaimQRRow(label: "Booking", value: job.pnr)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(.white)
    }
}

private struct DriverClaimQRRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 12)
            Text(value)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 13)
    }
}

private struct DriverRouteMapView: View {
    let job: DriverJob
    let pickedCount: Int
    let totalCount: Int
    let onBack: () -> Void
    let onArrived: () -> Void
    let onSummary: () -> Void
    var onAttemptsReported: (Int) -> Void = { _ in }

    @State private var isSheetExpanded = false
    @State private var showsTaskSummary = false
    @GestureState private var sheetDrag: CGFloat = 0
    @StateObject private var live = LiveUpdateCenter()

    private let collapsedSheetOffset: CGFloat = 220

    private var sheetOffset: CGFloat {
        min(max((isSheetExpanded ? 0 : collapsedSheetOffset) + sheetDrag, 0), collapsedSheetOffset)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverMapCard(job: job, isFullScreen: true)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                DriverNavBar(title: "Route", subtitle: "To \(job.dropoffRecipientLabel.lowercased())", onBack: onBack) {
                    Button {
                        showsTaskSummary = true
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Theme.brand)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                }

                Spacer(minLength: 0)
            }

            DriverRouteBottomSheet(
                job: job,
                onArrived: onArrived,
                onUnableRegistered: onSummary,
                onAttemptsReported: onAttemptsReported
            )
            .offset(y: sheetOffset)
            .gesture(routeSheetDrag)
            .animation(.spring(response: 0.34, dampingFraction: 0.86), value: isSheetExpanded)
        }
        .onAppear { live.start(scope: .activeTask, role: .driver) }
        .onDisappear { live.stop() }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsTaskSummary) {
            DriverRouteTaskSummarySheet(
                job: job,
                pickedCount: pickedCount,
                totalCount: totalCount
            )
            .presentationDetents([.height(320), .medium])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
        .sheet(item: $live.activeAlert) { alert in
            LiveActiveAlertModal(
                update: alert,
                onPrimary: {
                    live.acknowledgeActive()
                    if alert.isTerminal { onSummary() }
                },
                onDismiss: { live.acknowledgeActive() }
            )
            .presentationDetents([.height(alert.isTerminal ? 290 : 310)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .presentationCornerRadius(30)
            .interactiveDismissDisabled(alert.isTerminal)
        }
    }

    private var routeSheetDrag: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .updating($sheetDrag) { value, state, _ in
                state = value.translation.height
            }
            .onEnded { value in
                let baseOffset = isSheetExpanded ? CGFloat.zero : collapsedSheetOffset
                let projectedOffset = baseOffset + value.predictedEndTranslation.height
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    isSheetExpanded = projectedOffset < collapsedSheetOffset * 0.55
                }
            }
    }
}

private struct DriverDropoffView: View {
    let job: DriverJob
    @Binding var selectedIDs: Set<UUID>
    let onBack: () -> Void
    let onProof: () -> Void
    var onUnableRegistered: () -> Void = {}
    var onAttemptsReported: (Int) -> Void = { _ in }

    @State private var showUnableDeliveryFlow = false

    private var readyForProof: Bool {
        selectedIDs.count == job.bags.count
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Drop-off", subtitle: job.dropoffHandoffSubtitle, onBack: onBack) {
                    DriverCounterPill(value: "\(selectedIDs.count)/\(job.bags.count)")
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverCustomerCard(job: job)
                            .driverScrollTransition()

                        DriverDropoffIntakePanel(job: job, selectedIDs: $selectedIDs)
                            .driverScrollTransition()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 24)
                }
                .scrollBounceBehavior(.always)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showUnableDeliveryFlow) {
            DriverUnableDeliveryFlowView(
                job: job,
                onResumeDelivery: { reportedCount in
                    showUnableDeliveryFlow = false
                    onAttemptsReported(reportedCount)
                },
                onRegistered: {
                    showUnableDeliveryFlow = false
                    onUnableRegistered()
                }
            )
        }
    }
}

private struct DriverUnableDeliveryFlowView: View {
    let job: DriverJob
    /// Called when the driver resumes the delivery. Carries the number of
    /// contact attempts already logged so the job summary can flag them.
    let onResumeDelivery: (Int) -> Void
    let onRegistered: () -> Void

    @State private var path: [DriverUnableDeliveryRoute] = []
    @State private var selectedReason: DriverUnableReason = .recipientUnreachable
    @State private var method: DriverContactMethod = .call
    @State private var notes = ""
    @State private var proofUploaded = false
    @State private var attempts: [DriverUnableAttempt] = []
    @State private var secondAttemptUnlockDate: Date?

    private func resume() {
        onResumeDelivery(attempts.count)
    }

    var body: some View {
        NavigationStack(path: $path) {
            DriverUnableReasonView(
                job: job,
                selectedReason: $selectedReason,
                notes: $notes,
                onResumeDelivery: resume,
                onNext: { path.append(.contact(attempt: 1)) }
            )
            .navigationDestination(for: DriverUnableDeliveryRoute.self) { route in
                switch route {
                case .contact(let attempt):
                    DriverUnableContactView(
                        job: job,
                        attempt: attempt,
                        cooldownEndDate: attempt == 2 ? secondAttemptUnlockDate : nil,
                        onBack: { path.removeLast() },
                        onResumeDelivery: resume
                    ) { selectedMethod in
                        method = selectedMethod
                        path.append(.log(attempt: attempt))
                    }
                case .log(let attempt):
                    DriverUnableLogView(
                        job: job,
                        attempt: attempt,
                        selectedReason: $selectedReason,
                        method: $method,
                        notes: $notes,
                        proofUploaded: $proofUploaded,
                        onBack: { path.removeLast() },
                        onResumeDelivery: resume
                    ) {
                        saveAttempt(attempt)
                    }
                case .registered:
                    DriverUnableRegisteredView(
                        job: job,
                        reason: selectedReason,
                        attempts: attempts,
                        onBackToSummary: onRegistered
                    )
                }
            }
        }
        .tint(Theme.brand)
    }

    private func saveAttempt(_ attempt: Int) {
        let loggedAttempt = DriverUnableAttempt(
            number: attempt,
            method: method,
            reason: selectedReason,
            notes: notes,
            hasProof: proofUploaded
        )

        if let index = attempts.firstIndex(where: { $0.number == attempt }) {
            attempts[index] = loggedAttempt
        } else {
            attempts.append(loggedAttempt)
        }

        if attempt < 2 {
            secondAttemptUnlockDate = Date().addingTimeInterval(5 * 60)
            path.append(.contact(attempt: attempt + 1))
        } else {
            path.append(.registered)
        }
    }
}

private enum DriverUnableDeliveryRoute: Hashable {
    case contact(attempt: Int)
    case log(attempt: Int)
    case registered
}

private enum DriverUnableReason: String, CaseIterable, Hashable, Identifiable {
    case recipientUnreachable
    case rescheduleRequested
    case deliveryRefused
    case incorrectAddress
    case accessIssue
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recipientUnreachable: "Recipient unreachable"
        case .rescheduleRequested: "Reschedule requested"
        case .deliveryRefused: "Delivery refused"
        case .incorrectAddress: "Incorrect address"
        case .accessIssue: "Security / access issue"
        case .other: "Other"
        }
    }

    var subtitle: String {
        switch self {
        case .recipientUnreachable: "Try contacting the receiver before continuing."
        case .rescheduleRequested: "Record the new request so operations can follow up."
        case .deliveryRefused: "Use when the receiver declines the handoff."
        case .incorrectAddress: "Verify the location and add supporting notes."
        case .accessIssue: "Add proof for gate, building, or security restrictions."
        case .other: "Add a short note for operations review."
        }
    }

}

private enum DriverContactMethod: String, CaseIterable, Hashable, Identifiable {
    case call
    case whatsapp

    var id: String { rawValue }

    var title: String {
        switch self {
        case .call: "Call"
        case .whatsapp: "WhatsApp"
        }
    }

    var detail: String {
        switch self {
        case .call: "+966 55 421 8870"
        case .whatsapp: "Open chat"
        }
    }

    var icon: String {
        switch self {
        case .call: "phone.fill"
        case .whatsapp: "bubble.left.and.bubble.right.fill"
        }
    }
}

private struct DriverUnableAttempt: Hashable {
    let number: Int
    let method: DriverContactMethod
    let reason: DriverUnableReason
    let notes: String
    let hasProof: Bool
}

private enum DriverTimeFormatter {
    static func minutesSeconds(_ seconds: Int) -> String {
        let clampedSeconds = max(seconds, 0)
        return String(format: "%02d:%02d", clampedSeconds / 60, clampedSeconds % 60)
    }
}

private struct DriverUnableReasonView: View {
    let job: DriverJob
    @Binding var selectedReason: DriverUnableReason
    @Binding var notes: String
    let onResumeDelivery: () -> Void
    let onNext: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Unable to deliver", subtitle: "Drop-off exception", onBack: onResumeDelivery) {
                    DriverResumeButton(action: onResumeDelivery)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverClaimProgress(currentStep: 1, totalSteps: 3)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Why could not the drop-off be completed?")
                                .font(Theme.font(.title2, weight: .black))
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Choose the closest reason. You can resume the delivery any time if the receiver responds.")
                                .font(Theme.font(.subheadline, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 4)

                        VStack(spacing: 10) {
                            ForEach(DriverUnableReason.allCases) { reason in
                                DriverUnableReasonCard(
                                    reason: reason,
                                    isSelected: selectedReason == reason
                                ) {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                        selectedReason = reason
                                    }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Additional details")
                                .font(Theme.font(.caption, weight: .black))
                                .foregroundStyle(.primary)

                            TextEditor(text: $notes)
                                .font(Theme.font(.subheadline, weight: .semibold))
                                .foregroundStyle(.primary)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 112)
                                .padding(12)
                                .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                .overlay(alignment: .topLeading) {
                                    if notes.isEmpty {
                                        Text("Add details for operations...")
                                            .font(Theme.font(.subheadline, weight: .semibold))
                                            .foregroundStyle(Theme.muted)
                                            .padding(.horizontal, 18)
                                            .padding(.vertical, 20)
                                            .allowsHitTesting(false)
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
            }

            DriverBottomBar {
                DriverPrimaryButton(title: "Contact receiver", icon: "", action: onNext)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct DriverUnableReasonCard: View {
    let reason: DriverUnableReason
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(reason.title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(isSelected ? Theme.brand : .primary)
                    Text(reason.subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 16, weight: .black))
                        .foregroundStyle(Theme.brand)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(isSelected ? Theme.brand.opacity(0.08) : .white.opacity(0.74), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? Theme.brand.opacity(0.75) : Theme.muted.opacity(0.16), lineWidth: isSelected ? 1.5 : 1)
            )
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }
}

private struct DriverUnableContactView: View {
    let job: DriverJob
    let attempt: Int
    let cooldownEndDate: Date?
    let onBack: () -> Void
    let onResumeDelivery: () -> Void
    let onLog: (DriverContactMethod) -> Void

    @State private var now = Date()

    private var remainingCooldownSeconds: Int {
        guard let cooldownEndDate else { return 0 }
        return max(0, Int(ceil(cooldownEndDate.timeIntervalSince(now))))
    }

    private var canLogAttempt: Bool {
        attempt == 1 || remainingCooldownSeconds == 0
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Contact receiver", subtitle: "Attempt \(attempt) of 2", onBack: onBack) {
                    DriverResumeButton(action: onResumeDelivery)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverClaimProgress(currentStep: 2, totalSteps: 3)

                        DriverAttemptStatusCard(attempt: attempt, remainingCooldownSeconds: remainingCooldownSeconds)

                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 14) {
                                DriverDropoffRecipientAvatar(job: job, size: 62)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(job.dropoffRecipientLabel)
                                        .font(Theme.font(.caption, weight: .black))
                                        .foregroundStyle(Theme.muted)
                                    Text(job.dropoffRecipientName)
                                        .font(Theme.font(.title3, weight: .black))
                                        .foregroundStyle(.primary)
                                    Text("+966 55 421 8870")
                                        .font(Theme.font(.caption, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Button {
                                    logAttempt(.call)
                                } label: {
                                    Image(systemName: "phone.fill")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(Theme.brand)
                                        .frame(width: 50, height: 50)
                                        .background(Theme.brand.opacity(0.12), in: Circle())
                                }
                                .buttonStyle(.plain)
                                .disabled(!canLogAttempt)
                                .opacity(canLogAttempt ? 1 : 0.42)
                            }

                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(Theme.brand)
                                    .frame(width: 36, height: 36)
                                    .background(Theme.brand.opacity(0.12), in: Circle())

                                Text(job.dropoffDetailAddress)
                                    .font(Theme.font(.subheadline, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            VStack(spacing: 10) {
                                DriverContactMethodRow(method: .call) {
                                    logAttempt(.call)
                                }
                                .disabled(!canLogAttempt)
                                .opacity(canLogAttempt ? 1 : 0.42)

                                DriverContactMethodRow(method: .whatsapp) {
                                    logAttempt(.whatsapp)
                                }
                                .disabled(!canLogAttempt)
                                .opacity(canLogAttempt ? 1 : 0.42)
                            }
                        }
                        .padding(18)
                        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .glassEffect(.regular, in: .rect(cornerRadius: 28))
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
            }

            DriverBottomBar {
                DriverPrimaryButton(
                    title: canLogAttempt ? "Log contact attempt" : "Wait \(DriverTimeFormatter.minutesSeconds(remainingCooldownSeconds))",
                    icon: "square.and.pencil",
                    isDisabled: !canLogAttempt,
                    action: { logAttempt(.call) }
                )
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { date in
            guard cooldownEndDate != nil else { return }
            now = date
        }
    }

    private func logAttempt(_ method: DriverContactMethod) {
        guard canLogAttempt else { return }
        onLog(method)
    }
}

private struct DriverAttemptStatusCard: View {
    let attempt: Int
    let remainingCooldownSeconds: Int

    /// Total mandatory wait before the second attempt unlocks.
    static let cooldownTotalSeconds = 5 * 60

    private var isWaitingForSecondAttempt: Bool {
        attempt == 2 && remainingCooldownSeconds > 0
    }

    var body: some View {
        if isWaitingForSecondAttempt {
            countdownCard
        } else {
            infoCard
        }
    }

    // MARK: Countdown (second attempt locked)

    private var progress: CGFloat {
        let total = CGFloat(Self.cooldownTotalSeconds)
        guard total > 0 else { return 0 }
        return min(max(CGFloat(Self.cooldownTotalSeconds - remainingCooldownSeconds) / total, 0), 1)
    }

    private var countdownCard: some View {
        HStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(Theme.brand.opacity(0.12), lineWidth: 8)

                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        LinearGradient(colors: [Theme.brand, Theme.cyan], startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.9), value: progress)

                Text(DriverTimeFormatter.minutesSeconds(remainingCooldownSeconds))
                    .font(Theme.font(size: 19, weight: .black))
                    .foregroundStyle(.primary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .frame(width: 84, height: 84)

            VStack(alignment: .leading, spacing: 4) {
                Text("Second attempt locked")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                Text("Unlocks when the timer ends.")
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Theme.brand.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.05), radius: 16, x: 0, y: 8)
    }

    // MARK: Info (attempt 1, or second attempt unlocked)

    private var isUnlockedSecondAttempt: Bool {
        attempt == 2 && remainingCooldownSeconds == 0
    }

    private var infoCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isUnlockedSecondAttempt ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(isUnlockedSecondAttempt ? Theme.success : Theme.warning)
                .frame(width: 42, height: 42)
                .background((isUnlockedSecondAttempt ? Theme.success : Theme.warning).opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(attempt == 1 ? "First contact attempt" : "Second contact attempt")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                Text(statusText)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Text("\(attempt)/2")
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(hex: 0x1F2937), in: Capsule())
        }
        .padding(16)
        .background((isUnlockedSecondAttempt ? Theme.success : Theme.warning).opacity(0.10), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var statusText: String {
        if attempt == 1 {
            return "Try one channel now. If nobody responds, log it and complete the second attempt."
        }

        return "The wait is over. Log the last required attempt before registering the delivery as unsuccessful."
    }
}

private struct DriverContactMethodRow: View {
    let method: DriverContactMethod
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: method.icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(method == .call ? Theme.success : .primary)
                    .frame(width: 52, height: 52)
                    .background((method == .call ? Theme.success : Theme.muted).opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(method.title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text(method.detail)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(14)
            .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Theme.muted.opacity(0.14), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct DriverUnableLogView: View {
    let job: DriverJob
    let attempt: Int
    @Binding var selectedReason: DriverUnableReason
    @Binding var method: DriverContactMethod
    @Binding var notes: String
    @Binding var proofUploaded: Bool
    let onBack: () -> Void
    let onResumeDelivery: () -> Void
    let onSave: () -> Void

    @State private var showProofOptions = false

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Log attempt", subtitle: "Attempt \(attempt) of 2", onBack: onBack) {
                    DriverResumeButton(action: onResumeDelivery)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverClaimProgress(currentStep: 3, totalSteps: 3)

                        VStack(alignment: .leading, spacing: 18) {
                            Text("Method")
                                .font(Theme.font(.caption, weight: .black))
                                .foregroundStyle(.primary)

                            HStack(spacing: 12) {
                                ForEach(DriverContactMethod.allCases) { contactMethod in
                                    DriverMethodSelector(method: contactMethod, isSelected: method == contactMethod) {
                                        method = contactMethod
                                    }
                                }
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Failure reason")
                                    .font(Theme.font(.caption, weight: .black))
                                    .foregroundStyle(.primary)

                                Menu {
                                    ForEach(DriverUnableReason.allCases) { reason in
                                        Button(reason.title) {
                                            selectedReason = reason
                                        }
                                    }
                                } label: {
                                    HStack {
                                        Text(selectedReason.title)
                                            .font(Theme.font(.headline, weight: .semibold))
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Image(systemName: "chevron.down")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(.primary)
                                    }
                                    .padding(16)
                                    .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .stroke(Theme.muted.opacity(0.16), lineWidth: 1)
                                    )
                                }
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Notes")
                                    .font(Theme.font(.caption, weight: .black))
                                    .foregroundStyle(.primary)

                                TextEditor(text: $notes)
                                    .font(Theme.font(.subheadline, weight: .semibold))
                                    .scrollContentBackground(.hidden)
                                    .frame(minHeight: 120)
                                    .padding(12)
                                    .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(alignment: .topLeading) {
                                        if notes.isEmpty {
                                            Text("Add any extra context")
                                                .font(Theme.font(.subheadline, weight: .semibold))
                                                .foregroundStyle(Theme.muted)
                                                .padding(.horizontal, 18)
                                                .padding(.vertical, 20)
                                                .allowsHitTesting(false)
                                        }
                                    }
                            }

                            VStack(alignment: .leading, spacing: 8) {
                                Text("Proof upload")
                                    .font(Theme.font(.caption, weight: .black))
                                    .foregroundStyle(.primary)

                                Button {
                                    showProofOptions = true
                                } label: {
                                    VStack(spacing: 10) {
                                        Image(systemName: proofUploaded ? "checkmark.circle.fill" : "camera.fill")
                                            .font(.system(size: 26, weight: .bold))
                                            .foregroundStyle(proofUploaded ? Theme.success : Theme.brand)
                                        Text(proofUploaded ? "Proof attached" : "Upload screenshot or photo")
                                            .font(Theme.font(.subheadline, weight: .black))
                                            .foregroundStyle(proofUploaded ? Theme.success : Theme.brand)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 132)
                                    .background(.white.opacity(0.62), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .stroke(
                                                proofUploaded ? Theme.success.opacity(0.46) : Theme.brand.opacity(0.30),
                                                style: StrokeStyle(lineWidth: 1.5, dash: proofUploaded ? [] : [6, 5])
                                            )
                                    )
                                }
                                .buttonStyle(.plain)

                                Text("Add a closed door, access restriction, or call screenshot if available.")
                                    .font(Theme.font(.caption, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(18)
                        .background(.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .glassEffect(.regular, in: .rect(cornerRadius: 28))
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
            }

            DriverBottomBar {
                DriverPrimaryButton(title: attempt == 1 ? "Save attempt" : "Register unsuccessful", icon: "checkmark.circle.fill", action: onSave)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Proof upload", isPresented: $showProofOptions, titleVisibility: .visible) {
            Button("Take photo") {
                proofUploaded = true
            }

            Button("Choose from library") {
                proofUploaded = true
            }

            if proofUploaded {
                Button("Remove proof", role: .destructive) {
                    proofUploaded = false
                }
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Attach evidence only if it helps operations review this drop-off.")
        }
    }
}

private struct DriverMethodSelector: View {
    let method: DriverContactMethod
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: method.icon)
                    .font(.system(size: 21, weight: .bold))
                Text(method.title)
                    .font(Theme.font(.subheadline, weight: .black))
            }
            .foregroundStyle(isSelected ? Theme.brand : .primary)
            .frame(maxWidth: .infinity)
            .frame(height: 86)
            .background(isSelected ? Theme.brand.opacity(0.14) : .white.opacity(0.74), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? Theme.brand : Theme.muted.opacity(0.16), lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct DriverUnableRegisteredView: View {
    let job: DriverJob
    let reason: DriverUnableReason
    let attempts: [DriverUnableAttempt]
    let onBackToSummary: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Registered", subtitle: "Delivery unsuccessful", onBack: onBackToSummary) {
                    Image(systemName: "xmark.seal.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.rejected)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular, in: .circle)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverUnsuccessfulHero(job: job, reason: reason)
                            .driverScrollTransition()

                        DriverUnsuccessfulReceipt(job: job, attempts: attempts)
                            .driverScrollTransition()

                        DriverUnsuccessfulNotificationGrid()
                            .driverScrollTransition()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
                .scrollBounceBehavior(.always)
            }

            DriverBottomBar {
                DriverPrimaryButton(title: "Back to job summary", icon: "list.bullet.rectangle.fill", action: onBackToSummary)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct DriverUnsuccessfulHero: View {
    let job: DriverJob
    let reason: DriverUnableReason

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Theme.rejected.opacity(0.14))
                    Image(systemName: "xmark.seal.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Theme.rejected)
                        .symbolEffect(.bounce, value: true)
                }
                .frame(width: 64, height: 64)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Registered as unsuccessful")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("\(reason.title). Operations and the receiver were notified.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.rejected)
                    .frame(width: 34, height: 34)
                    .background(Theme.rejected.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(job.id)
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.rejected)
                    Text(job.dropoff.address)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [.white.opacity(0.86), Theme.rejected.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct DriverUnsuccessfulReceipt: View {
    let job: DriverJob
    let attempts: [DriverUnableAttempt]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Claim receipt")
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.primary)

            VStack(spacing: 0) {
                DriverUnsuccessfulReceiptRow(title: "Booking", value: "BK-2026-4821")
                Divider().opacity(0.5)
                DriverUnsuccessfulReceiptRow(title: "Bags", value: "\(job.bags.count)")
                Divider().opacity(0.5)
                DriverUnsuccessfulReceiptRow(title: "Contact attempts", value: "\(max(attempts.count, 1)) of 2")
            }

            DriverAttemptReportedCard(attemptCount: max(attempts.count, 1))
        }
        .padding(20)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct DriverUnsuccessfulReceiptRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(Theme.muted)

            Spacer(minLength: 12)

            Text(value)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(.primary)
        }
        .padding(.vertical, 13)
    }
}

private struct DriverUnsuccessfulNotificationGrid: View {
    var body: some View {
        HStack(spacing: 12) {
            DriverNotificationChip(title: "Admin notified", icon: "bell.fill")
            DriverNotificationChip(title: "Receiver notified", icon: "envelope.fill")
        }
    }
}

private struct DriverNotificationChip: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Theme.brand)
            Text(title)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.brand.opacity(0.18), lineWidth: 1)
        )
    }
}

private struct DriverClaimProgress: View {
    let currentStep: Int
    let totalSteps: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(1...totalSteps, id: \.self) { step in
                Capsule()
                    .fill(step <= currentStep ? Theme.brand : Theme.brand.opacity(0.14))
                    .frame(height: 7)
            }
        }
        .accessibilityLabel("Step \(currentStep) of \(totalSteps)")
    }
}

private struct DriverResumeButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Resume")
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(Theme.brand)
                .padding(.horizontal, 14)
                .frame(height: Theme.buttonHeight)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel("Resume delivery")
    }
}

private struct DriverProofView: View {
    let job: DriverJob
    @Binding var proof: DriverProofState
    let onBack: () -> Void
    let onComplete: () -> Void

    @State private var showPhotoOptions = false
    @State private var showQRScanner = false
    @State private var showSignatureSheet = false

    private var canProceed: Bool {
        proof.photo && proof.qr && proof.signature
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Proof", subtitle: "Delivery evidence", onBack: onBack)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverProofHero(completed: proof.completedCount)
                            .driverScrollTransition()

                        VStack(spacing: 12) {
                            DriverProofTaskRow(
                                title: "Drop-off pictures",
                                subtitle: "Add a clear photo of delivered luggage.",
                                icon: "camera.viewfinder",
                                isDone: proof.photo,
                                actionTitle: proof.photo ? "Retake" : "Take photo"
                            ) {
                                showPhotoOptions = true
                            }
                            .contextMenu {
                                Button {
                                    proof.photo = true
                                } label: {
                                    Label("Take photo", systemImage: "camera.fill")
                                }

                                Button {
                                    proof.photo = true
                                } label: {
                                    Label("Choose from library", systemImage: "photo.on.rectangle.angled")
                                }

                                if proof.photo {
                                    Button(role: .destructive) {
                                        proof.photo = false
                                    } label: {
                                        Label("Remove photo", systemImage: "trash.fill")
                                    }
                                }
                            }

                            DriverProofTaskRow(
                                title: job.proofQRTitle,
                                subtitle: job.proofQRSubtitle,
                                icon: "qrcode.viewfinder",
                                isDone: proof.qr,
                                actionTitle: proof.qr ? "Rescan" : "Scan QR"
                            ) {
                                showQRScanner = true
                            }

                            DriverProofTaskRow(
                                title: job.proofSignatureTitle,
                                subtitle: job.proofSignatureSubtitle,
                                icon: "signature",
                                isDone: proof.signature,
                                actionTitle: proof.signature ? "Redo" : "Sign"
                            ) {
                                showSignatureSheet = true
                            }
                        }
                        .driverScrollTransition()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
                .scrollBounceBehavior(.always)
            }

            DriverBottomBar {
                DriverPrimaryButton(
                    title: canProceed ? "Complete job" : "Complete all proof tasks",
                    icon: canProceed ? "checkmark.circle.fill" : "exclamationmark.circle.fill",
                    isDisabled: !canProceed,
                    action: onComplete
                )
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Drop-off photo", isPresented: $showPhotoOptions, titleVisibility: .visible) {
            Button("Take photo") {
                proof.photo = true
            }

            Button("Choose from library") {
                proof.photo = true
            }

            if proof.photo {
                Button("Remove photo", role: .destructive) {
                    proof.photo = false
                }
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Add a clear image of the delivered luggage.")
        }
        .sheet(isPresented: $showQRScanner) {
            DriverQRScannerSheet(
                title: job.proofQRSheetTitle,
                subtitle: job.proofQRSheetSubtitle,
                navigationTitle: job.proofQRNavigationTitle,
                isVerified: proof.qr
            ) {
                proof.qr = true
                showQRScanner = false
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
        .sheet(isPresented: $showSignatureSheet) {
            DriverSignatureSheet(
                title: job.proofSignatureSheetTitle,
                subtitle: job.proofSignatureSheetSubtitle,
                navigationTitle: job.proofSignatureNavigationTitle,
                isSigned: proof.signature
            ) {
                proof.signature = true
                showSignatureSheet = false
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
    }
}

private struct DriverCompletionView: View {
    let job: DriverJob
    var reportedAttemptCount = 0
    let onDone: () -> Void

    private var completedWithIssues: Bool {
        reportedAttemptCount > 0
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            DriverBackground()

            VStack(spacing: 0) {
                DriverNavBar(title: "Completed", subtitle: "Job summary", onBack: onDone) {
                    Image(systemName: completedWithIssues ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(completedWithIssues ? Theme.warning : Theme.success)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular, in: .circle)
                }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        DriverCompleteHero(job: job, bookings: DriverBooking.samples, completedWithIssues: completedWithIssues)
                            .driverScrollTransition()

                        DriverCompletionDetails(job: job)
                            .driverScrollTransition()

                        DriverCompletionMetrics(bookings: DriverBooking.samples)
                            .driverScrollTransition()

                        DriverBookingSummary(bookings: DriverBooking.samples)
                            .driverScrollTransition()

                        if completedWithIssues {
                            DriverAttemptReportedCard(attemptCount: reportedAttemptCount)
                                .driverScrollTransition()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 120)
                }
                .scrollBounceBehavior(.always)
            }

            DriverBottomBar {
                DriverPrimaryButton(title: "Done", icon: "house.fill", action: onDone)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Shared Driver UI

private struct DriverBackground: View {
    var body: some View {
        Theme.canvas.ignoresSafeArea()
    }
}

private struct DriverNavBar<Trailing: View>: View {
    let title: String
    let subtitle: String
    let onBack: () -> Void
    @ViewBuilder var trailing: Trailing

    init(title: String, subtitle: String, onBack: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) {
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
                        .lineLimit(1)
                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                Spacer(minLength: 10)
                trailing
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

private extension DriverNavBar where Trailing == EmptyView {
    init(title: String, subtitle: String, onBack: @escaping () -> Void) {
        self.init(title: title, subtitle: subtitle, onBack: onBack) {
            EmptyView()
        }
    }
}

private struct DriverPlainMoreIcon: View {
    var color: Color = Theme.brand
    var frame: CGFloat = 36
    var fontSize: CGFloat = 15

    var body: some View {
        Image(systemName: "ellipsis")
            .font(.system(size: fontSize, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: frame, height: frame)
            .contentShape(Rectangle())
    }
}

/// Liquid-glass "more" button used on full-screen map screens, matching the
/// circular glass control style used for the Route summary button.
private struct DriverGlassMoreButton: View {
    var tint: Color = Theme.brand
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: "ellipsis")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel("More options")
    }
}

private struct DriverOnlinePill: View {
    @Binding var isOnline: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(isOnline ? "Online" : "Offline")
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(isOnline ? Theme.success : Theme.muted)

            Toggle("Driver status", isOn: $isOnline)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.success)
        }
        .fixedSize()
        .accessibilityLabel(isOnline ? "Driver online" : "Driver offline")
    }
}

private struct DriverCounterPill: View {
    let value: String

    var body: some View {
        Text(value)
            .font(Theme.font(.headline, weight: .black))
            .foregroundStyle(Theme.brand)
            .frame(width: 54, height: 44)
            .glassEffect(.regular, in: .capsule)
    }
}

private struct DriverPrimaryButton: View {
    let title: String
    var icon: String = "arrow.right"
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.font(.headline, weight: .black))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .foregroundStyle(isDisabled ? Color.primary.opacity(0.45) : .white)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(isDisabled ? Theme.muted.opacity(0.30) : Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: isDisabled ? .clear : Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }
}

private struct DriverDropoffExceptionMenu: View {
    let onUnableToDeliver: () -> Void

    var body: some View {
        Menu {
            Button(role: .destructive, action: onUnableToDeliver) {
                Label("Unable to deliver", systemImage: "exclamationmark.triangle.fill")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More drop-off actions")
    }
}

private struct DriverBottomBar<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack {
            content
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 18)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
    }
}

private struct DriverJobHero: View {
    let job: DriverJob
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                DriverProgressRing(progress: progress)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Route workload")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("\(job.activeJobCount) jobs are assigned today. Each job contains pickup, drop-off, scan, and proof tasks.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct DriverProgressRing: View {
    let progress: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.brand.opacity(0.14), lineWidth: 8)
            Circle()
                .trim(from: 0, to: max(0.02, min(progress, 1)))
                .stroke(Theme.brand, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "car.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.brand)
        }
        .frame(width: 70, height: 70)
    }
}

private struct DriverStopTimeline: View {
    let job: DriverJob
    let activeStep: Int

    var body: some View {
        VStack(spacing: 12) {
            DriverTimelineRow(number: "1", title: "Pickup", address: job.pickup.address, isActive: activeStep == 0, isDone: activeStep > 0)
            DriverTimelineConnector(isDone: activeStep > 0)
            DriverTimelineRow(number: "2", title: "Drop-off", address: job.dropoff.address, isActive: activeStep == 1, isDone: false)
        }
        .padding(16)
        .background(.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

private struct DriverTimelineRow: View {
    let number: String
    let title: String
    let address: String
    let isActive: Bool
    let isDone: Bool

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                Circle()
                    .fill(isDone ? Theme.success : (isActive ? Theme.brand : Theme.muted.opacity(0.22)))
                    .frame(width: 34, height: 34)
                Image(systemName: isDone ? "checkmark" : number)
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(isActive || isDone ? .white : Theme.muted)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(isActive ? Theme.brand : .primary)
                Text(address)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

private struct DriverTimelineConnector: View {
    let isDone: Bool

    var body: some View {
        Rectangle()
            .fill(isDone ? Theme.success : Theme.brand.opacity(0.18))
            .frame(width: 3, height: 22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 15.5)
    }
}

private struct DriverNextActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: action) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Theme.brand, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(actionTitle)
        }
        .padding(16)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 26))
    }
}

private struct DriverQueueJobCard: View {
    let queueJob: DriverQueueJob
    let decision: DriverQueueDecision?
    let onAccept: () -> Void
    let onDecline: () -> Void

    private var isDeclined: Bool {
        decision == .declined
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: queueJob.kind.icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(queueJob.kind.tint)
                    .frame(width: 48, height: 48)
                    .background(queueJob.kind.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text(queueJob.kind.title)
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.primary)
                    }

                    Text(queueJob.location)
                        .font(Theme.font(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    Text("\(queueJob.bags)")
                    Image(systemName: "suitcase.rolling.fill")
                        .font(.system(size: 12, weight: .black))
                }
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(Theme.brand)
                .lineLimit(1)
                .frame(height: 48, alignment: .top)
            }

            HStack(spacing: 10) {
                if decision == .accepted {
                    Button(action: onAccept) {
                        Text("Continue")
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: Theme.buttonHeight)
                            .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button(action: onAccept) {
                        Text("Accept")
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: Theme.buttonHeight)
                            .background(isDeclined ? Theme.muted.opacity(0.22) : Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isDeclined)

                    Button(action: onDecline) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .black))
                            .foregroundStyle(isDeclined ? Theme.muted : Color(hex: 0xEF4444))
                            .frame(width: 54, height: Theme.buttonHeight)
                            .background((isDeclined ? Theme.muted : Color(hex: 0xEF4444)).opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(isDeclined)
                    .accessibilityLabel("Decline \(queueJob.kind.title)")
                }
            }
        }
        .padding(16)
        .background(.white.opacity(isDeclined ? 0.48 : 0.76), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(decision == .accepted ? Theme.brand.opacity(0.26) : .white.opacity(0.45), lineWidth: 1)
        )
        .opacity(isDeclined ? 0.72 : 1)
    }
}

private struct DriverQueueChip: View {
    let text: String
    let icon: String
    let color: Color

    var body: some View {
        Label(text, systemImage: icon)
            .font(Theme.font(.caption, weight: .black))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(color.opacity(0.10), in: Capsule())
    }
}

private struct DriverQueueStatusBadge: View {
    let decision: DriverQueueDecision?

    private var label: String {
        switch decision {
        case .accepted: "Accepted"
        case .declined: "Declined"
        case nil: "Open"
        }
    }

    private var color: Color {
        switch decision {
        case .accepted: Theme.success
        case .declined: Theme.muted
        case nil: Theme.brand
        }
    }

    var body: some View {
        Text(label)
            .font(Theme.font(.caption2, weight: .black))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(color.opacity(0.12), in: Capsule())
    }
}

private struct DriverSummaryStopCard: View {
    let stop: DriverStop
    let reference: String
    let bags: Int
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: stop.icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 42, height: 42)
                    .background(Theme.brand.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(stop.title)
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(reference)
                            .font(Theme.font(.caption, weight: .black))
                            .foregroundStyle(.secondary)
                    }

                    Text(stop.address)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Label("\(bags) bags", systemImage: "suitcase.rolling.fill")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.brand)
                }

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.brand)
            }
            .padding(16)
            .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(stop.title), \(stop.address), \(bags) bags")
    }
}

private struct DriverPickupInfoCard: View {
    let job: DriverJob

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                DriverCustomerAvatar(name: job.customerName, size: 56)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Passenger")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                    Text(job.customerName)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Button(action: {}) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 46, height: 46)
                        .background(Theme.brand.opacity(0.10), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Call \(job.customerName)")
            }

            VStack(alignment: .leading, spacing: 16) {
                DriverInfoRow(title: job.pickupDetailTitle, value: job.pickup.address)
                DriverInfoRow(title: "Pickup Location", value: job.pickup.address)
                DriverInfoRow(title: "Desk info", value: job.pickupNote)
            }
        }
        .padding(18)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

private struct DriverInfoRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(Theme.brand)
            Text(value)
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct DriverProgressPanel: View {
    let title: String
    let subtitle: String
    let current: Int
    let total: Int
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(current)/\(total)")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(tint)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(tint.opacity(0.12))
                    Capsule().fill(tint).frame(width: proxy.size.width * CGFloat(Double(current) / Double(max(total, 1))))
                }
            }
            .frame(height: 8)
        }
        .padding(16)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct DriverCollectedBagsPanel: View {
    @Binding var bags: [DriverCollectedBag]
    let expectedCount: Int
    let subtitle: String
    let tint: Color
    let onScan: (UUID) -> Void
    let onAddBag: () -> Void
    var onAddExtra: () -> Void = {}
    var showsPhotoActions = true
    var allowsAddingBags = true

    /// True once the booking's expected (non-extra) bags are documented — from
    /// this point any further bag is an extra, charged bag.
    private var baseComplete: Bool {
        bags.filter { $0.isComplete && !$0.isExtra }.count >= expectedCount
    }

    private var completedCount: Int {
        bags.filter(\.isComplete).count
    }

    private var totalCount: Int {
        max(expectedCount, completedCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bags to be dropped")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Text("\(completedCount)/\(totalCount)")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(tint)

                if allowsAddingBags {
                    Button(action: baseComplete ? onAddExtra : onAddBag) {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Theme.brand, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(baseComplete ? "Add extra bag" : "Add new bag")
                }
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(tint.opacity(0.12))
                    Capsule()
                        .fill(tint)
                        .frame(width: proxy.size.width * CGFloat(Double(completedCount) / Double(max(totalCount, 1))))
                }
            }
            .frame(height: 8)

            if bags.isEmpty {
                DriverCollectedBagEmptyState(onAddBag: onAddBag)
            } else if !showsPhotoActions {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 14),
                        GridItem(.flexible(), spacing: 14)
                    ],
                    spacing: 14
                ) {
                    ForEach(Array(bags.enumerated()), id: \.element.id) { index, bag in
                        DriverPickupScanBagTile(
                            bag: bag,
                            photoIndex: index,
                            onScan: { onScan(bag.id) }
                        )
                    }
                }
            } else {
                VStack(spacing: 12) {
                    ForEach(Array(bags.enumerated()), id: \.element.id) { index, bag in
                        DriverCollectedBagCard(
                            number: index + 1,
                            bag: bag,
                            onScan: { onScan(bag.id) },
                            onRemove: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                    bags.removeAll { $0.id == bag.id }
                                }
                            },
                            showsPhotoActions: showsPhotoActions,
                            allowsRemoval: allowsAddingBags
                        )
                    }
                }
            }

        }
        .padding(18)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct DriverCollectedBagEmptyState: View {
    let onAddBag: () -> Void

    var body: some View {
        Button(action: onAddBag) {
            HStack(spacing: 14) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 58, height: 58)
                    .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Start with the first bag")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Scan the barcode before continuing.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(Theme.brand)
            }
            .padding(14)
            .background(Color(hex: 0xF3F8FF), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct DriverCollectedBagCard: View {
    let number: Int
    let bag: DriverCollectedBag
    let onScan: () -> Void
    let onRemove: () -> Void
    var showsPhotoActions = true
    var allowsRemoval = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(bag.isComplete ? Theme.success.opacity(0.14) : Theme.brand.opacity(0.12))
                    Image(systemName: bag.isComplete ? "checkmark.seal.fill" : "suitcase.rolling.fill")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(bag.isComplete ? Theme.success : Theme.brand)
                }
                .frame(width: 54, height: 54)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("Bag \(number)")
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.primary)

                        Text(bag.isComplete ? "Ready" : "Needs checks")
                            .font(Theme.font(.caption2, weight: .black))
                            .foregroundStyle(bag.isComplete ? Theme.success : Theme.warning)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background((bag.isComplete ? Theme.success : Theme.warning).opacity(0.12), in: Capsule())
                    }

                    Text(bag.code ?? bag.expectedCode.map { "Expected \($0)" } ?? "Barcode not scanned")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(bag.code == nil ? Theme.muted : Theme.brand)
                        .lineLimit(1)
                }

                Spacer()

                Menu {
                    Button(action: onScan) {
                        Label(bag.code == nil ? "Scan barcode" : "Rescan barcode", systemImage: "barcode.viewfinder")
                    }
                    if showsPhotoActions {
                        Button(action: {}) {
                            Label(bag.photoCount == 0 ? "Take photo" : "Add photo", systemImage: "camera.fill")
                        }
                    }
                    if allowsRemoval {
                        Button(role: .destructive, action: onRemove) {
                            Label("Remove bag", systemImage: "trash.fill")
                        }
                    }
                } label: {
                    DriverPlainMoreIcon(frame: 34, fontSize: 14)
                }
            }

            HStack(spacing: 10) {
                DriverCollectedBagAction(
                    title: bag.code == nil ? "Scan barcode" : "Code saved",
                    subtitle: bag.code ?? "Required",
                    icon: "barcode.viewfinder",
                    isDone: bag.code != nil,
                    action: onScan
                )

                if showsPhotoActions {
                    DriverCollectedBagAction(
                        title: bag.photoCount == 0 ? "Take photo" : "\(bag.photoCount) photo\(bag.photoCount == 1 ? "" : "s")",
                        subtitle: bag.photoCount == 0 ? "Required" : "Captured",
                        icon: "camera.viewfinder",
                        isDone: bag.photoCount > 0,
                        action: {}
                    )
                }
            }
        }
        .padding(14)
        .background(Color(hex: 0xF8FBFF), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(bag.isComplete ? Theme.success.opacity(0.28) : Theme.brand.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct DriverPickupScanBagTile: View {
    let bag: DriverCollectedBag
    let photoIndex: Int
    let onScan: () -> Void

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }
    private var bagCode: String { bag.code ?? bag.expectedCode ?? "Not scanned" }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Color.clear
                .aspectRatio(1.08, contentMode: .fit)
                .overlay {
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Menu {
                        Button(action: onScan) {
                            Label(bag.code == nil ? "Scan barcode" : "Rescan barcode", systemImage: "barcode.viewfinder")
                        }
                    } label: {
                        DriverPlainMoreIcon(frame: 34, fontSize: 13)
                            .background(.black.opacity(0.16), in: Circle())
                            .padding(9)
                    }
                }

            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bag ID")
                        .font(Theme.font(size: 10, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(bagCode)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: 6)

                Button(action: onScan) {
                    Image(systemName: "barcode.viewfinder")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Theme.brand, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(bag.code == nil ? "Scan bag barcode" : "Rescan bag barcode")
            }
        }
        .padding(12)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 1)
        )
    }
}

private struct DriverCollectedBagAction: View {
    let title: String
    let subtitle: String
    let icon: String
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: isDone ? "checkmark.circle.fill" : icon)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(isDone ? Theme.success : Theme.brand)
                    .frame(width: 32, height: 32)
                    .background((isDone ? Theme.success : Theme.brand).opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(Theme.font(.caption2, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(10)
            .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct DriverDropoffIntakePanel: View {
    let job: DriverJob
    @Binding var selectedIDs: Set<UUID>

    private var readyForProof: Bool {
        selectedIDs.count == job.bags.count
    }

    private var tint: Color {
        readyForProof ? Theme.success : Theme.warning
    }

    private var subtitle: String {
        readyForProof
            ? "Every bag is matched with this \(job.dropoffRecipientLabel.lowercased())."
            : "Confirm the bags before collecting proof of delivery."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Bags to hand-over")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LazyVGrid(columns: DriverGrid.columns, spacing: 14) {
                ForEach(Array(job.bags.enumerated()), id: \.element.id) { index, bag in
                    DriverDropoffHandOverBagTile(
                        bag: bag,
                        photoIndex: index,
                        isConfirmed: selectedIDs.contains(bag.id),
                        action: { toggleBag(bag) }
                    )
                }
            }
        }
        .padding(18)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(readyForProof ? Theme.success.opacity(0.28) : .white.opacity(0.72), lineWidth: 1)
        )
    }

    private func toggleSelection() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            if readyForProof {
                selectedIDs.removeAll()
            } else {
                selectedIDs = Set(job.bags.map(\.id))
            }
        }
    }

    private func toggleBag(_ bag: DriverBag) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            if selectedIDs.contains(bag.id) {
                selectedIDs.remove(bag.id)
            } else {
                _ = selectedIDs.insert(bag.id)
            }
        }
    }
}

private struct DriverDropoffHandOverBagTile: View {
    let bag: DriverBag
    let photoIndex: Int
    let isConfirmed: Bool
    let action: () -> Void

    private var photo: String { "BagPhoto\((abs(photoIndex) % 5) + 1)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Color.clear
                .aspectRatio(1.08, contentMode: .fit)
                .overlay {
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Menu {
                        Button(action: action) {
                            Label(isConfirmed ? "Mark as unconfirmed" : "Confirm bag", systemImage: isConfirmed ? "xmark.circle" : "checkmark.circle")
                        }
                    } label: {
                        DriverPlainMoreIcon(frame: 34, fontSize: 13)
                            .background(.black.opacity(0.18), in: Circle())
                            .padding(9)
                    }
                }

            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bag ID")
                        .font(Theme.font(size: 10, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(bag.code)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: 6)
            }
        }
        .padding(12)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(isConfirmed ? Theme.success.opacity(0.4) : .white.opacity(0.72), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture(perform: action)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isConfirmed ? "Mark bag as unconfirmed" : "Confirm bag")
    }
}

private struct DriverBagTile: View {
    let bag: DriverBag
    let state: DriverBagState
    let actionTitle: String
    let action: () -> Void

    private var tint: Color {
        switch state {
        case .pending: Theme.brand
        case .scanned: Theme.success
        case .delivered: Theme.success
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [tint.opacity(0.15), Theme.cyan.opacity(0.12)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(alignment: .bottomLeading) {
                            Image(systemName: "suitcase.rolling.fill")
                                .font(.system(size: 48, weight: .bold))
                                .foregroundStyle(tint.opacity(0.32))
                                .padding(14)
                        }

                    Image(systemName: state == .pending ? "barcode.viewfinder" : "checkmark.circle.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(tint)
                        .background(.white, in: Circle())
                        .padding(10)
                }
                .aspectRatio(1.06, contentMode: .fit)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Bag ID")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                    Text(bag.code)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                HStack {
                    Text(actionTitle)
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(tint)
                    Spacer()
                    Image(systemName: state == .pending ? "chevron.right" : "checkmark")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(tint)
                }
            }
            .padding(12)
            .background(.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(state == .pending ? .white.opacity(0.75) : tint.opacity(0.38), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private enum DriverBagState {
    case pending
    case scanned
    case delivered
}

private enum DriverGrid {
    static let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
}

private struct DriverMapCard: View {
    let job: DriverJob
    var isFullScreen = false

    private var route: DriverAppleMapRoute {
        DriverAppleMapRoute(job: job)
    }

    var body: some View {
        ZStack {
            Map(position: .constant(.region(route.region))) {
                MapPolyline(coordinates: route.path)
                    .stroke(
                        Theme.brand,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                    )

                Marker(route.pickupTitle, systemImage: route.pickupIcon, coordinate: route.pickupCoordinate)
                    .tint(Theme.brand)

                Marker(route.dropoffTitle, systemImage: route.dropoffIcon, coordinate: route.dropoffCoordinate)
                    .tint(Theme.success)
            }
            .mapStyle(.standard)
            .mapControlVisibility(.hidden)
            .clipShape(RoundedRectangle(cornerRadius: isFullScreen ? 0 : 30, style: .continuous))

            LinearGradient(
                colors: [.clear, .white.opacity(0.20)],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: isFullScreen ? 0 : 30, style: .continuous))
            .allowsHitTesting(false)
        }
        .overlay {
            if !isFullScreen {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .stroke(.white.opacity(0.55), lineWidth: 1)
            }
        }
        .modifier(DriverMapCardGlassModifier(isEnabled: !isFullScreen))
    }
}

private struct DriverMapCardGlassModifier: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content.glassEffect(.regular, in: .rect(cornerRadius: 30))
        } else {
            content
        }
    }
}

private struct DriverAppleMapRoute {
    let pickupCoordinate: CLLocationCoordinate2D
    let dropoffCoordinate: CLLocationCoordinate2D
    let pickupTitle: String
    let dropoffTitle: String
    let pickupIcon: String
    let dropoffIcon: String

    init(job: DriverJob) {
        pickupCoordinate = Self.coordinate(for: job.pickup.address)
        dropoffCoordinate = Self.coordinate(for: job.dropoff.address)
        pickupTitle = job.pickup.title.replacingOccurrences(of: " location", with: "")
        dropoffTitle = job.dropoff.title.replacingOccurrences(of: " location", with: "")
        pickupIcon = job.pickup.icon
        dropoffIcon = job.dropoff.icon
    }

    var path: [CLLocationCoordinate2D] {
        let latDelta = dropoffCoordinate.latitude - pickupCoordinate.latitude
        let lonDelta = dropoffCoordinate.longitude - pickupCoordinate.longitude

        return [
            pickupCoordinate,
            CLLocationCoordinate2D(
                latitude: pickupCoordinate.latitude + latDelta * 0.34 + 0.004,
                longitude: pickupCoordinate.longitude + lonDelta * 0.28
            ),
            CLLocationCoordinate2D(
                latitude: pickupCoordinate.latitude + latDelta * 0.66 - 0.003,
                longitude: pickupCoordinate.longitude + lonDelta * 0.72
            ),
            dropoffCoordinate
        ]
    }

    var region: MKCoordinateRegion {
        let center = CLLocationCoordinate2D(
            latitude: (pickupCoordinate.latitude + dropoffCoordinate.latitude) / 2,
            longitude: (pickupCoordinate.longitude + dropoffCoordinate.longitude) / 2
        )
        let latDelta = max(abs(pickupCoordinate.latitude - dropoffCoordinate.latitude) * 1.85, 0.045)
        let lonDelta = max(abs(pickupCoordinate.longitude - dropoffCoordinate.longitude) * 1.85, 0.045)

        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    private static func coordinate(for address: String) -> CLLocationCoordinate2D {
        let normalized = address.lowercased()

        if normalized.contains("terminal 1") || normalized.contains("international") {
            return CLLocationCoordinate2D(latitude: 25.2532, longitude: 55.3657)
        }

        if normalized.contains("hds business center") || normalized.contains("jlt") {
            return CLLocationCoordinate2D(latitude: 25.0707, longitude: 55.1429)
        }

        if normalized.contains("the dome") || normalized.contains("jumeirah") {
            return CLLocationCoordinate2D(latitude: 25.0793, longitude: 55.1507)
        }

        return CLLocationCoordinate2D(latitude: 25.2048, longitude: 55.2708)
    }
}

private struct DriverMapLocationCard: View {
    let stop: DriverStop

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin.circle.fill")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.brand)

            VStack(alignment: .leading, spacing: 3) {
                Text(stop.title)
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.muted)
                Text(stop.address)
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }
        }
        .padding(14)
        .background(.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}

private struct DriverMapPin: View {
    let icon: String
    let color: Color
    let title: String

    var body: some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(color, in: Circle())
            Text(title)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(color)
        }
    }
}

private struct DriverRouteBottomSheet: View {
    let job: DriverJob
    let onArrived: () -> Void
    let onUnableRegistered: () -> Void
    var onAttemptsReported: (Int) -> Void = { _ in }

    @State private var showUnableDeliveryFlow = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule()
                .fill(Theme.muted.opacity(0.35))
                .frame(width: 48, height: 5)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)

            HStack(spacing: 12) {
                DriverCustomerAvatar(name: job.customerName, size: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Customer")
                        .font(Theme.font(.caption2, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(job.customerName)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Button(action: {}) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                        .background(Theme.brand.opacity(0.10), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Call \(job.customerName)")
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.warning)
                    Text("Route note")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                }

                Text("Please take the next exit from the 6th entrance, continue straight for 2 minutes, then take right.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .background(Theme.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            HStack(spacing: 10) {
                DriverPrimaryButton(title: "Arrived at drop-off", icon: "mappin.and.ellipse", action: onArrived)

                // "Unable to deliver" only applies to customer delivery
                // (airport-to-door), not the airport-desk hand-off.
                if job.direction == .airportToDoor {
                    DriverDropoffExceptionMenu {
                        showUnableDeliveryFlow = true
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                .fill(.white)
                .shadow(color: .black.opacity(0.14), radius: 26, x: 0, y: -8)
                // Extend the white far below the content so the map never shows
                // through at the bottom, even while the sheet is dragged.
                .padding(.bottom, -600)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .fullScreenCover(isPresented: $showUnableDeliveryFlow) {
            DriverUnableDeliveryFlowView(
                job: job,
                onResumeDelivery: { reportedCount in
                    showUnableDeliveryFlow = false
                    onAttemptsReported(reportedCount)
                },
                onRegistered: {
                    showUnableDeliveryFlow = false
                    onUnableRegistered()
                }
            )
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }
}

private struct DriverRouteTaskSummarySheet: View {
    let job: DriverJob
    let pickedCount: Int
    let totalCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Task summary")
                .font(Theme.font(.title3, weight: .black))
                .foregroundStyle(.primary)

            VStack(spacing: 12) {
                summaryRow(label: "Destination", value: job.dropoff.address, icon: "mappin.and.ellipse", color: Theme.brand)
                Divider()
                summaryRow(label: job.dropoffRecipientLabel, value: job.dropoffRecipientName, icon: job.direction == .airportToDoor ? "person.fill" : "building.2.fill", color: Color(hex: 0x6D5DF6))
                Divider()
                summaryRow(label: "Bags in vehicle", value: "\(pickedCount)/\(totalCount)", icon: "suitcase.rolling.fill", color: Theme.success)
            }

            Spacer(minLength: 0)
        }
        .padding(24)
        .background(.white)
    }

    private func summaryRow(label: String, value: String, icon: String, color: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(Theme.font(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                Text(value)
                    .font(Theme.font(.subheadline, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Spacer(minLength: 0)
        }
    }
}

private struct DriverRouteSummaryRow: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 42, height: 42)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                Text(value)
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color(hex: 0xF3F8FF), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct DriverCustomerAvatar: View {
    let name: String
    let size: CGFloat

    private var initials: String {
        name.split(separator: " ").compactMap(\.first).prefix(2).map(String.init).joined().uppercased()
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0x5B47F5), Color(hex: 0x8B7CFF)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Text(initials)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(0.75), lineWidth: 2))
        .shadow(color: Theme.brand.opacity(0.14), radius: 10, x: 0, y: 5)
        .accessibilityLabel("Customer \(name)")
    }
}

private struct DriverDropoffRecipientAvatar: View {
    let job: DriverJob
    let size: CGFloat

    var body: some View {
        Group {
            if job.direction == .airportToDoor {
                DriverCustomerAvatar(name: job.dropoffRecipientName, size: size)
            } else {
                ZStack {
                    Circle().fill(Theme.brand.opacity(0.14))
                    Image(systemName: "building.2.fill")
                        .font(.system(size: size * 0.38, weight: .bold))
                        .foregroundStyle(Theme.brand)
                }
                .frame(width: size, height: size)
                .overlay(Circle().stroke(.white.opacity(0.75), lineWidth: 2))
                .shadow(color: Theme.brand.opacity(0.14), radius: 10, x: 0, y: 5)
            }
        }
        .accessibilityLabel("\(job.dropoffRecipientLabel) \(job.dropoffRecipientName)")
    }
}

private struct DriverPickupRecipientAvatar: View {
    let job: DriverJob
    let size: CGFloat

    var body: some View {
        Group {
            if job.direction == .doorToAirport {
                DriverCustomerAvatar(name: job.pickupRecipientName, size: size)
            } else {
                DriverDeskAvatar(size: size)
            }
        }
        .accessibilityLabel("\(job.pickupRecipientLabel) \(job.pickupRecipientName)")
    }
}

private struct DriverDeskAvatar: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(Theme.brand.opacity(0.14))
            Image(systemName: "building.2.fill")
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(Theme.brand)
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(.white.opacity(0.75), lineWidth: 2))
        .shadow(color: Theme.brand.opacity(0.14), radius: 10, x: 0, y: 5)
    }
}

private struct DriverRouteSheetChip: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 30, height: 30)
                .background(color.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(Theme.font(.caption2, weight: .bold))
                    .foregroundStyle(Theme.muted)
                Text(value)
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(hex: 0xF3F8FF), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct DriverActiveRouteCard: View {
    let job: DriverJob
    let pickedCount: Int
    let totalCount: Int

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 52, height: 52)
                .background(Theme.brand.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text("Active job")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.brand)
                Text("\(pickedCount)/\(totalCount) bags in vehicle")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                Text(job.dropoff.address)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(16)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct DriverInstructionCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Route note")
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.primary)
            Text("Please take the next exit from the 6th entrance, continue straight for 2 minutes, then take right.")
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct DriverCustomerCard: View {
    let job: DriverJob

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                DriverDeskAvatar(size: 58)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Airport desk")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.muted)
                    Text(job.pickupDeskName)
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                }

                Spacer()

                Button(action: {}) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 48, height: 48)
                        .background(Theme.brand.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Call \(job.pickupDeskName)")
            }

            DriverInfoRow(title: job.dropoffDetailTitle, value: job.dropoffDetailAddress)
            DriverInfoRow(title: "Note", value: "Riyadh location")
            DriverInfoRow(title: "Travel Class", value: job.travelClass)
        }
        .padding(18)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

private struct DriverProofHero: View {
    let completed: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Proof of delivery")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(Theme.brand)
                    Text("Complete the three checks before closing the job.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(completed)/3")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(completed == 3 ? Theme.success : Theme.brand)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background((completed == 3 ? Theme.success : Theme.brand).opacity(0.12), in: Capsule())
            }

            Image(systemName: "shippingbox.and.arrow.backward.fill")
                .font(.system(size: 88, weight: .bold))
                .foregroundStyle(
                    LinearGradient(colors: [Theme.brand, Theme.cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .frame(maxWidth: .infinity)
        }
        .padding(18)
        .background(.white.opacity(0.58), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct DriverProofTaskRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let isDone: Bool
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: isDone ? "checkmark.circle.fill" : icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(isDone ? Theme.success : Theme.brand)
                    .frame(width: 48, height: 48)
                    .background((isDone ? Theme.success : Theme.brand).opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                Text(actionTitle)
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(isDone ? Theme.success : Theme.brand)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }
            .padding(16)
            .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
    }
}

private struct DriverBagBarcodeSheet: View {
    let existingCode: String?
    let onScanned: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var code: String

    init(existingCode: String?, onScanned: @escaping (String) -> Void) {
        self.existingCode = existingCode
        self.onScanned = onScanned
        _code = State(initialValue: existingCode ?? "14184915r")
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(existingCode == nil ? "Scan bag barcode" : "Rescan bag barcode")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Each collected bag must have a readable barcode before it can be added to the route.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Color(hex: 0x0F172A))

                    VStack(spacing: 18) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(.white.opacity(0.86), style: StrokeStyle(lineWidth: 3, dash: [18, 12]))
                                .frame(height: 220)

                            VStack(spacing: 12) {
                                Image(systemName: "barcode.viewfinder")
                                    .font(.system(size: 70, weight: .bold))
                                    .foregroundStyle(.white)
                                    .symbolEffect(.pulse)
                                Text("Place the bag barcode inside the frame")
                                    .font(Theme.font(.subheadline, weight: .black))
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                        }

                        Text(existingCode == nil ? "Ready to scan" : "Current code saved")
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.white)
                    }
                    .padding(24)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 330)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Manual barcode")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.muted)

                    TextField("Bag barcode", text: $code)
                        .font(Theme.font(.headline, weight: .bold))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(16)
                        .background(Color(hex: 0xF3F8FF), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                Spacer(minLength: 0)

                DriverPrimaryButton(
                    title: "Save barcode",
                    icon: "checkmark.circle.fill",
                    isDisabled: code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ) {
                    onScanned(code.trimmingCharacters(in: .whitespacesAndNewlines))
                }
            }
            .padding(20)
            .background(.white)
            .navigationTitle("Bag barcode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct DriverQRScannerSheet: View {
    let title: String
    let subtitle: String
    let navigationTitle: String
    let isVerified: Bool
    let onVerified: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var token = "FLY-HANDOFF-4821"

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Color(hex: 0x0F172A))

                    VStack(spacing: 18) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .stroke(.white.opacity(0.82), style: StrokeStyle(lineWidth: 3, dash: [16, 12]))
                                .frame(height: 250)

                            Image(systemName: "qrcode.viewfinder")
                                .font(.system(size: 74, weight: .bold))
                                .foregroundStyle(.white)
                                .symbolEffect(.pulse)
                        }

                        Text(isVerified ? "Token already verified" : "Ready to scan")
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.white)
                    }
                    .padding(24)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 360)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Manual token")
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.muted)

                    TextField("Handoff token", text: $token)
                        .font(Theme.font(.headline, weight: .bold))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(16)
                        .background(Color(hex: 0xF3F8FF), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                Spacer(minLength: 0)

                DriverPrimaryButton(
                    title: "Verify QR code",
                    icon: "checkmark.shield.fill",
                    isDisabled: token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    action: onVerified
                )
            }
            .padding(20)
            .background(.white)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

/// Customer consent + signature captured when the driver arrives at pickup.
/// Terms are presented as scannable cards; signature reuses the app canvas style.
private struct DriverConsentSheet: View {
    let onProceed: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var strokes: [[CGPoint]] = []
    @State private var activeStroke: [CGPoint] = []
    @State private var agreed = false

    private var hasSignature: Bool { !strokes.isEmpty || !activeStroke.isEmpty }
    private var canProceed: Bool { hasSignature && agreed }

    private let terms: [(icon: String, text: String)] = [
        ("battery.25", "Devices powered by lithium batteries are prohibited on board and the guest will be notified."),
        ("airplane", "The device may be denied boarding, but the guest is never denied from boarding the aircraft."),
        ("shippingbox", "SAUDIA is not responsible for shipping the device. The guest should arrange alternate or cargo shipment.")
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Please review the terms with the guest")
                                .font(Theme.font(.title3, weight: .black))
                                .foregroundStyle(.primary)
                            Text("The guest must agree before you collect their bags.")
                                .font(Theme.font(.subheadline, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }

                        VStack(spacing: 10) {
                            ForEach(terms, id: \.text) { term in
                                HStack(alignment: .top, spacing: 12) {
                                    Image(systemName: term.icon)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(Theme.brand)
                                        .frame(width: 38, height: 38)
                                        .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    Text(term.text)
                                        .font(Theme.font(.subheadline, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .padding(14)
                                .background(Color(hex: 0xF8FBFF), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                        }

                        HStack {
                            Text("Customer signature")
                                .font(Theme.font(.headline, weight: .black))
                                .foregroundStyle(.primary)
                            Spacer()
                            Button {
                                strokes.removeAll()
                                activeStroke.removeAll()
                            } label: {
                                Text("Clear")
                                    .font(Theme.font(.subheadline, weight: .bold))
                                    .foregroundStyle(hasSignature ? Theme.rejected : Theme.muted)
                            }
                            .buttonStyle(.plain)
                            .disabled(!hasSignature)
                        }

                        signatureCanvas

                        Button {
                            agreed.toggle()
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: agreed ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(agreed ? Theme.success : Theme.muted.opacity(0.5))
                                Text("By signing, the guest confirms agreement to all the terms above.")
                                    .font(Theme.font(.subheadline, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(20)
                }
                .scrollIndicators(.hidden)

                DriverPrimaryButton(
                    title: "Capture and Proceed",
                    icon: "checkmark.seal.fill",
                    isDisabled: !canProceed,
                    action: onProceed
                )
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 12)
                .background(
                    Color.white
                        .shadow(color: .black.opacity(0.06), radius: 14, x: 0, y: -4)
                        .ignoresSafeArea(edges: .bottom)
                )
            }
            .background(.white)
            .navigationTitle("Customer Consent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private var signatureCanvas: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(hex: 0xF8FBFF))
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.brand.opacity(0.18), lineWidth: 1)

            Canvas { context, _ in
                for stroke in strokes { draw(stroke, in: context) }
                draw(activeStroke, in: context)
            }

            if !hasSignature {
                VStack(spacing: 8) {
                    Image(systemName: "signature")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Theme.brand.opacity(0.42))
                    Text("Sign here")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(Theme.muted)
                }
                .allowsHitTesting(false)
            }

            VStack {
                Spacer()
                Rectangle()
                    .fill(Theme.muted.opacity(0.20))
                    .frame(height: 1)
                    .padding(.horizontal, 26)
                    .padding(.bottom, 30)
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in activeStroke.append(value.location) }
                .onEnded { _ in
                    if !activeStroke.isEmpty {
                        strokes.append(activeStroke)
                        activeStroke.removeAll()
                    }
                }
        )
    }

    private func draw(_ points: [CGPoint], in context: GraphicsContext) {
        guard points.count > 1 else { return }
        var path = Path()
        path.move(to: points[0])
        for point in points.dropFirst() { path.addLine(to: point) }
        context.stroke(path, with: .color(Theme.brand), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
    }
}

private struct DriverSignatureSheet: View {
    let title: String
    let subtitle: String
    let navigationTitle: String
    let isSigned: Bool
    let onSave: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var strokes: [[CGPoint]] = []
    @State private var activeStroke: [CGPoint] = []
    @State private var clearedSavedSignature = false

    private var canSave: Bool {
        !strokes.isEmpty || !activeStroke.isEmpty || (isSigned && !clearedSavedSignature)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                signatureCanvas

                HStack(spacing: 12) {
                    Button {
                        strokes.removeAll()
                        activeStroke.removeAll()
                        clearedSavedSignature = true
                    } label: {
                        Label(isSigned && !clearedSavedSignature && strokes.isEmpty ? "Re-sign" : "Clear", systemImage: "arrow.counterclockwise")
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(Theme.brand)
                            .frame(maxWidth: .infinity)
                            .frame(height: Theme.buttonHeight)
                            .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    DriverPrimaryButton(
                        title: "Save signature",
                        icon: "signature",
                        isDisabled: !canSave,
                        action: onSave
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(.white)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var signatureCanvas: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(hex: 0xF8FBFF))
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.brand.opacity(0.18), lineWidth: 1)

            Canvas { context, _ in
                for stroke in strokes {
                    draw(stroke, in: context)
                }
                draw(activeStroke, in: context)
            }

            if strokes.isEmpty && activeStroke.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: isSigned && !clearedSavedSignature ? "checkmark.circle.fill" : "signature")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(isSigned && !clearedSavedSignature ? Theme.success : Theme.brand.opacity(0.42))
                    Text(isSigned && !clearedSavedSignature ? "Signature saved" : "Sign here")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(isSigned && !clearedSavedSignature ? Theme.success : Theme.muted)
                }
                .allowsHitTesting(false)
            }

            VStack {
                Spacer()
                Rectangle()
                    .fill(Theme.muted.opacity(0.20))
                    .frame(height: 1)
                    .padding(.horizontal, 26)
                    .padding(.bottom, 38)
            }
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 340)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if activeStroke.isEmpty {
                        clearedSavedSignature = true
                    }
                    activeStroke.append(value.location)
                }
                .onEnded { _ in
                    if !activeStroke.isEmpty {
                        strokes.append(activeStroke)
                        activeStroke.removeAll()
                    }
                }
        )
    }

    private func draw(_ points: [CGPoint], in context: GraphicsContext) {
        guard points.count > 1 else { return }

        var path = Path()
        path.move(to: points[0])
        for point in points.dropFirst() {
            path.addLine(to: point)
        }

        context.stroke(
            path,
            with: .color(Theme.brand),
            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
        )
    }
}

private struct DriverCompleteHero: View {
    let job: DriverJob
    let bookings: [DriverBooking]
    var completedWithIssues = false

    private var accent: Color { completedWithIssues ? Theme.warning : Theme.success }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(accent.opacity(0.14))
                    Image(systemName: completedWithIssues ? "exclamationmark.triangle.fill" : "checkmark.seal.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(accent)
                        .symbolEffect(.bounce, value: true)
                }
                .frame(width: 64, height: 64)

                VStack(alignment: .leading, spacing: 6) {
                    Text(completedWithIssues ? "Job Completed with Issues" : "Delivered & verified")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text(completedWithIssues
                         ? "Delivered after a logged contact attempt. Pickup, handoff, QR, photo, and signature were recorded."
                         : "Pickup, handoff, QR, photo, and signature were recorded.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 34, height: 34)
                    .background(Theme.brand.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(job.id)
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.brand)
                    Text(job.dropoff.address)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [.white.opacity(0.86), accent.opacity(0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct DriverAttemptReportedCard: View {
    let attemptCount: Int

    private var title: String {
        "\(attemptCount) Delivery Attempt\(attemptCount == 1 ? "" : "s") Reported"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "phone.arrow.up.right.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.warning)
                .frame(width: 32, height: 32)
                .background(.white, in: Circle())

            Text(title)
                .font(Theme.font(.subheadline, weight: .bold))
                .foregroundStyle(.primary)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xFFC570), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct DriverCompletionDetails: View {
    let job: DriverJob

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Trip receipt")
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.primary)

            VStack(spacing: 0) {
                DriverUnsuccessfulReceiptRow(title: "Duration", value: "1h 38m")
                Divider().opacity(0.5)
                DriverUnsuccessfulReceiptRow(title: "Started", value: "11:10 AM")
                Divider().opacity(0.5)
                DriverUnsuccessfulReceiptRow(title: "Ended", value: "12:48 PM")
            }
        }
        .padding(20)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct DriverCompletionMetrics: View {
    let bookings: [DriverBooking]

    private var totalBags: Int {
        bookings.reduce(0) { $0 + $1.bags }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Handled today")
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.primary)

            HStack(spacing: 12) {
                DriverCompletionMetric(title: "Bookings", value: "\(bookings.count)", icon: "calendar.badge.checkmark", color: Theme.brand)
                DriverCompletionMetric(title: "Passengers", value: "5", icon: "person.2.fill", color: Theme.cyan)
            }

            HStack(spacing: 12) {
                DriverCompletionMetric(title: "Total bags", value: "\(totalBags)", icon: "suitcase.rolling.fill", color: Theme.brand)
                DriverCompletionMetric(title: "Additional bags", value: "2", icon: "plus", color: Theme.success)
            }
        }
    }
}

private struct DriverCompletionMetric: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 38, height: 38)
                .background(color.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 5) {
                Text(value)
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text(title)
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

private struct DriverBookingSummary: View {
    let bookings: [DriverBooking]
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Booking summary")
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.primary)
                        Text("\(bookings.count) bookings handled")
                            .font(Theme.font(.caption, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }

                    Spacer()

                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(.primary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(18)

            if isExpanded {
                ForEach(Array(bookings.enumerated()), id: \.element.id) { index, booking in
                    Divider().opacity(0.5)
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .font(Theme.font(.caption, weight: .black))
                            .foregroundStyle(Theme.brand)
                            .frame(width: 34, height: 34)
                            .background(Theme.brand.opacity(0.10), in: Circle())

                        VStack(alignment: .leading, spacing: 5) {
                            Text(booking.id)
                                .font(Theme.font(.subheadline, weight: .black))
                                .foregroundStyle(Theme.brand)
                            Text(booking.name)
                                .font(Theme.font(.caption, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                        }

                        Spacer()

                        Text("\(booking.bags) bags")
                            .font(Theme.font(.caption, weight: .black))
                            .foregroundStyle(Theme.brand)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Theme.brand.opacity(0.12), in: Capsule())
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 13)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private extension View {
    @ViewBuilder
    func driverScrollTransition() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollTransition(.animated.threshold(.visible(0.16))) { content, phase in
                content
                    .opacity(phase.isIdentity ? 1 : 0.72)
                    .scaleEffect(phase.isIdentity ? 1 : 0.98)
            }
        } else {
            self
        }
    }
}

// MARK: - Data

private struct DriverProofState: Hashable {
    var photo = false
    var qr = false
    var signature = false

    var completedCount: Int {
        [photo, qr, signature].filter { $0 }.count
    }
}

private struct DriverBagScanTarget: Identifiable {
    let id = UUID()
    let bagID: UUID
}

private struct DriverCollectedBag: Identifiable, Hashable {
    let id = UUID()
    var expectedCode: String? = nil
    var code: String?
    var photoCount = 0
    var isExtra = false

    var isComplete: Bool {
        code?.isEmpty == false
    }
}

enum DriverBookingDirection: Hashable {
    case doorToAirport
    case airportToDoor
}

private enum DriverQueueDecision: Hashable {
    case accepted
    case declined
}

private enum DriverQueueKind: Hashable {
    case pickup
    case dropoff

    var title: String {
        switch self {
        case .pickup: "Pickup"
        case .dropoff: "Drop-off"
        }
    }

    var icon: String {
        switch self {
        case .pickup: "shippingbox.and.arrow.backward.fill"
        case .dropoff: "mappin.and.ellipse"
        }
    }

    var tint: Color {
        switch self {
        case .pickup: Theme.brand
        case .dropoff: Theme.success
        }
    }
}

private struct DriverQueueJob: Identifiable, Hashable {
    let id: String
    let kind: DriverQueueKind
    let reference: String
    let location: String
    let bags: Int
    let window: String
    let priority: String

    static let samples: [DriverQueueJob] = [
        .init(id: "JQ-511", kind: .pickup, reference: "#511", location: "Eagles Nest desk · HDS Business Center, JLT - Dubai", bags: 2, window: "Now", priority: "High"),
        .init(id: "JQ-512", kind: .pickup, reference: "#512", location: "Terminal 1 concierge · International arrivals", bags: 3, window: "10 min", priority: "Medium"),
        .init(id: "JQ-513", kind: .dropoff, reference: "#513", location: "Desk 21 · N1 The Dome - North - Jumeirah", bags: 4, window: "18 min", priority: "High"),
        .init(id: "JQ-514", kind: .dropoff, reference: "#514", location: "Airport desk 14 · Terminal 3 departures", bags: 1, window: "25 min", priority: "Low"),
        .init(id: "JQ-515", kind: .pickup, reference: "#515", location: "Hotel lobby · Hilton Jeddah, Corniche Road", bags: 2, window: "32 min", priority: "Medium")
    ]
}

private struct DriverJob: Hashable {
    let id: String
    let title: String
    let direction: DriverBookingDirection
    let pickupContact: String
    let pickupPhone: String
    let pickupDeskName: String
    let customerName: String
    let dropoffDeskName: String
    let pnr: String
    let travelClass: String
    let pickupNote: String
    let dropoffDetailAddress: String
    let activeJobCount: Int
    let totalTaskCount: Int
    let completedTaskCount: Int
    let expectedPickupBagCount: Int
    let pickup: DriverStop
    let dropoff: DriverStop
    let bags: [DriverBag]

    var pickupRecipientLabel: String {
        direction == .doorToAirport ? "Passenger" : "Airport desk"
    }

    var pickupRecipientName: String {
        direction == .doorToAirport ? customerName : pickupDeskName
    }

    var pickupDetailTitle: String {
        direction == .doorToAirport ? "Customer location" : "Desk location"
    }

    var pickupHandoffSubtitle: String {
        direction == .doorToAirport ? "Customer pickup" : "Desk handoff"
    }

    var dropoffRecipientLabel: String {
        direction == .doorToAirport ? "Airport desk" : "Customer"
    }

    var dropoffRecipientName: String {
        direction == .doorToAirport ? dropoffDeskName : customerName
    }

    var dropoffDetailTitle: String {
        direction == .doorToAirport ? "Desk location" : "Customer address"
    }

    var dropoffHandoffSubtitle: String {
        direction == .doorToAirport ? "Airport desk handoff" : "Customer handoff"
    }

    var proofQRTitle: String {
        direction == .doorToAirport ? "Desk QR code" : "Customer QR code"
    }

    var proofQRSubtitle: String {
        direction == .doorToAirport ? "Verify the airport desk handoff token." : "Verify the customer handoff token."
    }

    var proofQRSheetTitle: String {
        direction == .doorToAirport ? "Scan desk QR" : "Scan customer QR"
    }

    var proofQRSheetSubtitle: String {
        direction == .doorToAirport ? "Place the desk handoff code inside the frame, or enter the token manually." : "Place the customer handoff code inside the frame, or enter the token manually."
    }

    var proofQRNavigationTitle: String {
        direction == .doorToAirport ? "Desk QR" : "Customer QR"
    }

    var proofSignatureTitle: String {
        direction == .doorToAirport ? "Desk agent signature" : "Customer signature"
    }

    var proofSignatureSubtitle: String {
        direction == .doorToAirport ? "Capture the receiving agent approval." : "Capture final customer approval."
    }

    var proofSignatureSheetTitle: String {
        direction == .doorToAirport ? "Desk agent signature" : "Customer signature"
    }

    var proofSignatureSheetSubtitle: String {
        direction == .doorToAirport ? "Ask the desk agent to sign inside the field, then save the signature." : "Ask the customer to sign inside the field, then save the signature."
    }

    var proofSignatureNavigationTitle: String {
        direction == .doorToAirport ? "Sign handoff" : "Sign delivery"
    }

    static func sample(for direction: DriverBookingDirection) -> DriverJob {
        switch direction {
        case .doorToAirport:
            return .doorToAirportSample
        case .airportToDoor:
            return .airportToDoorSample
        }
    }

    static let sample = doorToAirportSample

    static let doorToAirportSample = DriverJob(
        id: "JOB-2026-0931",
        title: "Door-to-airport luggage delivery",
        direction: .doorToAirport,
        pickupContact: "Mohammed Mubarak",
        pickupPhone: "+971 58 627 2193",
        pickupDeskName: "Eagles Nest",
        customerName: "Hina tariq",
        dropoffDeskName: "Desk 21",
        pnr: "AVS223211",
        travelClass: "Economy",
        pickupNote: "Please take the next exit from the 6th entrance then come straight for 2 mins then take right.",
        dropoffDetailAddress: "HDS Business Center, Cluster M, JLT - Dubai Street 1, Building 24, Appartment G32",
        activeJobCount: 5,
        totalTaskCount: 15,
        completedTaskCount: 2,
        expectedPickupBagCount: 2,
        pickup: .init(title: "Pickup location", address: "HDS Business Center, JLT - Dubai", icon: "shippingbox.and.arrow.backward.fill"),
        dropoff: .init(title: "Drop-off location", address: "N1 The Dome - North - Jumeirah", icon: "mappin.and.ellipse"),
        bags: DriverBag.samples
    )

    static let airportToDoorSample = DriverJob(
        id: "JOB-2026-0931",
        title: "Airport-to-door luggage delivery",
        direction: .airportToDoor,
        pickupContact: "Eagles Nest",
        pickupPhone: "+966 55 421 8870",
        pickupDeskName: "Eagles Nest",
        customerName: "Hina tariq",
        dropoffDeskName: "Desk 21",
        pnr: "AVS223211",
        travelClass: "Economy",
        pickupNote: "Please take the next exit from the 6th entrance then come straight for 2 mins then take right.",
        dropoffDetailAddress: "HDS Business Center, Cluster M, JLT - Dubai Street 1, Building 24, Appartment G32",
        activeJobCount: 5,
        totalTaskCount: 15,
        completedTaskCount: 2,
        expectedPickupBagCount: 2,
        pickup: .init(title: "Pickup location", address: "Terminal 1 - International", icon: "building.2.fill"),
        dropoff: .init(title: "Drop-off location", address: "HDS Business Center, Cluster M, JLT - Dubai Street 1, Building 24, Appartment G32", icon: "mappin.and.ellipse"),
        bags: DriverBag.samples
    )
}

private struct DriverStop: Hashable {
    let title: String
    let address: String
    let icon: String
}

private struct DriverBag: Identifiable, Hashable {
    let id = UUID()
    let code: String

    static let samples: [DriverBag] = [
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r")
    ]
}

private struct DriverBooking: Identifiable {
    let id: String
    let name: String
    let bags: Int

    static let samples: [DriverBooking] = [
        .init(id: "BK-2026-4821", name: "Hina Tariq", bags: 2),
        .init(id: "BK-2026-4822", name: "Omar Al-Saidi, Layla Al-Saidi", bags: 3),
        .init(id: "BK-2026-4823", name: "Lina Haddad, Yusuf Haddad", bags: 6)
    ]
}

#Preview {
    DriverFlowView {}
}

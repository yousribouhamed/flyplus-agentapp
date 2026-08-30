import SwiftUI

struct MoverFlowView: View {
    var onClose: () -> Void

    @State private var path: [MoverRoute] = []
    @State private var isOnline = true
    @State private var activeJob: MoverJob?

    private let pendingJobs = MoverJob.pendingRequests

    private var pendingCount: Int {
        activeJob == nil ? 4 : 3
    }

    var body: some View {
        NavigationStack(path: $path) {
            MoverDashboardView(
                isOnline: $isOnline,
                activeJob: activeJob,
                jobs: pendingJobs,
                incomingJob: pendingJobs.first { $0.flights.count == 1 } ?? pendingJobs.first,
                onClose: onClose,
                onAccept: { job in
                    activeJob = job
                    path.removeAll()
                },
                onActiveJob: { path.append(.activeJob) },
                onMissedBags: { path.append(.missedBags) }
            )
            .navigationDestination(for: MoverRoute.self) { route in
                switch route {
                case .missedBags:
                    MoverMissedBagsView(bags: MoverMissedBag.samples, onBack: { path.removeLast() })
                case .activeJob:
                    if let activeJob {
                        MoverActiveJobView(
                            job: activeJob,
                            onBack: { path.removeLast() },
                            onPickedUpBags: { path.append(.pickedUpBags) }
                        )
                    }
                case .pickedUpBags:
                    if let activeJob {
                        MoverPickedUpBagsView(
                            job: activeJob,
                            onBack: { path.removeLast() },
                            onComplete: {
                                self.activeJob = nil
                                path.removeAll()
                            }
                        )
                    }
                }
            }
        }
        .tint(Theme.brand)
    }
}

private enum MoverRoute: Hashable {
    case missedBags
    case activeJob
    case pickedUpBags
}

private struct MoverMissedBag: Identifiable {
    let id = UUID()
    let code: String
    let flight: String
    let reason: String
    let tint: Color
    let photoIndex: Int

    static let samples: [MoverMissedBag] = [
        .init(code: "14184915r", flight: "5W9511", reason: "Missing", tint: Theme.warning, photoIndex: 0),
        .init(code: "14184922r", flight: "5W7511", reason: "Damaged", tint: Theme.rejected, photoIndex: 1),
        .init(code: "14184930r", flight: "AH6204", reason: "Missing", tint: Theme.warning, photoIndex: 2)
    ]
}

/// Independent screen listing missed bags as photo cards (custody-style grid).
private struct MoverMissedBagsView: View {
    let bags: [MoverMissedBag]
    let onBack: () -> Void

    var body: some View {
        ZStack {
            MoverBackground()

            VStack(spacing: 0) {
                MoverNavBar(title: "Missed Bags", onBack: onBack)

                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 18) {
                        ForEach(bags) { bag in
                            MoverMissedBagTile(bag: bag)
                                .moverScrollTransition()
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 44)
                }
                .scrollBounceBehavior(.always)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct MoverMissedBagTile: View {
    let bag: MoverMissedBag

    private var photo: String { "BagPhoto\((abs(bag.photoIndex) % 5) + 1)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Color.clear
                .aspectRatio(1.15, contentMode: .fit)
                .overlay {
                    Image(photo)
                        .resizable()
                        .scaledToFill()
                        .saturation(0.7)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bag ID")
                        .font(Theme.font(.caption2, weight: .bold))
                        .foregroundStyle(Theme.muted)
                    Text(bag.code)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 4)

                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Theme.brand, in: Circle())
            }
            .padding(.top, 2)
        }
        .padding(12)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct MoverDashboardView: View {
    @Binding var isOnline: Bool
    let activeJob: MoverJob?
    let jobs: [MoverJob]
    var incomingJob: MoverJob?
    let onClose: () -> Void
    let onAccept: (MoverJob) -> Void
    let onActiveJob: () -> Void
    let onMissedBags: () -> Void

    @State private var showsIncomingJob = false
    @State private var hasAnnouncedIncoming = false
    @State private var declinedIDs: Set<String> = []
    @State private var decliningJob: MoverJob?
    @StateObject private var live = LiveUpdateCenter()

    private var visibleJobs: [MoverJob] {
        jobs.filter { !declinedIDs.contains($0.id) }
    }

    var body: some View {
        ZStack {
            MoverBackground()

            VStack(spacing: 0) {
                MoverNavBar(title: "Mover", onBack: onClose) {
                    Button(action: onMissedBags) {
                        HStack(spacing: 6) {
                            Text("Missed bags")
                                .font(Theme.font(.subheadline, weight: .black))
                            Text("\(MoverMissedBag.samples.count)")
                                .font(Theme.font(.caption2, weight: .black))
                                .foregroundStyle(.white)
                                .frame(minWidth: 20, minHeight: 20)
                                .background(Theme.warning, in: Circle())
                        }
                        .foregroundStyle(Theme.warning)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Missed bags")
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        MoverStatusCard(isOnline: $isOnline)
                            .moverScrollTransition()

                        // Realtime queue updates (only while online + on screen).
                        if let banner = live.pendingBanner {
                            LivePendingBanner(update: banner) { live.dismissPending() }
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }

                        // MARK: Active Job
                        SectionHeader(title: "Active Job", actionTitle: activeJob != nil ? "Open" : nil) {
                            if activeJob != nil { onActiveJob() }
                        }
                        .padding(.top, 2)
                        .moverScrollTransition()

                        if let activeJob {
                            MoverLiveBatchCard(job: activeJob, action: onActiveJob)
                                .moverScrollTransition()
                        } else {
                            MoverNoActiveJobCard()
                                .moverScrollTransition()
                        }

                        // MARK: Jobs — hidden while an active job is in progress so
                        // the mover focuses only on the active job.
                        if activeJob == nil {
                            SectionHeader(title: "Jobs")
                                .padding(.top, 6)
                                .moverScrollTransition()

                            if visibleJobs.isEmpty {
                                MoverRequestsEmptyState()
                                    .frame(height: 220)
                                    .moverScrollTransition()
                            } else {
                                ForEach(Array(visibleJobs.enumerated()), id: \.element.id) { index, job in
                                    MoverRequestCard(
                                        job: job,
                                        position: index + 1,
                                        onAccept: { onAccept(job) },
                                        onDecline: { decliningJob = job }
                                    )
                                    .moverScrollTransition()
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 42)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: live.pendingBanner)
        // Realtime queue updates run only while the agent is online AND this
        // Pending screen is on screen; they stop the moment either changes.
        .onAppear {
            if isOnline { live.start(scope: .pendingList, role: .mover) }
        }
        .onDisappear { live.stop() }
        .onChange(of: isOnline) { _, online in
            if online { live.start(scope: .pendingList, role: .mover) }
            else { live.stop(); live.dismissPending() }
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard !hasAnnouncedIncoming, isOnline, incomingJob != nil else { return }
            hasAnnouncedIncoming = true
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.1))
                showsIncomingJob = true
            }
        }
        .sheet(isPresented: $showsIncomingJob) {
            if let incomingJob {
                MoverIncomingJobSheet(
                    job: incomingJob,
                    onView: {
                        showsIncomingJob = false
                        onAccept(incomingJob)
                    },
                    onDismiss: { showsIncomingJob = false }
                )
                .presentationDetents([.height(360)])
                .presentationDragIndicator(.visible)
                .presentationBackground(.white)
                .presentationCornerRadius(38)
            }
        }
        .sheet(item: $decliningJob) { job in
            MoverDeclineReasonSheet(
                job: job,
                onConfirm: {
                    declinedIDs.insert(job.id)
                    decliningJob = nil
                },
                onCancel: { decliningJob = nil }
            )
            .presentationDetents([.height(470)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
    }
}

/// Top status card: mover location + online toggle.
private struct MoverStatusCard: View {
    @Binding var isOnline: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "location.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.brand)

            VStack(alignment: .leading, spacing: 2) {
                Text("Location")
                    .font(Theme.font(.caption2, weight: .black))
                    .foregroundStyle(Theme.muted)
                Text("King Abdulaziz International")
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 8)

            MoverOnlinePill(isOnline: $isOnline)
        }
        .padding(.vertical, 4)
    }
}

/// iOS-native modal that announces an incoming pickup request — the in-app
/// equivalent of the push notification a mover receives when a flight lands.
private struct MoverIncomingJobSheet: View {
    let job: MoverJob
    let onView: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                Image(systemName: "airplane.arrival")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 52, height: 52)
                    .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text("New pickup request")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("A flight just landed.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }

            VStack(spacing: 0) {
                MoverIncomingRow(label: "Flight", value: job.primaryFlight)
                Divider().opacity(0.5)
                MoverIncomingRow(label: "Arrival", value: job.primaryArrivalTime)
                Divider().opacity(0.5)
                MoverIncomingRow(label: "Bags", value: "\(job.totalBags)")
            }

            HStack(spacing: 12) {
                Button(action: onView) {
                    Text("Accept")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
                }
                .buttonStyle(.plain)

                Button(action: onDismiss) {
                    Text("Later")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 96)
                        .frame(height: Theme.buttonHeight)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct MoverIncomingRow: View {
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

private struct MoverPendingJobsView: View {
    let jobs: [MoverJob]
    let onBack: () -> Void
    let onAccept: (MoverJob) -> Void

    @State private var declinedIDs: Set<String> = []
    @State private var decliningJob: MoverJob?

    private var visibleJobs: [MoverJob] {
        jobs.filter { !declinedIDs.contains($0.id) }
    }

    var body: some View {
        ZStack {
            MoverBackground()

            VStack(spacing: 0) {
                MoverNavBar(title: "Requests", onBack: onBack) {
                    Text("\(visibleJobs.count)")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: .circle)
                }

                if visibleJobs.isEmpty {
                    MoverRequestsEmptyState()
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            ForEach(Array(visibleJobs.enumerated()), id: \.element.id) { index, job in
                                MoverRequestCard(
                                    job: job,
                                    position: index + 1,
                                    onAccept: { onAccept(job) },
                                    onDecline: { decliningJob = job }
                                )
                                .moverScrollTransition()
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
        }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $decliningJob) { job in
            MoverDeclineReasonSheet(
                job: job,
                onConfirm: {
                    declinedIDs.insert(job.id)
                    decliningJob = nil
                },
                onCancel: { decliningJob = nil }
            )
            .presentationDetents([.height(470)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
        }
    }
}

private struct MoverRequestsEmptyState: View {
    var body: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Theme.brand.opacity(0.10))
                    .frame(width: 110, height: 110)
                Image(systemName: "tray")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(Theme.brand)
            }

            VStack(spacing: 8) {
                Text("No requests right now")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("New pickup batches will appear here as soon as flights land. Stay online to receive them.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 36)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A mover must provide a valid reason to decline a job — declining without
/// one affects their performance score.
private struct MoverDeclineReasonSheet: View {
    let job: MoverJob
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @State private var selectedReason: String?

    private let reasons = [
        "Too far from my location",
        "Already handling another batch",
        "Flight/belt information unclear",
        "Bag load exceeds my capacity",
        "On a break / off shift"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Decline request")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("Select a valid reason. Declining without one affects your performance.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 8) {
                ForEach(reasons, id: \.self) { reason in
                    Button {
                        selectedReason = reason
                    } label: {
                        Text(reason)
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(selectedReason == reason ? Theme.brand : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 14)
                            .padding(.horizontal, 16)
                            .background(
                                (selectedReason == reason ? Theme.brand.opacity(0.10) : Color(hex: 0xF3F4F7)),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Theme.brand, lineWidth: selectedReason == reason ? 1.6 : 0)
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

                Button(action: onConfirm) {
                    Text("Decline")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(selectedReason == nil ? Color.primary.opacity(0.4) : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(selectedReason == nil ? Theme.muted.opacity(0.28) : Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(selectedReason == nil)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct MoverActiveJobView: View {
    let job: MoverJob
    let onBack: () -> Void
    let onPickedUpBags: () -> Void

    @State private var bags: [MoverScanBag]
    @State private var showsReportToast = false
    @State private var reportMessage = ""
    @State private var reportingBag: MoverScanBag?
    @StateObject private var live = LiveUpdateCenter()

    init(job: MoverJob, onBack: @escaping () -> Void, onPickedUpBags: @escaping () -> Void) {
        self.job = job
        self.onBack = onBack
        self.onPickedUpBags = onPickedUpBags
        _bags = State(initialValue: (0..<job.totalBags).map { index in
            MoverScanBag(code: "1418491\(5 + index)r", photoIndex: index)
        })
    }

    private var scannedCount: Int { bags.filter(\.isScanned).count }
    private var allScanned: Bool { scannedCount == bags.count && !bags.isEmpty }
    private var remaining: [MoverScanBag] { bags.filter { !$0.isScanned } }
    private var picked: [MoverScanBag] { bags.filter(\.isScanned) }

    var body: some View {
        ZStack {
            MoverBackground()

            VStack(spacing: 0) {
                MoverNavBar(title: "Arrival \(job.primaryArrivalTime)", onBack: onBack)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        MoverScanProgressHeader(scanned: scannedCount, total: bags.count)
                            .moverScrollTransition()

                        if !remaining.isEmpty {
                            MoverBagSection(
                                title: "Remaining",
                                count: remaining.count,
                                tint: Theme.brand,
                                bags: remaining,
                                onScan: scan,
                                onReportMissing: { bag in reportingBag = bag }
                            )
                        }

                        if !picked.isEmpty {
                            MoverBagSection(
                                title: "Picked-up",
                                count: picked.count,
                                tint: Theme.success,
                                bags: picked,
                                onScan: nil
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }
        }
        // Live updates run only while this Active Task is on screen.
        .onAppear { live.start(scope: .activeTask, role: .mover) }
        .onDisappear { live.stop() }
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $reportingBag) { bag in
            MoverMissingBagReasonSheet(
                bag: bag,
                onConfirm: {
                    reportingBag = nil
                    reportBag("Missing bag reported to admin")
                },
                onCancel: { reportingBag = nil }
            )
            .presentationDetents([.height(560)])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(32)
            .presentationBackground(.white)
        }
        .sheet(item: $live.activeAlert) { alert in
            LiveActiveAlertModal(
                update: alert,
                onPrimary: {
                    live.acknowledgeActive()
                    if alert.isTerminal { onBack() }
                },
                onDismiss: { live.acknowledgeActive() }
            )
            .presentationDetents([.height(alert.isTerminal ? 290 : 310)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .presentationCornerRadius(30)
            .interactiveDismissDisabled(alert.isTerminal)
        }
        .successToast(isPresented: $showsReportToast, message: reportMessage)
    }

    private func scan(_ bag: MoverScanBag) {
        guard let index = bags.firstIndex(where: { $0.id == bag.id }) else { return }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            bags[index].isScanned = true
        }
    }

    private func scanNext() {
        guard let next = remaining.first else { return }
        scan(next)
    }

    private func reportBag(_ message: String) {
        reportMessage = message
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            showsReportToast = true
        }
    }
}

private struct MoverScanBag: Identifiable {
    let id = UUID()
    let code: String
    var photoIndex: Int = 0
    var isScanned: Bool = false

    var photo: String { moverBagPhoto(photoIndex) }
}

/// Rotates through the 5 dummy bag photos so cards don't all look identical.
private func moverBagPhoto(_ index: Int) -> String {
    "BagPhoto\((abs(index) % 5) + 1)"
}

/// Compact progress header that replaces the static manifest hero — reflects
/// live scan progress as the mover taps bags at the belt.
private struct MoverScanProgressHeader: View {
    let scanned: Int
    let total: Int

    private var progress: Double {
        total == 0 ? 0 : Double(scanned) / Double(total)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                MoverProgressRing(progress: progress, title: "\(scanned)", subtitle: "of \(total)")

                VStack(alignment: .leading, spacing: 6) {
                    Text(scanned == total ? "All bags scanned" : "Scanning bags")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text(scanned == total
                         ? "Head to the check-out desk to hand off."
                         : "Tap a bag or use Scan to add it to picked-up.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            ProgressView(value: progress)
                .tint(scanned == total ? Theme.success : Theme.brand)
        }
        .padding(18)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct MoverBagSection: View {
    let title: String
    let count: Int
    let tint: Color
    let bags: [MoverScanBag]
    let onScan: ((MoverScanBag) -> Void)?
    var onReportMissing: ((MoverScanBag) -> Void)?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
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

            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(bags) { bag in
                    MoverScanBagCard(
                        bag: bag,
                        onScan: onScan,
                        onReportMissing: onReportMissing.map { report in { report(bag) } }
                    )
                    .moverScrollTransition()
                }
            }
        }
    }
}

private struct MoverScanBagCard: View {
    let bag: MoverScanBag
    let onScan: ((MoverScanBag) -> Void)?
    var onReportMissing: (() -> Void)?

    private var isScanned: Bool { bag.isScanned }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Color.clear
                .aspectRatio(1.15, contentMode: .fit)
                .overlay {
                    Image(bag.photo)
                        .resizable()
                        .scaledToFill()
                        .saturation(isScanned ? 0.65 : 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if isScanned {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(Theme.success)
                            .background(.white, in: Circle())
                            .padding(10)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if let onReportMissing {
                        Menu {
                            Button(role: .destructive, action: onReportMissing) {
                                Label("Report missing bag", systemImage: "suitcase.cart.fill.badge.minus")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 15, weight: .black))
                                .foregroundStyle(.primary)
                                .frame(width: 30, height: 30)
                                .glassEffect(.regular.interactive(), in: .circle)
                        }
                        .buttonStyle(.plain)
                        .padding(10)
                        .accessibilityLabel("Report bag")
                    }
                }

            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bag ID")
                        .font(Theme.font(.caption2, weight: .bold))
                        .foregroundStyle(Theme.muted)
                    Text(bag.code)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 4)

                if !isScanned {
                    Button {
                        onScan?(bag)
                    } label: {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Theme.brand, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Scan bag \(bag.code)")
                }
            }
            .padding(.top, 2)
        }
        .padding(12)
        .background(.white.opacity(isScanned ? 0.6 : 0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .opacity(isScanned ? 0.92 : 1)
    }
}

private struct MoverPickedUpBagsView: View {
    let job: MoverJob
    let onBack: () -> Void
    let onComplete: () -> Void

    @State private var showsMissingBagModal = false
    @State private var showsReportToast = false
    @State private var showsHandoffConfirm = false

    var body: some View {
        ZStack {
            MoverBackground()

            VStack(spacing: 0) {
                MoverNavBar(title: "Picked-up Bags", onBack: onBack)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        MoverPickedUpHero(job: job)
                            .moverScrollTransition()

                        MoverDeskCard()
                            .moverScrollTransition()

                        SectionHeader(title: "Picked-up Bags (10)")
                            .moverScrollTransition()

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 16) {
                            ForEach(Array(MoverBag.pickedUpBags.enumerated()), id: \.element.id) { index, bag in
                                MoverPickedBagTile(bag: bag, photoIndex: index)
                                    .moverScrollTransition()
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 112)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }

            if showsReportToast {
                VStack {
                    Spacer()
                    MoverReportToast()
                        .padding(.bottom, 28)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                showsHandoffConfirm = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 18, weight: .bold))
                    Text("Hand off at check-out desk")
                        .font(Theme.font(.headline, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.buttonHeight)
                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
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
        .sheet(isPresented: $showsMissingBagModal) {
            MoverMissingBagSheet(
                onReport: {
                    showsMissingBagModal = false
                    showMoverFeedback()
                },
                onDecline: {
                    showsMissingBagModal = false
                }
            )
            .presentationDetents([.height(250)])
            .presentationDragIndicator(.visible)
            .presentationBackground(Color(hex: 0xE8F2FF))
        }
        .sheet(isPresented: $showsHandoffConfirm) {
            MoverHandoffConfirmSheet(
                onConfirm: {
                    showsHandoffConfirm = false
                    onComplete()
                },
                onCancel: { showsHandoffConfirm = false }
            )
            .presentationDetents([.height(330)])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .presentationCornerRadius(38)
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: showsReportToast)
    }

    private func showMoverFeedback() {
        showsReportToast = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            showsReportToast = false
        }
    }
}

/// Native white modal confirming the desk-rep hand-off before the job is
/// released from the mover's app.
private struct MoverHandoffConfirmSheet: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Theme.brand.opacity(0.12))
                    .frame(width: 72, height: 72)
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Theme.brand)
            }
            .padding(.top, 4)

            VStack(spacing: 8) {
                Text("Desk rep scanned all bags?")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                Text("Once the rep scans the luggage barcodes, this job is removed from your app and you can take new requests.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 12) {
                Button(action: onConfirm) {
                    Text("Complete hand-off")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
                }
                .buttonStyle(.plain)

                Button(action: onCancel) {
                    Text("Cancel")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 110)
                        .frame(height: Theme.buttonHeight)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct MoverMissingBagSheet: View {
    let onReport: () -> Void
    let onDecline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Report missing bag")
                .font(Theme.font(.title3, weight: .black))
                .foregroundStyle(.primary)

            Text("This bag will move to missed bags. Only an admin can change its status after it is reported.")
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button(action: onReport) {
                    Text("Report")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: Theme.brand.opacity(0.24), radius: 18, x: 0, y: 10)
                }
                .buttonStyle(.plain)

                Button(action: onDecline) {
                    Text("Decline")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 110)
                        .frame(height: Theme.buttonHeight)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(24)
    }
}

/// Reason picker shown when a mover reports a bag as missing from the active job.
private struct MoverMissingBagReasonSheet: View {
    let bag: MoverScanBag
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @State private var selectedReason: String?

    private let reasons = [
        "Bag not arrived",
        "Bag not on belt yet",
        "Bag sent to another area",
        "Security or customs hold",
        "Tag missing / unreadable",
        "Bag damaged and held back",
        "Other"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Report missing bag")
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text("Select why bag \(bag.code) is missing. It will move to missed bags and only an admin can change its status.")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 8) {
                ForEach(reasons, id: \.self) { reason in
                    Button {
                        selectedReason = reason
                    } label: {
                        Text(reason)
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(selectedReason == reason ? Theme.brand : .primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 14)
                            .padding(.horizontal, 16)
                            .background(
                                (selectedReason == reason ? Theme.brand.opacity(0.10) : Color(hex: 0xF3F4F7)),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Theme.brand, lineWidth: selectedReason == reason ? 1.6 : 0)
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

                Button(action: onConfirm) {
                    Text("Report")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(selectedReason == nil ? Color.primary.opacity(0.4) : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: Theme.buttonHeight)
                        .background(selectedReason == nil ? Theme.muted.opacity(0.28) : Theme.brand, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(selectedReason == nil)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

private struct MoverReportToast: View {
    var body: some View {
        AppSuccessToast(message: "Report sent to admin")
    }
}

private struct MoverBackground: View {
    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            Circle()
                .fill(Theme.cyan.opacity(0.16))
                .frame(width: 260, height: 260)
                .blur(radius: 34)
                .offset(x: 130, y: -260)

            Circle()
                .fill(Theme.brand.opacity(0.10))
                .frame(width: 320, height: 320)
                .blur(radius: 42)
                .offset(x: -140, y: 220)
        }
    }
}

private struct MoverNavBar<Trailing: View>: View {
    let title: String
    let onBack: () -> Void
    @ViewBuilder var trailing: Trailing

    init(title: String, onBack: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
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

                Text(title)
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 10)

                trailing
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

private extension MoverNavBar where Trailing == EmptyView {
    init(title: String, onBack: @escaping () -> Void) {
        self.init(title: title, onBack: onBack) {
            EmptyView()
        }
    }
}

private struct MoverOnlinePill: View {
    @Binding var isOnline: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(isOnline ? "Online" : "Offline")
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(isOnline ? Theme.success : Theme.muted)

            Toggle("Mover status", isOn: $isOnline)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Theme.success)
        }
        .fixedSize()
        .accessibilityLabel(isOnline ? "Mover online" : "Mover offline")
    }
}

private struct MoverCommandCenter: View {
    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.brand, Theme.cyan],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "figure.walk.motion")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 60, height: 60)

            VStack(alignment: .leading, spacing: 4) {
                Text("Location")
                    .font(Theme.font(.caption, weight: .black))
                    .foregroundStyle(Theme.muted)
                Text("Jeddah - Saudi Arabia")
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(.primary)
            }

            Spacer()
        }
        .padding(18)
        .background(.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .shadow(color: Theme.brand.opacity(0.12), radius: 22, x: 0, y: 12)
    }
}

struct MoverMetricPill: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(Theme.font(.title3, weight: .black))
                .foregroundStyle(color)
            Text(title)
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct MoverQuickActions: View {
    let onPendingJobs: () -> Void
    let onActiveJob: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            MoverActionTile(title: "Pending", detail: "Review batches", icon: "tray.full.fill", color: Theme.brand, action: onPendingJobs)
            MoverActionTile(title: "Scan", detail: "Next bag", icon: "barcode.viewfinder", color: Theme.success, action: onActiveJob)
        }
    }
}

private struct MoverActionTile: View {
    let title: String
    let detail: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(color)
                    .frame(width: 42, height: 42)
                    .background(color.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(.white.opacity(0.64), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
}

/// Empty state for the Active Job section when the mover has no accepted job.
private struct MoverNoActiveJobCard: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "tray")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.muted)
                .frame(width: 48, height: 48)
                .background(Theme.muted.opacity(0.12), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text("No active job")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                Text("Accept a job below to start scanning bags.")
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.62), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Theme.muted.opacity(0.18), lineWidth: 1)
        )
    }
}

private struct MoverNoBatchCard: View {
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No active batch")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Accept a pending transfer to unlock scanning and bag handoff tools.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Image(systemName: "sparkles")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 42, height: 42)
                    .background(Theme.brand.opacity(0.10), in: Circle())
            }

            MoverMiniManifest()

            Button(action: action) {
                Label("Choose a batch", systemImage: "plus.circle.fill")
                    .font(Theme.font(.headline, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct MoverMiniManifest: View {
    var body: some View {
        HStack(spacing: 8) {
            ForEach(["Request", "Accept", "Scan", "Handoff"], id: \.self) { item in
                VStack(spacing: 7) {
                    Circle()
                        .fill(item == "Request" ? Theme.brand : Theme.brand.opacity(0.18))
                        .frame(width: 10, height: 10)
                    Text(item)
                        .font(Theme.font(size: 10, weight: .bold))
                        .foregroundStyle(item == "Request" ? Theme.brand : Theme.muted)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(12)
        .background(Theme.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct MoverLiveBatchCard: View {
    let job: MoverJob
    let action: () -> Void

    @State private var showsFlights = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                MoverProgressRing(progress: 0.42, title: "21", subtitle: "left")

                VStack(alignment: .leading, spacing: 6) {
                    Text("Batch in progress")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("\(job.flights.count) flights • \(job.totalBags) total bags")
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            // Collapsible flights — scales to any number of flights.
            VStack(spacing: 0) {
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        showsFlights.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "airplane")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.brand)
                        Text("Flight details")
                            .font(Theme.font(.subheadline, weight: .black))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(job.flights.count)")
                            .font(Theme.font(.caption, weight: .black))
                            .foregroundStyle(Theme.brand)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.brand.opacity(0.12), in: Capsule())
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Theme.muted)
                            .rotationEffect(.degrees(showsFlights ? 180 : 0))
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                }
                .buttonStyle(.plain)

                if showsFlights {
                    VStack(spacing: 0) {
                        ForEach(Array(job.flights.enumerated()), id: \.element.id) { index, flight in
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(flight.number)
                                        .font(Theme.font(.subheadline, weight: .black))
                                        .foregroundStyle(.primary)
                                    Text("Arrival \(flight.time)")
                                        .font(Theme.font(.caption2, weight: .bold))
                                        .foregroundStyle(Theme.muted)
                                }
                                Spacer(minLength: 8)
                                HStack(spacing: 4) {
                                    Text("\(flight.bagCount)")
                                        .font(Theme.font(.caption, weight: .black))
                                    Image(systemName: "suitcase.rolling.fill")
                                        .font(.system(size: 11, weight: .bold))
                                }
                                .foregroundStyle(Theme.brand)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 48)

                            if index < job.flights.count - 1 {
                                Divider().opacity(0.4).padding(.leading, 14)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .background(Theme.brand.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            Button(action: action) {
                HStack {
                    Text("Continue scanning")
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(Theme.font(.headline, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(height: Theme.buttonHeight)
                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct MoverQueuePreview: View {
    let jobs: [MoverJob]
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Up Next", actionTitle: "All", action: action)

            VStack(spacing: 10) {
                ForEach(jobs) { job in
                    Button(action: action) {
                        HStack(spacing: 12) {
                            Text("\(job.totalBags)")
                                .font(Theme.font(.headline, weight: .black))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Theme.brand, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(job.arrivalTimeLine)
                                    .font(Theme.font(.subheadline, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Text("Arrival Time")
                                    .font(Theme.font(.caption, weight: .semibold))
                                    .foregroundStyle(Theme.muted)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.muted)
                        }
                        .padding(12)
                        .background(.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct MoverRequestCard: View {
    let job: MoverJob
    let position: Int
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    Text(job.flights.count == 1 ? "Single-flight pickup" : "Multi-flight pickup")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 8)

                    HStack(spacing: 5) {
                        Image(systemName: "suitcase.rolling.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("\(job.totalBags)")
                            .font(Theme.font(.caption, weight: .black))
                    }
                    .foregroundStyle(Theme.brand)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.brand.opacity(0.10), in: Capsule())
                }

                MoverFlightManifest(flights: job.flights)
            }

            HStack(spacing: 12) {
                Button(action: onAccept) {
                    Text("Accept")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(
                            LinearGradient(
                                colors: [Theme.brand, Color(hex: 0x4CA4F6)],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                Button(action: onDecline) {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.rejected)
                        .frame(width: 52, height: 46)
                        .background(Theme.rejected.opacity(0.10), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Decline")
            }
        }
        .padding(16)
        .background(.white.opacity(0.76), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .shadow(color: .black.opacity(0.045), radius: 18, x: 0, y: 10)
    }
}

private struct MoverFlightManifest: View {
    let flights: [MoverFlight]

    @State private var expanded: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(flights.enumerated()), id: \.element.id) { index, flight in
                let isExpanded = expanded.contains(flight.id)

                VStack(spacing: 0) {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            if isExpanded { expanded.remove(flight.id) } else { expanded.insert(flight.id) }
                        }
                    } label: {
                        HStack(spacing: 10) {
                            VStack(spacing: 0) {
                                Rectangle()
                                    .fill(Theme.brand.opacity(0.25))
                                    .frame(width: 2)
                                    .frame(maxHeight: .infinity)
                                    .opacity(index > 0 ? 1 : 0)

                                Circle()
                                    .fill(Theme.brand)
                                    .frame(width: 9, height: 9)

                                Rectangle()
                                    .fill(Theme.brand.opacity(0.25))
                                    .frame(width: 2)
                                    .frame(maxHeight: .infinity)
                                    .opacity(index < flights.count - 1 ? 1 : 0)
                            }
                            .frame(width: 14)

                            Image(systemName: "airplane")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.brand)
                                .frame(width: 28, height: 28)
                                .background(Theme.brand.opacity(0.10), in: Circle())

                            Text(flight.time)
                                .font(Theme.font(.subheadline, weight: .black))
                                .foregroundStyle(.primary)

                            Spacer()

                            Text(flight.number)
                                .font(Theme.font(.caption, weight: .bold))
                                .foregroundStyle(.secondary)

                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .black))
                                .foregroundStyle(Theme.muted)
                                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        }
                        .frame(height: 46)
                    }
                    .buttonStyle(.plain)

                    if isExpanded {
                        HStack(spacing: 8) {
                            Image(systemName: "suitcase.rolling.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("\(flight.bagCount) bag\(flight.bagCount == 1 ? "" : "s") on this flight")
                                .font(Theme.font(.caption, weight: .black))
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Theme.brand)
                        .padding(.leading, 52)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .padding(.bottom, 8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
        }
        .padding(10)
        .background(Theme.brand.opacity(0.045), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct MoverFlightToken: View {
    let flight: MoverFlight

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "airplane")
                .font(.system(size: 11, weight: .bold))
            Text(flight.time)
                .font(Theme.font(.caption, weight: .black))
        }
        .foregroundStyle(Theme.brand)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Theme.brand.opacity(0.10), in: Capsule())
    }
}

private struct MoverManifestHero: View {
    let job: MoverJob

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 18) {
                MoverProgressRing(progress: 0.42, title: "21", subtitle: "left")

                VStack(alignment: .leading, spacing: 8) {
                    Text("Transfer manifest")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                    Text("\(job.flights.count) flights • \(job.totalBags) total bags")
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(.secondary)
                    Text("Pickup scan sequence is ready.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.success)
                }

                Spacer()
            }

            HStack(spacing: 10) {
                MoverMetricPill(title: "Bags", value: "10", color: Theme.brand)
                MoverMetricPill(title: "Picked", value: "3", color: Theme.success)
                MoverMetricPill(title: "Remain", value: "21", color: Theme.warning)
            }
        }
        .padding(18)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct MoverProgressRing: View {
    let progress: Double
    let title: String
    let subtitle: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.brand.opacity(0.12), lineWidth: 10)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    LinearGradient(colors: [Theme.brand, Theme.success], startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(title)
                    .font(Theme.font(.title3, weight: .black))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .frame(width: 86, height: 86)
    }
}

/// Guides the mover to verify the flight number and the luggage reference
/// photo before heading to the belt to find and scan matching bags.
private struct MoverBeltGuidanceCard: View {
    let job: MoverJob

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "figure.walk.motion")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 46, height: 46)
                    .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text("Head to the belt")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Match the bag to the photo, then tap to scan.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 12) {
                // Luggage reference photo to match against at the belt.
                Image(moverBagPhoto(0))
                    .resizable()
                    .scaledToFill()
                    .frame(width: 74, height: 74)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "photo.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(5)
                            .background(Theme.brand, in: Circle())
                            .padding(6)
                    }

                VStack(alignment: .leading, spacing: 8) {
                    MoverGuidanceRow(label: "Flight", value: job.flightLine)
                    MoverGuidanceRow(label: "Belt", value: "Belt 7 • Arrivals")
                }

                Spacer(minLength: 0)
            }
            .padding(12)
            .background(Theme.brand.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .padding(16)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct MoverGuidanceRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(label)
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)
                .frame(width: 42, alignment: .leading)
            Text(value)
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

private struct MoverFlightTimeline: View {
    let job: MoverJob

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Flight Timeline")

            VStack(spacing: 0) {
                ForEach(Array(job.flights.enumerated()), id: \.element.id) { index, flight in
                    HStack(spacing: 12) {
                        VStack(spacing: 0) {
                            Circle()
                                .fill(Theme.brand)
                                .frame(width: 11, height: 11)
                            if index < job.flights.count - 1 {
                                Rectangle()
                                    .fill(Theme.brand.opacity(0.18))
                                    .frame(width: 2, height: 32)
                            }
                        }
                        .frame(width: 18)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(flight.time)
                                .font(Theme.font(.headline, weight: .black))
                            Text("Arrival Time")
                                .font(Theme.font(.caption, weight: .semibold))
                                .foregroundStyle(Theme.muted)
                        }

                        Spacer()

                        Text(flight.number)
                            .font(Theme.font(.subheadline, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding(16)
            .background(.white.opacity(0.68), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
        }
    }
}

private struct MoverScanPanel: View {
    let job: MoverJob
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "bag.badge.plus.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 52, height: 52)
                    .background(Theme.brand.opacity(0.11), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Picked-up Bags")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text("3 scanned for \(job.primaryArrivalTime) arrival")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("3")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Theme.brand, in: Circle())

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(16)
            .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
        }
        .buttonStyle(.plain)
    }
}

private struct MoverPickedUpHero: View {
    let job: MoverJob

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Theme.success, Theme.cyan],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 70, height: 70)

                VStack(alignment: .leading, spacing: 7) {
                    Text("Picked-up manifest")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Text("10 bags confirmed across \(job.flights.count) flights.")
                        .font(Theme.font(.subheadline, weight: .bold))
                        .foregroundStyle(.secondary)

                    Text(job.arrivalTimeLine)
                        .font(Theme.font(.caption, weight: .black))
                        .foregroundStyle(Theme.brand)
                        .lineLimit(1)
                }

                Spacer()
            }

            HStack(spacing: 10) {
                MoverMetricPill(title: "Picked", value: "10", color: Theme.success)
                MoverMetricPill(title: "Missed", value: "3", color: Theme.warning)
            }
        }
        .padding(18)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
    }
}

private struct MoverDeskCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                Image(systemName: "deskview.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .frame(width: 50, height: 50)
                    .background(Theme.brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Check-out desk")
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.muted)
                    Text("Eagles Nest")
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                }

                Spacer()
            }

            HStack(spacing: 8) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.brand)
                Text("The desk rep scans each bag barcode to release this job from your app.")
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.brand.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(16)
        .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct MoverPickedBagTile: View {
    let bag: MoverBag
    var photoIndex: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            Color.clear
                .aspectRatio(1.1, contentMode: .fit)
                .overlay {
                    Image(moverBagPhoto(photoIndex))
                        .resizable()
                        .scaledToFill()
                        .saturation(0.65)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Theme.success)
                        .background(.white, in: Circle())
                        .padding(10)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text("Bag ID")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                Text(bag.code)
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }

            HStack(spacing: 6) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 12, weight: .bold))
                Text("Picked up")
                    .font(Theme.font(.caption, weight: .black))
            }
            .foregroundStyle(Theme.success)
        }
        .padding(12)
        .background(.white.opacity(0.66), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 260
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if rowWidth + size.width > maxWidth, rowWidth > 0 {
                totalHeight += rowHeight + spacing
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += size.width + (rowWidth == 0 ? 0 : spacing)
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: maxWidth, height: totalHeight + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

private struct MoverJob: Identifiable, Hashable {
    let id: String
    let flights: [MoverFlight]
    let totalBags: Int

    var primaryFlight: String {
        flights.first?.number ?? "5W9511"
    }

    var primaryArrivalTime: String {
        flights.first?.time ?? "12:20 AM"
    }

    var flightLine: String {
        flights.map(\.number).joined(separator: " • ")
    }

    var arrivalTimeLine: String {
        flights.map(\.time).joined(separator: " • ")
    }

    var priorityLabel: String {
        totalBags > 10 ? "High load" : "Standard"
    }

    static let accepted = MoverJob(
        id: "accepted-job",
        flights: [
            .init(number: "5W9511", time: "12:20 AM", bagCount: 6),
            .init(number: "5W7511", time: "12:20 AM", bagCount: 5),
            .init(number: "AH6204", time: "12:20 AM", bagCount: 4)
        ],
        totalBags: 15
    )

    static let pendingRequests: [MoverJob] = [
        accepted,
        .init(
            id: "pending-short",
            flights: [.init(number: "5W9511", time: "12:20 AM", bagCount: 3)],
            totalBags: 3
        ),
        .init(
            id: "pending-double",
            flights: [
                .init(number: "5W9511", time: "12:20 AM", bagCount: 4),
                .init(number: "5W9511", time: "12:20 AM", bagCount: 3)
            ],
            totalBags: 7
        )
    ]
}

private struct MoverFlight: Identifiable, Hashable {
    let id = UUID()
    let number: String
    let time: String
    var bagCount: Int = 0
}

private struct MoverBag: Identifiable {
    let id = UUID()
    let code: String

    static let remainingBags: [MoverBag] = [
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r")
    ]

    static let pickedUpBags: [MoverBag] = [
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r"),
        .init(code: "14184915r")
    ]
}

private extension View {
    func moverScrollTransition() -> some View {
        scrollTransition { content, phase in
            content
                .opacity(phase.isIdentity ? 1 : 0.78)
                .scaleEffect(phase.isIdentity ? 1 : 0.98)
        }
    }
}

#Preview {
    MoverFlowView {}
}

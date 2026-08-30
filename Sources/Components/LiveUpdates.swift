import SwiftUI
import Combine

// MARK: - Model

/// Which agent role is receiving updates — copy is tailored per role.
enum LiveRole {
    case driver, mover, checkin, checkout
}

/// Where live updates are being observed. Drives which events can arrive and
/// how aggressively they surface.
enum LiveScope {
    /// Pending Jobs / Tasks list — softer, dismissible banners.
    case pendingList
    /// An open Active Task — prominent alerts only when the task is affected.
    case activeTask
}

enum LiveSeverity {
    case info, warning, critical

    var tint: Color {
        switch self {
        case .info: Theme.brand
        case .warning: Theme.warning
        case .critical: Theme.rejected
        }
    }
}

/// Every real-time event the backend can push to the agent.
enum LiveUpdateKind: CaseIterable {
    // Pending list
    case newTask, taskRemoved, taskReassigned, taskCancelled, priorityChanged
    // Active task
    case bookingCancelled, taskStatusChanged, bookingExpired, assignmentChanged, bagStatusChanged

    var severity: LiveSeverity {
        switch self {
        case .newTask, .priorityChanged, .taskStatusChanged, .bagStatusChanged: .info
        case .taskRemoved, .taskReassigned, .assignmentChanged: .warning
        case .taskCancelled, .bookingCancelled, .bookingExpired: .critical
        }
    }

    var icon: String {
        switch self {
        case .newTask: "plus.circle.fill"
        case .taskRemoved: "minus.circle.fill"
        case .taskReassigned, .taskStatusChanged: "arrow.triangle.2.circlepath"
        case .taskCancelled, .bookingCancelled: "xmark.octagon.fill"
        case .priorityChanged: "arrow.up.arrow.down.circle.fill"
        case .bookingExpired: "clock.badge.xmark.fill"
        case .assignmentChanged: "person.2.fill"
        case .bagStatusChanged: "suitcase.rolling.fill"
        }
    }

    /// A terminal event removes the task from the agent — the active-task
    /// screen should offer to send them back to their queue.
    var isTerminal: Bool {
        switch self {
        case .taskCancelled, .bookingCancelled, .bookingExpired, .taskReassigned: true
        default: false
        }
    }

    var title: String {
        switch self {
        case .newTask: "New job assigned"
        case .taskRemoved: "Job removed"
        case .taskReassigned: "Job reassigned"
        case .taskCancelled: "Task cancelled"
        case .priorityChanged: "Queue updated"
        case .bookingCancelled: "Booking cancelled"
        case .taskStatusChanged: "Status updated"
        case .bookingExpired: "Booking expired"
        case .assignmentChanged: "Assignment changed"
        case .bagStatusChanged: "Bag status changed"
        }
    }

    func message(role: LiveRole) -> String {
        switch self {
        case .newTask:
            switch role {
            case .mover: return "A new baggage pickup was added to your queue."
            case .driver: return "A new pickup / delivery was added to your queue."
            case .checkin: return "A driver is inbound with bags for check-in."
            case .checkout: return "A mover is inbound with bags for dispatch."
            }
        case .taskRemoved: return "A job was removed from your queue."
        case .taskReassigned: return "This job was reassigned to another agent."
        case .taskCancelled: return "This task was cancelled by operations."
        case .priorityChanged: return "Job priority and order were updated."
        case .bookingCancelled:
            switch role {
            case .driver: return "The customer cancelled this booking while you were en route."
            default: return "Admin/customer cancelled this booking while the task was active."
            }
        case .taskStatusChanged:
            switch role {
            case .driver: return "Delivery/pickup status was changed by the backend."
            case .checkin, .checkout: return "Bag custody status changed."
            default: return "This task's status was changed externally."
            }
        case .bookingExpired: return "This booking expired before the task could start."
        case .assignmentChanged: return "The driver/mover/desk assignment changed."
        case .bagStatusChanged: return "A bag was marked missing/found externally."
        }
    }

    /// Label for the confirm button on the active-task alert.
    var primaryActionLabel: String { isTerminal ? "Back to jobs" : "Got it" }
}

struct LiveUpdate: Identifiable, Equatable {
    let id = UUID()
    let kind: LiveUpdateKind
    let role: LiveRole
    let reference: String

    var title: String { kind.title }
    var message: String { kind.message(role: role) }
    var severity: LiveSeverity { kind.severity }
    var isTerminal: Bool { kind.isTerminal }

    static func == (lhs: LiveUpdate, rhs: LiveUpdate) -> Bool { lhs.id == rhs.id }
}

// MARK: - Service (front-end simulation of the realtime channel)

/// Manages the realtime subscription lifecycle and surfaces updates. In a
/// production build `start`/`stop` would open/close a socket; here it drives a
/// scripted timer so the UI can be reviewed. Lifecycle is caller-controlled so
/// updates only run while: logged in + online + the relevant screen is open.
@MainActor
final class LiveUpdateCenter: ObservableObject {
    /// Prominent alert shown on an Active Task when it is affected.
    @Published var activeAlert: LiveUpdate?
    /// Soft banner shown on the Pending list when the queue changes.
    @Published var pendingBanner: LiveUpdate?

    private var role: LiveRole = .mover
    private var scope: LiveScope = .pendingList
    private var timer: Timer?
    private var isRunning = false
    private var step = 0

    /// Ordered demo scripts so reviewers see representative events.
    private let pendingScript: [LiveUpdateKind] = [.newTask, .priorityChanged, .taskReassigned, .taskCancelled]
    private let activeScript: [LiveUpdateKind] = [.taskStatusChanged, .assignmentChanged, .bagStatusChanged, .bookingCancelled]

    func start(scope: LiveScope, role: LiveRole) {
        guard !isRunning else { return }
        self.scope = scope
        self.role = role
        self.step = 0
        isRunning = true
        // First event lands a few seconds after subscribing.
        schedule(after: scope == .activeTask ? 4 : 6)
    }

    func stop() {
        isRunning = false
        timer?.invalidate()
        timer = nil
    }

    func acknowledgeActive() { activeAlert = nil }
    func dismissPending() { pendingBanner = nil }

    private func schedule(after seconds: TimeInterval) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.emit() }
        }
    }

    private func emit() {
        guard isRunning else { return }
        let script = scope == .activeTask ? activeScript : pendingScript
        let kind = script[step % script.count]
        step += 1
        let update = LiveUpdate(kind: kind, role: role, reference: "TSK-\(4100 + step)")

        withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
            if scope == .activeTask {
                activeAlert = update
            } else {
                pendingBanner = update
            }
        }

        // Terminal active-task events stop the stream (agent is leaving the task).
        if scope == .activeTask && kind.isTerminal { return }
        schedule(after: scope == .activeTask ? 12 : 9)
    }
}

// MARK: - UI

/// Focused modal for an Active Task that was affected. No "Live" badge — the
/// agent only ever sees this when their task is genuinely impacted.
struct LiveActiveAlertModal: View {
    let update: LiveUpdate
    let onPrimary: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: update.kind.icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(update.severity.tint)
                    .frame(width: 44, height: 44)
                    .background(update.severity.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(update.title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                    Text(update.message)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                Button(action: onPrimary) {
                    Text(update.kind.primaryActionLabel)
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(update.severity.tint, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)

                if !update.isTerminal {
                    Button(action: onDismiss) {
                        Text("Dismiss")
                            .font(Theme.font(.subheadline, weight: .bold))
                            .foregroundStyle(update.severity.tint)
                            .frame(width: 96)
                            .frame(height: 42)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }
}

/// Lighter, dismissible banner for the Pending list when the queue changes.
struct LivePendingBanner: View {
    let update: LiveUpdate
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: update.kind.icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(update.severity.tint)
                .frame(width: 36, height: 36)
                .background(update.severity.tint.opacity(0.14), in: Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(update.title)
                    .font(Theme.font(.subheadline, weight: .black))
                    .foregroundStyle(.primary)
                Text(update.message)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 28, height: 28)
                    .background(Theme.muted.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(update.severity.tint.opacity(0.28), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 4)
    }
}

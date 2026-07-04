import SwiftUI

// MARK: - Active Task

enum TaskStatus: String {
    case checkedIn  = "Checked In"
    case rejected   = "Rejected"
    case inTransit  = "In Transit"
    case pending    = "Pending"
    case completed  = "Completed"

    var color: Color {
        switch self {
        case .checkedIn: Theme.cyan
        case .rejected:  Theme.rejected
        case .inTransit: Theme.brand
        case .pending:   Theme.warning
        case .completed: Theme.success
        }
    }

    var icon: String {
        switch self {
        case .checkedIn: "checkmark.seal.fill"
        case .rejected:  "xmark.octagon.fill"
        case .inTransit: "shippingbox.fill"
        case .pending:   "clock.fill"
        case .completed: "checkmark.circle.fill"
        }
    }
}

/// A pickup/dropoff job assigned to the agent.
struct AgentTask: Identifiable {
    let id: String
    let title: String
    let fromIcon: String
    let toIcon: String
    let fromLabel: String
    let toLabel: String
    /// Short estimated time to completion, e.g. "18 min".
    let eta: String
    let status: TaskStatus
    /// 0...1 progress through the route, for the mini progress bar.
    let progress: Double

    static let samples: [AgentTask] = [
        .init(id: "149",  title: "Door to Airport", fromIcon: "house.fill",          toIcon: "airplane.departure", fromLabel: "Door",     toLabel: "Airport",  eta: "18 min", status: .checkedIn,  progress: 0.45),
        .init(id: "4841", title: "Airport to Door", fromIcon: "airplane.arrival",    toIcon: "house.fill",         fromLabel: "Airport",  toLabel: "Door",     eta: "—",      status: .rejected,   progress: 0.0),
        .init(id: "5012", title: "Hotel Pickup",    fromIcon: "building.2.fill",     toIcon: "airplane.departure", fromLabel: "Hotel",    toLabel: "Airport",  eta: "32 min", status: .inTransit,  progress: 0.7),
        .init(id: "5188", title: "Terminal Drop",   fromIcon: "airplane.arrival",    toIcon: "mappin.circle.fill", fromLabel: "Terminal", toLabel: "Drop-off", eta: "25 min", status: .pending,    progress: 0.15)
    ]
}

// MARK: - Service

/// One of the agent's bookable services. Mirrors the Figma "My Services" list.
struct ServiceItem: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let icon: String
    let fromIcon: String
    let toIcon: String
    let gradient: [Color]

    static let all: [ServiceItem] = [
        .init(
            title: "Check-in",
            subtitle: "Receive, dispatch, and track luggage held at airport check-in.",
            icon: "checkmark.seal.fill",
            fromIcon: "car.fill", toIcon: "airplane.departure",
            gradient: [Color(hex: 0x207CE1), Color(hex: 0x29BFFF)]
        ),
        .init(
            title: "Check-out",
            subtitle: "Receive luggage from movers and release verified bags to drivers.",
            icon: "arrowshape.turn.up.right.circle.fill",
            fromIcon: "figure.walk.motion", toIcon: "car.fill",
            gradient: [Color(hex: 0x0F8B6F), Color(hex: 0x33D6A6)]
        ),
        .init(
            title: "Driver",
            subtitle: "Airport and city rides for passengers, luggage, and assigned routes.",
            icon: "car.fill",
            fromIcon: "location.fill", toIcon: "mappin.circle.fill",
            gradient: [Color(hex: 0x0F8B6F), Color(hex: 0x33D6A6)]
        ),
        .init(
            title: "Mover",
            subtitle: "Move bags, parcels, and customer items between pickup and drop-off points.",
            icon: "figure.strengthtraining.traditional",
            fromIcon: "shippingbox.fill", toIcon: "arrow.right.circle.fill",
            gradient: [Color(hex: 0xFF7A45), Color(hex: 0xFF5038)]
        )
    ]
}

import SwiftUI

// MARK: - Luggage (searchable inventory)

/// A tracked piece of luggage, searchable by code, owner, or flight.
struct LuggageItem: Identifiable {
    let id = UUID()
    let code: String
    let owner: String
    let flight: String
    let status: TaskStatus

    static let samples: [LuggageItem] = [
        .init(code: "14184915", owner: "Hina Tariq",        flight: "BA2490", status: .checkedIn),
        .init(code: "14184916", owner: "Hina Tariq",        flight: "BA2490", status: .checkedIn),
        .init(code: "23901744", owner: "Mohammed Babikir",  flight: "SV1021", status: .inTransit),
        .init(code: "23901745", owner: "Mohammed Babikir",  flight: "SV1021", status: .pending),
        .init(code: "55012398", owner: "Ahmed Yousri",      flight: "EK0073", status: .completed),
        .init(code: "55012399", owner: "Ahmed Yousri",      flight: "EK0073", status: .rejected),
        .init(code: "71230654", owner: "Sara Al Amri",      flight: "QR1188", status: .inTransit),
        .init(code: "88345021", owner: "Lucas Moreau",      flight: "AF0455", status: .checkedIn)
    ]
}

// MARK: - Unified search result

enum SearchCategory: String, CaseIterable, Hashable {
    case jobs     = "Jobs"
    case luggage  = "Luggage"
    case services = "Services"

    var icon: String {
        switch self {
        case .jobs:     "shippingbox.fill"
        case .luggage:  "suitcase.rolling.fill"
        case .services: "square.grid.2x2.fill"
        }
    }
}

/// What kind of destination a result opens, so the home screen can route it.
enum SearchAction: Hashable {
    case openCheckIn
    case openCheckout
    case openDriver
    case openMover
    case openDriverTagging
    case none
}

struct SearchResult: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    let badge: String?
    let category: SearchCategory
    let action: SearchAction
}

// MARK: - Search engine

enum GlobalSearch {
    /// Returns every result matching `query` across jobs, luggage, and services.
    static func results(for rawQuery: String) -> [SearchResult] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return [] }

        return jobResults(query) + luggageResults(query) + serviceResults(query)
    }

    /// Suggested content shown before the user types anything.
    static func suggestions() -> [SearchResult] {
        let services = ServiceItem.all.prefix(3).map { service in
            SearchResult(
                title: service.title,
                subtitle: service.subtitle,
                icon: service.icon,
                tint: service.gradient.first ?? Theme.brand,
                badge: nil,
                category: .services,
                action: action(forService: service.title)
            )
        }

        let jobs = AgentTask.samples.prefix(2).map(result(forJob:))
        return Array(services) + jobs
    }

    // MARK: Per-source matching

    private static func jobResults(_ query: String) -> [SearchResult] {
        AgentTask.samples
            .filter {
                $0.title.lowercased().contains(query)
                || $0.id.lowercased().contains(query)
                || "id \($0.id)".contains(query)
                || $0.status.rawValue.lowercased().contains(query)
            }
            .map(result(forJob:))
    }

    private static func luggageResults(_ query: String) -> [SearchResult] {
        LuggageItem.samples
            .filter {
                $0.code.lowercased().contains(query)
                || $0.owner.lowercased().contains(query)
                || $0.flight.lowercased().contains(query)
                || $0.status.rawValue.lowercased().contains(query)
            }
            .map { bag in
                SearchResult(
                    title: "Bag \(bag.code)",
                    subtitle: "\(bag.owner) · Flight \(bag.flight)",
                    icon: "suitcase.rolling.fill",
                    tint: bag.status.color,
                    badge: bag.status.rawValue,
                    category: .luggage,
                    action: .none
                )
            }
    }

    private static func serviceResults(_ query: String) -> [SearchResult] {
        ServiceItem.all
            .filter {
                $0.title.lowercased().contains(query)
                || $0.subtitle.lowercased().contains(query)
            }
            .map { service in
                SearchResult(
                    title: service.title,
                    subtitle: service.subtitle,
                    icon: service.icon,
                    tint: service.gradient.first ?? Theme.brand,
                    badge: nil,
                    category: .services,
                    action: action(forService: service.title)
                )
            }
    }

    // MARK: Builders

    private static func result(forJob job: AgentTask) -> SearchResult {
        SearchResult(
            title: job.title,
            subtitle: "Job ID · \(job.id)",
            icon: "shippingbox.fill",
            tint: job.status.color,
            badge: job.status.rawValue,
            category: .jobs,
            action: action(forJob: job.title)
        )
    }

    private static func action(forJob title: String) -> SearchAction {
        switch title {
        case "Door to Airport": .openDriverTagging
        case "Airport to Door": .openDriver
        default:                .none
        }
    }

    private static func action(forService title: String) -> SearchAction {
        switch title {
        case "Check-in":  .openCheckIn
        case "Check-out": .openCheckout
        case "Driver":    .openDriver
        case "Mover":     .openMover
        default:          .none
        }
    }
}

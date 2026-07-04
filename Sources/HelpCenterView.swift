import SwiftUI

struct HelpCenterView: View {
    let onClose: () -> Void

    @State private var selectedTab: HelpCenterTab = .faqs
    @State private var selectedCategory: HelpCategory = .general
    @State private var searchText = ""
    @State private var expandedFAQID: UUID?

    private var filteredFAQs: [HelpFAQ] {
        HelpFAQ.all.filter { faq in
            let matchesCategory = faq.category == selectedCategory
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

            guard !query.isEmpty else {
                return matchesCategory
            }

            return matchesCategory &&
                (faq.question.localizedCaseInsensitiveContains(query) ||
                 faq.answer.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        ZStack {
            HelpBackground()

            VStack(spacing: 0) {
                HelpTopBar(onClose: onClose)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HelpHeroCard()
                            .helpScrollTransition()

                        HelpSegmentedTabs(selectedTab: $selectedTab)
                            .helpScrollTransition()

                        Group {
                            switch selectedTab {
                            case .faqs:
                                faqContent
                            case .policies:
                                policiesContent
                            case .support:
                                supportContent
                            }
                        }
                        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: selectedTab)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 44)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.always)
            }
        }
    }

    private var faqContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            HelpCategoryPicker(selectedCategory: $selectedCategory)

            HelpSearchField(text: $searchText)

            HelpQuickAnswerStrip(category: selectedCategory)

            VStack(spacing: 12) {
                ForEach(filteredFAQs) { faq in
                    HelpFAQRow(
                        faq: faq,
                        isExpanded: expandedFAQID == faq.id
                    ) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            expandedFAQID = expandedFAQID == faq.id ? nil : faq.id
                        }
                    }
                }

                if filteredFAQs.isEmpty {
                    HelpEmptyState(query: searchText)
                }
            }
        }
    }

    private var policiesContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HelpSectionTitle(title: "Operational Policies", subtitle: "Key rules agents need during luggage handoff and delivery.")

            ForEach(HelpPolicy.all) { policy in
                HelpPolicyCard(policy: policy)
                    .helpScrollTransition()
            }
        }
    }

    private var supportContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HelpSectionTitle(title: "Contact & Support", subtitle: "Escalate urgent issues or send a structured support request.")

            HelpSupportPriorityCard()
                .helpScrollTransition()

            ForEach(HelpSupportAction.all) { action in
                HelpSupportActionCard(action: action)
                    .helpScrollTransition()
            }
        }
    }
}

private struct HelpTopBar: View {
    let onClose: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                Button(action: onClose) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Help Center")
                        .font(Theme.font(.title3, weight: .black))
                        .foregroundStyle(.primary)
                    Text("FAQs, policies, and support")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

private struct HelpHeroCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "lifepreserver.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    Text("How can we help?")
                        .font(Theme.font(.title2, weight: .black))
                    Text("Find baggage service answers faster, then escalate only when an issue needs support.")
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 10) {
                HelpHeroMetric(value: "24/7", title: "Support")
                HelpHeroMetric(value: "18", title: "Answers")
                HelpHeroMetric(value: "< 2h", title: "Reply")
            }
        }
        .padding(18)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.82), lineWidth: 1)
        )
    }
}

private struct HelpHeroMetric: View {
    let value: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(Theme.brand)
            Text(title)
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Theme.brand.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct HelpSegmentedTabs: View {
    @Binding var selectedTab: HelpCenterTab

    var body: some View {
        Picker("Help section", selection: $selectedTab) {
            ForEach(HelpCenterTab.allCases) { tab in
                Label(tab.title, systemImage: tab.icon).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .tint(Theme.brand)
    }
}

private struct HelpCategoryPicker: View {
    @Binding var selectedCategory: HelpCategory

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(HelpCategory.allCases) { category in
                    Button {
                        selectedCategory = category
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: category.icon)
                                .font(.system(size: 12, weight: .bold))
                            Text(category.title)
                                .font(Theme.font(.subheadline, weight: .bold))
                        }
                        .foregroundStyle(selectedCategory == category ? .white : .primary)
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(selectedCategory == category ? Theme.brand : .white.opacity(0.68), in: Capsule())
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .buttonStyle(.plain)
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
    }
}

private struct HelpSearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.muted)

            TextField("Search answers", text: $text)
                .font(Theme.font(.body, weight: .semibold))
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 54)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.82), lineWidth: 1)
        )
    }
}

private struct HelpQuickAnswerStrip: View {
    let category: HelpCategory

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: category.icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.brand)
                .frame(width: 42, height: 42)
                .background(Theme.brand.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(category.summaryTitle)
                    .font(Theme.font(.subheadline, weight: .black))
                Text(category.summary)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.white.opacity(0.58), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

private struct HelpFAQRow: View {
    let faq: HelpFAQ
    let isExpanded: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: faq.category.icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 34, height: 34)
                        .background(Theme.brand.opacity(0.10), in: Circle())

                    VStack(alignment: .leading, spacing: 7) {
                        Text(faq.question)
                            .font(Theme.font(.body, weight: .black))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        if isExpanded {
                            Text(faq.answer)
                                .font(Theme.font(.subheadline, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.muted)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .frame(width: 28, height: 28)
                }
            }
            .padding(16)
            .background(.white.opacity(isExpanded ? 0.84 : 0.70), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(isExpanded ? Theme.brand.opacity(0.22) : .white.opacity(0.72), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct HelpPolicyCard: View {
    let policy: HelpPolicy

    var body: some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: policy.icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(policy.tint)
                .frame(width: 42, height: 42)
                .background(policy.tint.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(policy.title)
                        .font(Theme.font(.headline, weight: .black))
                    Spacer()
                    Text(policy.badge)
                        .font(Theme.font(.caption2, weight: .black))
                        .foregroundStyle(policy.tint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(policy.tint.opacity(0.12), in: Capsule())
                }

                Text(policy.summary)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct HelpSupportPriorityCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "bolt.shield.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Theme.warning, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Need urgent help?")
                        .font(Theme.font(.headline, weight: .black))
                    Text("Use priority support for live airport handoff issues, missing bags, or payment blockers.")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button(action: {}) {
                Text("Start priority request")
                    .font(Theme.font(.headline, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(Theme.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(.white.opacity(0.74), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }
}

private struct HelpSupportActionCard: View {
    let action: HelpSupportAction

    var body: some View {
        Button(action: {}) {
            HStack(spacing: 13) {
                Image(systemName: action.icon)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(action.tint)
                    .frame(width: 40, height: 40)
                    .background(action.tint.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(action.title)
                        .font(Theme.font(.body, weight: .black))
                        .foregroundStyle(.primary)
                    Text(action.subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(15)
            .background(.white.opacity(0.70), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
}

private struct HelpSectionTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.font(.title3, weight: .black))
            Text(subtitle)
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct HelpEmptyState: View {
    let query: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "questionmark.folder.fill")
                .font(.system(size: 32, weight: .bold))
                .foregroundStyle(Theme.brand.opacity(0.72))
            Text("No answers found")
                .font(Theme.font(.headline, weight: .black))
            Text("Try a different keyword or contact support for this case.")
                .font(Theme.font(.caption, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.white.opacity(0.62), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct HelpBackground: View {
    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()
            Circle()
                .fill(Theme.cyan.opacity(0.16))
                .frame(width: 260, height: 260)
                .blur(radius: 34)
                .offset(x: 140, y: -260)
            Circle()
                .fill(Theme.brand.opacity(0.08))
                .frame(width: 320, height: 320)
                .blur(radius: 42)
                .offset(x: -150, y: 260)
        }
    }
}

private enum HelpCenterTab: String, CaseIterable, Identifiable {
    case faqs
    case policies
    case support

    var id: String { rawValue }

    var title: String {
        switch self {
        case .faqs:
            "FAQs"
        case .policies:
            "Policies"
        case .support:
            "Support"
        }
    }

    var icon: String {
        switch self {
        case .faqs:
            "questionmark.circle.fill"
        case .policies:
            "doc.text.fill"
        case .support:
            "headphones"
        }
    }
}

private enum HelpCategory: String, CaseIterable, Identifiable {
    case general
    case booking
    case payments
    case luggage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general:
            "General"
        case .booking:
            "Booking"
        case .payments:
            "Payments"
        case .luggage:
            "Luggage"
        }
    }

    var icon: String {
        switch self {
        case .general:
            "sparkle.magnifyingglass"
        case .booking:
            "calendar.badge.clock"
        case .payments:
            "creditcard.fill"
        case .luggage:
            "suitcase.rolling.fill"
        }
    }

    var summaryTitle: String {
        switch self {
        case .general:
            "Most asked by agents"
        case .booking:
            "Booking changes"
        case .payments:
            "Payment guidance"
        case .luggage:
            "Bag handling rules"
        }
    }

    var summary: String {
        switch self {
        case .general:
            "Quick answers for daily Fly+ operations and customer questions."
        case .booking:
            "Use these answers when customers ask to change time, route, or service."
        case .payments:
            "Payment methods, refund expectations, and in-person payment rules."
        case .luggage:
            "Weight, size, extra bags, custody, and handoff handling."
        }
    }
}

private struct HelpFAQ: Identifiable, Hashable {
    let id = UUID()
    let category: HelpCategory
    let question: String
    let answer: String

    static let all: [HelpFAQ] = [
        .init(category: .general, question: "Is there a fee for baggage delivery?", answer: "Fees depend on distance, service type, and the number of bags. Agents should confirm the final amount in the booking details before handoff."),
        .init(category: .general, question: "Can I pay in person or is online booking mandatory?", answer: "Online payment is preferred for confirmed bookings. In-person payment is only available when the booking explicitly marks cash or desk payment as allowed."),
        .init(category: .general, question: "I booked the service but no longer need it. Can I ask for a refund?", answer: "Refund eligibility depends on the cancellation window and whether the agent has already accepted or started the task."),
        .init(category: .booking, question: "After booking, can I add additional bags or change the timings?", answer: "Customers can request changes before pickup starts. Agents should not accept unlisted bags until the booking is updated."),
        .init(category: .booking, question: "After booking, can I change my location?", answer: "Location changes are allowed only before the task starts and may affect pricing, ETA, and assigned agent availability."),
        .init(category: .booking, question: "Can the service be scheduled for a future flight?", answer: "Yes. Scheduled jobs appear in the agent queue with flight, pickup window, and handoff instructions."),
        .init(category: .payments, question: "When is the delivery fee captured?", answer: "Payment is captured according to the booking method. Agents should rely on the payment status shown in the task details."),
        .init(category: .payments, question: "What should I do if payment status is pending?", answer: "Do not dispatch luggage on a pending payment unless operations support marks the task as approved."),
        .init(category: .payments, question: "How do refunds work after cancellation?", answer: "Refunds are handled by support based on cancellation policy, payment provider, and task progress."),
        .init(category: .luggage, question: "What are the weight and size restrictions for baggage delivery?", answer: "Bags must match airline and service limits. Oversized, restricted, or undeclared items need support approval before pickup."),
        .init(category: .luggage, question: "Can customers add extra bags at handoff?", answer: "Only if the booking is updated first. Scan or record every accepted bag so custody and dispatch counts stay correct."),
        .init(category: .luggage, question: "What happens if a bag is damaged or missing?", answer: "Create an incident with photos, location, flight or desk details, and notify support before closing the task.")
    ]
}

private struct HelpPolicy: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let badge: String
    let summary: String
    let tint: Color

    static let all: [HelpPolicy] = [
        .init(icon: "checkmark.shield.fill", title: "Custody chain", badge: "Required", summary: "Every handoff needs a scan or confirmation before bags move between driver, airport, mover, and airline desk.", tint: Theme.brand),
        .init(icon: "clock.badge.exclamationmark.fill", title: "Late changes", badge: "Time-based", summary: "Route, timing, and bag count changes must be approved before the task enters active pickup or dispatch.", tint: Theme.warning),
        .init(icon: "exclamationmark.triangle.fill", title: "Restricted items", badge: "Escalate", summary: "Unlisted, oversized, damaged, or restricted luggage should be escalated before acceptance.", tint: Theme.rejected),
        .init(icon: "creditcard.trianglebadge.exclamationmark.fill", title: "Payment hold", badge: "Do not dispatch", summary: "If payment is pending or disputed, keep luggage in custody until operations support clears the booking.", tint: Theme.success)
    ]
}

private struct HelpSupportAction: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color

    static let all: [HelpSupportAction] = [
        .init(icon: "message.badge.filled.fill", title: "Chat with support", subtitle: "Best for live handoff questions", tint: Theme.brand),
        .init(icon: "phone.fill", title: "Call operations", subtitle: "Use for urgent airport issues", tint: Theme.success),
        .init(icon: "doc.badge.plus", title: "Submit support ticket", subtitle: "Attach notes, photos, and booking details", tint: Theme.warning),
        .init(icon: "envelope.fill", title: "Email support", subtitle: "For account and policy requests", tint: Theme.cyan)
    ]
}

private extension View {
    func helpScrollTransition() -> some View {
        scrollTransition { content, phase in
            content
                .opacity(phase.isIdentity ? 1 : 0.78)
                .scaleEffect(phase.isIdentity ? 1 : 0.98)
        }
    }
}

#Preview {
    HelpCenterView {}
}

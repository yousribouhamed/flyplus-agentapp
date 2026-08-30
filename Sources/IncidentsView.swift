import SwiftUI
import UIKit

struct IncidentsFlowView: View {
    var onBack: () -> Void = {}

    @State private var path: [IncidentRoute] = []
    @State private var incidents = Incident.sampleData
    @State private var filter: IncidentFilter = .all

    private var filteredIncidents: [Incident] {
        switch filter {
        case .all:
            incidents
        case .active:
            incidents.filter { $0.status == .inProgress || $0.status == .new }
        case .resolved:
            incidents.filter { $0.status == .resolved || $0.status == .closed }
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    summaryStrip
                    filterPicker
                    incidentList
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 112)
            }
            .scrollIndicators(.hidden)
            .background(Theme.canvas.ignoresSafeArea())
            .navigationDestination(for: IncidentRoute.self) { route in
                switch route {
                case .detail(let incidentID):
                    if let incident = incidents.first(where: { $0.id == incidentID }) {
                        IncidentDetailView(incident: incident)
                    }
                case .report:
                    ReportIncidentView { newIncident in
                        incidents.insert(newIncident, at: 0)
                        path.removeAll()
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                GlassCircleButton(icon: "chevron.left", action: onBack)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Incidents")
                        .font(Theme.font(.title2, weight: .black))
                        .foregroundStyle(.primary)
                    Text("Track reports, evidence and follow-ups")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }

                Spacer()

                Button {
                    path.append(.report)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Theme.brand, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Report incident")
            }
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 10) {
            IncidentMetric(title: "Active", value: "\(incidents.filter { $0.status == .inProgress || $0.status == .new }.count)", tint: Theme.warning, icon: "clock.fill")
            IncidentMetric(title: "Resolved", value: "\(incidents.filter { $0.status == .resolved }.count)", tint: Theme.success, icon: "checkmark.circle.fill")
            IncidentMetric(title: "Closed", value: "\(incidents.filter { $0.status == .closed }.count)", tint: Theme.rejected, icon: "xmark.circle.fill")
        }
        .incidentScrollTransition()
    }

    private var filterPicker: some View {
        Picker("Incident filter", selection: $filter) {
            ForEach(IncidentFilter.allCases, id: \.self) { item in
                Text(item.title).tag(item)
            }
        }
        .pickerStyle(.segmented)
        .tint(Theme.brand)
        .incidentScrollTransition()
    }

    private var incidentList: some View {
        VStack(spacing: 14) {
            ForEach(filteredIncidents) { incident in
                Button {
                    path.append(.detail(incident.id))
                } label: {
                    IncidentCard(incident: incident)
                        .incidentScrollTransition()
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct IncidentDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let incident: Incident
    @State private var comment = ""
    @State private var comments: [IncidentComment]
    @State private var previewEvidence: IncidentEvidence?

    init(incident: Incident) {
        self.incident = incident
        _comments = State(initialValue: incident.comments)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 22) {
                detailHeader
                overviewCard
                evidenceSection
                commentsSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
        .background(Theme.canvas.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $previewEvidence) { evidence in
            IncidentImageViewer(evidence: evidence) { previewEvidence = nil }
        }
    }

    private var detailHeader: some View {
        HStack(spacing: 12) {
            GlassCircleButton(icon: "chevron.left") {
                dismiss()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(incident.title)
                    .font(Theme.font(.title2, weight: .black))
                    .lineLimit(1)
                Text("\(incident.id) • \(incident.date)")
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            IncidentStatusBadge(status: incident.status)
        }
    }

    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                IncidentEvidenceThumb(evidence: incident.evidence.first ?? .placeholder)
                    .frame(width: 72, height: 72)

                VStack(alignment: .leading, spacing: 6) {
                    Text(incident.type)
                        .font(Theme.font(.headline, weight: .bold))
                    Text(incident.location)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("Incident Summary")
                    .font(Theme.font(.headline, weight: .bold))
                Text(incident.summary)
                    .font(Theme.font(.body, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Description")
                    .font(Theme.font(.headline, weight: .bold))
                Text(incident.description)
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
        .incidentScrollTransition()
    }

    private var evidenceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Evidence", actionTitle: "\(incident.evidence.count) files")
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(incident.evidence) { item in
                        Button {
                            previewEvidence = item
                        } label: {
                            IncidentEvidenceThumb(evidence: item)
                                .frame(width: 142, height: 116)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 1)
            }
            .scrollIndicators(.hidden)
        }
        .incidentScrollTransition()
    }

    private var commentsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Updates")

            VStack(spacing: 16) {
                ForEach(comments) { item in
                    IncidentCommentRow(comment: item)
                }

                HStack(spacing: 10) {
                    TextField("Add your comment", text: $comment, axis: .vertical)
                        .font(Theme.font(.subheadline, weight: .semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 46)
                        .background(Color(hex: 0xF3F6FB), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Button {
                        let trimmed = comment.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        comments.append(.init(author: "You", elapsed: "Now", message: trimmed, tint: Theme.brand))
                        comment = ""
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Theme.brand, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
            .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .glassEffect(.regular, in: .rect(cornerRadius: 24))
        }
        .incidentScrollTransition()
    }
}

private struct ReportIncidentView: View {
    @Environment(\.dismiss) private var dismiss

    let onSubmit: (Incident) -> Void

    @State private var name = "Bag lost"
    @State private var selectedType = "Type 1"
    @State private var note = ""
    @State private var attachedEvidence: [IncidentEvidence] = []

    private let incidentTypes = ["Type 1", "Type 2", "Damaged Bag", "Missing Label", "Delivery Delay"]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    formFields
                    attachmentPanel
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 128)
            }
            .scrollIndicators(.hidden)

            submitBar
        }
        .background(Theme.canvas.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var header: some View {
        HStack(spacing: 12) {
            GlassCircleButton(icon: "chevron.left") {
                dismiss()
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Report Incident")
                    .font(Theme.font(.title2, weight: .black))
                Text("Capture the issue while details are fresh")
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
    }

    private var formFields: some View {
        VStack(spacing: 14) {
            IncidentTextField(title: "Incident name", text: $name)

            Menu {
                ForEach(incidentTypes, id: \.self) { type in
                    Button(type) {
                        selectedType = type
                    }
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Incident type")
                            .font(Theme.font(.caption, weight: .bold))
                            .foregroundStyle(Theme.muted)
                        Text(selectedType)
                            .font(Theme.font(.body, weight: .bold))
                            .foregroundStyle(.primary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 16)
                .frame(height: 64)
                .background(.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 8) {
                Text("Note")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(Theme.muted)
                TextField("Describe what happened", text: $note, axis: .vertical)
                    .lineLimit(5...7)
                    .font(Theme.font(.body, weight: .semibold))
                    .padding(14)
                    .frame(minHeight: 132, alignment: .topLeading)
                    .background(.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(note.count > 200 ? Theme.rejected : Color.primary.opacity(0.08), lineWidth: 1)
                    )
                Text("\(min(note.count, 200))/200")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(note.count > 200 ? Theme.rejected : Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .incidentScrollTransition()
    }

    private var attachmentPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Evidence", actionTitle: "\(attachedEvidence.count) added")

            Menu {
                Button {
                    addEvidence()
                } label: {
                    Label("Take Picture", systemImage: "camera.fill")
                }
                Button {
                    addEvidence()
                } label: {
                    Label("Choose from Library", systemImage: "photo.on.rectangle.angled")
                }
            } label: {
                VStack(spacing: 12) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(Theme.brand)
                    Text("Add pictures")
                        .font(Theme.font(.headline, weight: .bold))
                        .foregroundStyle(Theme.brand)
                    Text("Photos help support resolve the incident faster")
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 172)
                .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Theme.brand.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [8, 7]))
                )
            }
            .buttonStyle(.plain)

            if !attachedEvidence.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(attachedEvidence) { evidence in
                            IncidentEvidenceThumb(evidence: evidence)
                                .frame(width: 112, height: 92)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .incidentScrollTransition()
    }

    private var submitBar: some View {
        VStack {
            Button {
                submit()
            } label: {
                Text("Report incident")
                    .font(Theme.font(.headline, weight: .black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: Theme.buttonHeight)
                    .background(
                        LinearGradient(colors: [Theme.brand, Color(hex: 0x4BA3FF)], startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .shadow(color: Theme.brand.opacity(0.28), radius: 18, x: 0, y: 10)
            }
            .buttonStyle(.plain)
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || note.count > 200)
            .opacity(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || note.count > 200 ? 0.55 : 1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 28)
        .background(.ultraThinMaterial)
    }

    private func addEvidence() {
        let choices: [IncidentEvidence] = [.bag, .tag, .location, .damage]
        let selected = choices[attachedEvidence.count % choices.count]
        let next = IncidentEvidence(
            title: "Photo \(attachedEvidence.count + 1)",
            icon: selected.icon,
            colors: selected.colors,
            imageName: selected.imageName
        )
        attachedEvidence.append(next)
    }

    private func submit() {
        let incident = Incident(
            id: "INC-\(Int.random(in: 2000...9999))",
            title: name,
            type: selectedType,
            date: "Today",
            location: "Agent reported",
            summary: note.isEmpty ? "New incident reported by the agent." : note,
            description: note.isEmpty ? "No additional note was provided." : note,
            status: .new,
            priority: "Medium",
            evidence: attachedEvidence.isEmpty ? [.placeholder] : attachedEvidence,
            comments: [.init(author: "Support", elapsed: "Now", message: "Incident received. We will review the evidence and follow up here.", tint: Theme.brand)]
        )
        onSubmit(incident)
    }
}

private struct IncidentMetric: View {
    let title: String
    let value: String
    let tint: Color
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tint)
            Text(value)
                .font(Theme.font(.title3, weight: .black))
            Text(title)
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}

private struct IncidentCard: View {
    let incident: Incident

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            IncidentEvidenceThumb(evidence: incident.evidence.first ?? .placeholder)
                .frame(width: 88, height: 88)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(incident.title)
                            .font(Theme.font(.headline, weight: .black))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(incident.type)
                            .font(Theme.font(.subheadline, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                    Spacer()
                    IncidentStatusBadge(status: incident.status)
                }

                Label(incident.date, systemImage: "calendar")
                    .font(Theme.font(.caption, weight: .bold))
                    .foregroundStyle(.secondary)

                Text(incident.location)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 24))
    }
}

private struct IncidentStatusBadge: View {
    let status: IncidentStatus

    var body: some View {
        Text(status.title)
            .font(Theme.font(.caption, weight: .black))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(status.color, in: Capsule())
            .lineLimit(1)
    }
}

private struct IncidentEvidenceThumb: View {
    let evidence: IncidentEvidence

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottomLeading) {
                if let imageName = evidence.imageName,
                   let url = Bundle.main.url(forResource: imageName, withExtension: nil),
                   let image = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                } else {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(LinearGradient(colors: evidence.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: proxy.size.width, height: proxy.size.height)

                    Image(systemName: evidence.icon)
                        .font(.system(size: min(proxy.size.width, proxy.size.height) * 0.34, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }
}

/// Full-screen evidence viewer: pinch to zoom, drag to pan, tap-to-reset.
private struct IncidentImageViewer: View {
    let evidence: IncidentEvidence
    let onClose: () -> Void

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            imageContent
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    SimultaneousGesture(
                        MagnificationGesture()
                            .onChanged { value in scale = min(max(lastScale * value, 1), 4) }
                            .onEnded { _ in lastScale = scale; if scale <= 1 { withAnimation(.spring) { offset = .zero; lastOffset = .zero } } },
                        DragGesture()
                            .onChanged { value in
                                guard scale > 1 else { return }
                                offset = CGSize(width: lastOffset.width + value.translation.width,
                                                height: lastOffset.height + value.translation.height)
                            }
                            .onEnded { _ in lastOffset = offset }
                    )
                )
                .onTapGesture(count: 2) {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        if scale > 1 { scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero }
                        else { scale = 2; lastScale = 2 }
                    }
                }

            VStack {
                HStack {
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Text(evidence.title)
                    .font(Theme.font(.subheadline, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
    }

    @ViewBuilder
    private var imageContent: some View {
        if let imageName = evidence.imageName,
           let url = Bundle.main.url(forResource: imageName, withExtension: nil),
           let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            ZStack {
                LinearGradient(colors: evidence.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: evidence.icon)
                    .font(.system(size: 90, weight: .bold))
                    .foregroundStyle(.white.opacity(0.92))
            }
            .aspectRatio(1, contentMode: .fit)
            .padding(40)
        }
    }
}

private struct IncidentCommentRow: View {
    let comment: IncidentComment

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(comment.tint.opacity(0.18))
                .frame(width: 38, height: 38)
                .overlay(
                    Text(String(comment.author.prefix(1)))
                        .font(Theme.font(.subheadline, weight: .black))
                        .foregroundStyle(comment.tint)
                )

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(comment.author)
                        .font(Theme.font(.subheadline, weight: .bold))
                    Text(comment.elapsed)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }

                Text(comment.message)
                    .font(Theme.font(.caption, weight: .semibold))
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Theme.brand.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            Spacer(minLength: 0)
        }
    }
}

private struct IncidentTextField: View {
    let title: String
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.font(.caption, weight: .bold))
                .foregroundStyle(Theme.muted)
            TextField(title, text: $text)
                .font(Theme.font(.body, weight: .bold))
        }
        .padding(.horizontal, 16)
        .frame(height: 64)
        .background(.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
    }
}

private enum IncidentRoute: Hashable {
    case detail(String)
    case report
}

private enum IncidentFilter: CaseIterable {
    case all, active, resolved

    var title: String {
        switch self {
        case .all: "All"
        case .active: "Active"
        case .resolved: "Resolved"
        }
    }
}

private enum IncidentStatus: String {
    case new, inProgress, resolved, closed

    var title: String {
        switch self {
        case .new: "New"
        case .inProgress: "In Progress"
        case .resolved: "Resolved"
        case .closed: "Closed"
        }
    }

    var icon: String {
        switch self {
        case .new: "sparkle"
        case .inProgress: "clock.fill"
        case .resolved: "checkmark.circle.fill"
        case .closed: "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .new: Theme.brand
        case .inProgress: Theme.warning
        case .resolved: Theme.success
        case .closed: Theme.rejected
        }
    }
}

private struct Incident: Identifiable {
    let id: String
    let title: String
    let type: String
    let date: String
    let location: String
    let summary: String
    let description: String
    let status: IncidentStatus
    let priority: String
    let evidence: [IncidentEvidence]
    let comments: [IncidentComment]

    static let sampleData: [Incident] = [
        .init(
            id: "INC-1042",
            title: "Bag lost",
            type: "Type 1",
            date: "23 Jul, 2024",
            location: "Terminal 1 • Arrival Hall",
            summary: "Passenger reported a missing bag after airport handover during a high-traffic arrival window.",
            description: "Bag lost in the airport during crowded operations. Agent checked the handover area and needs support to verify baggage movement records.",
            status: .inProgress,
            priority: "High",
            evidence: [.bag, .tag, .location],
            comments: IncidentComment.sampleData
        ),
        .init(
            id: "INC-1038",
            title: "Bag lost",
            type: "Type 1",
            date: "23 Jul, 2024",
            location: "Terminal 3 • Transfer Desk",
            summary: "Luggage claim could not be matched to the customer at transfer desk.",
            description: "Support reviewed the case and closed it after matching the bag with airport lost and found.",
            status: .closed,
            priority: "Medium",
            evidence: [.bag, .tag],
            comments: Array(IncidentComment.sampleData.dropLast())
        ),
        .init(
            id: "INC-1031",
            title: "Bag lost",
            type: "Type 1",
            date: "23 Jul, 2024",
            location: "Terminal 2 • Gate B14",
            summary: "Bag was delayed but recovered after support checked the gate storage zone.",
            description: "Evidence confirmed the bag was placed in the wrong holding lane. Case is resolved.",
            status: .resolved,
            priority: "Low",
            evidence: [.location, .bag],
            comments: [.init(author: "Support", elapsed: "2 hours ago", message: "Resolved after airport team confirmed bag location.", tint: Theme.success)]
        ),
        .init(
            id: "INC-1027",
            title: "Damaged bag",
            type: "Type 2",
            date: "22 Jul, 2024",
            location: "Customer doorstep",
            summary: "Customer reported wheel damage during delivery handoff.",
            description: "Photo evidence is attached. Support is reviewing compensation eligibility.",
            status: .inProgress,
            priority: "Medium",
            evidence: [.damage, .bag],
            comments: [.init(author: "Wafa", elapsed: "30 min ago", message: "Please add one more close-up photo of the damaged wheel.", tint: Theme.warning)]
        )
    ]
}

private struct IncidentEvidence: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let colors: [Color]
    var imageName: String? = nil

    static let placeholder = IncidentEvidence(title: "Photo", icon: "photo.fill", colors: [Theme.brand, Theme.cyan])
    static let bag = IncidentEvidence(title: "Bag", icon: "suitcase.rolling.fill", colors: [Color(hex: 0x125AC8), Color(hex: 0x29BFFF)], imageName: "incident-mac.webp")
    static let tag = IncidentEvidence(title: "Tag", icon: "tag.fill", colors: [Color(hex: 0x5B5BD6), Color(hex: 0x9D6BFF)], imageName: "incident-mac-2.webp")
    static let location = IncidentEvidence(title: "Location", icon: "mappin.and.ellipse", colors: [Color(hex: 0x23C083), Color(hex: 0x29BFFF)], imageName: "incident-burger.webp")
    static let damage = IncidentEvidence(title: "Damage", icon: "exclamationmark.triangle.fill", colors: [Color(hex: 0xFF7A45), Color(hex: 0xFF5038)], imageName: "incident-pizza.png")
}

private struct IncidentComment: Identifiable {
    let id = UUID()
    let author: String
    let elapsed: String
    let message: String
    let tint: Color

    static let sampleData: [IncidentComment] = [
        .init(author: "Zianabi", elapsed: "24 hours ago", message: "@Agent please update the luggage tag photo and airport counter note.", tint: Theme.brand),
        .init(author: "Christina", elapsed: "Yesterday", message: "Support checked the correspondence and needs the latest customer confirmation.", tint: Theme.cyan),
        .init(author: "Wafa", elapsed: "2 hours ago", message: "Please check the new note from GPS team.", tint: Theme.warning),
        .init(author: "Jamil", elapsed: "30 min ago", message: "Airport team is waiting for the next status update.", tint: Theme.success)
    ]
}

#Preview {
    IncidentsFlowView()
}

private extension View {
    func incidentScrollTransition() -> some View {
        scrollTransition { content, phase in
            content
                .opacity(phase.isIdentity ? 1 : 0.72)
                .scaleEffect(phase.isIdentity ? 1 : 0.97)
        }
    }
}

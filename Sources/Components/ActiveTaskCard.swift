import SwiftUI

/// A single Active Task card shown in the horizontal carousel.
/// Redesigned as a "journey" card: status pill, a from → to route with a
/// live position marker, and a progress + ETA footer.
struct ActiveTaskCard: View {
    let task: AgentTask

    private var accent: Color { task.status.color }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            route
        }
        .padding(18)
        .frame(width: 268, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.white)
                .shadow(color: .black.opacity(0.07), radius: 16, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(accent.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: Header — status pill + ID

    private var header: some View {
        HStack {
            Text(task.status.rawValue)
                .font(Theme.font(size: 12, weight: .black))
                .foregroundStyle(accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(accent.opacity(0.12), in: Capsule())

            Spacer(minLength: 8)
        }
    }

    // MARK: Route — from → to with live marker

    private var route: some View {
        HStack(alignment: .top, spacing: 0) {
            endpoint(icon: task.fromIcon, label: task.fromLabel, alignment: .leading)

            connector
                .frame(maxWidth: .infinity)
                .padding(.top, 22)

            endpoint(icon: task.toIcon, label: task.toLabel, alignment: .trailing)
        }
    }

    private func endpoint(icon: String, label: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 46, height: 46)
                .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            Text(label)
                .font(Theme.font(.caption, weight: .black))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .frame(width: 56)
    }

    private var connector: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let clamped = max(0, min(1, task.progress))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.08))
                    .frame(height: 3)

                Capsule()
                    .fill(accent)
                    .frame(width: max(0, width * clamped), height: 3)

                Image(systemName: "airplane")
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(accent, in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .shadow(color: accent.opacity(0.4), radius: 5, x: 0, y: 2)
                    .offset(x: max(0, min(width - 26, width * clamped - 13)))
            }
            .frame(height: 26)
        }
        .frame(height: 26)
    }

}

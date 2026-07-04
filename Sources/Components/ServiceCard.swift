import SwiftUI

/// A large gradient service card from the "My Services" list.
struct ServiceCard: View {
    let service: ServiceItem
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            cardContent
        }
        .buttonStyle(ServiceCardButtonStyle())
        .shadow(color: service.gradient.last!.opacity(0.35), radius: 16, x: 0, y: 10)
    }

    private var cardContent: some View {
        ZStack {
            LinearGradient(
                colors: service.gradient,
                startPoint: .topLeading, endPoint: .bottomTrailing
            )

            // Decorative oversized watermark glyph
            Image(systemName: service.icon)
                .font(.system(size: 150, weight: .bold))
                .foregroundStyle(.white.opacity(0.10))
                .rotationEffect(.degrees(-12))
                .offset(x: 120, y: 24)

            overlayContent
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 34)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private var overlayContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Image(systemName: service.icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .glassEffect(.regular.interactive(), in: .circle)

                Spacer()
            }

            Spacer(minLength: 30)

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(service.title)
                        .font(Theme.font(.title3, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(service.subtitle)
                        .font(Theme.font(.footnote))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 12)

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
        }
    }
}

// Scales down on press without blocking parent scroll gestures
private struct ServiceCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

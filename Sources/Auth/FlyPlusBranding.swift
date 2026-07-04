import SwiftUI

/// Flat-top hexagon used for the Fly+ brand mark.
struct Hexagon: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let points = [
            CGPoint(x: w * 0.25, y: 0),
            CGPoint(x: w * 0.75, y: 0),
            CGPoint(x: w,        y: h * 0.5),
            CGPoint(x: w * 0.75, y: h),
            CGPoint(x: w * 0.25, y: h),
            CGPoint(x: 0,        y: h * 0.5)
        ]
        var path = Path()
        path.move(to: points[0])
        points.dropFirst().forEach { path.addLine(to: $0) }
        path.closeSubpath()
        return path
    }
}

/// The Fly+ logo lockup: a gradient hexagon with diagonal "speed" stripes,
/// next to the "Fly+" wordmark.
struct FlyPlusLogo: View {
    var size: CGFloat = 64
    var showsWordmark = true

    var body: some View {
        Image("FlyPlusLogo")
            .resizable()
            .scaledToFit()
            .frame(height: size)
            .accessibilityLabel("Fly+")
    }
}

/// Large gradient capsule button matching the app's Liquid Glass language.
struct AuthPrimaryButton: View {
    let title: String
    var isLoading = false
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: Theme.buttonHeight)
        }
        .buttonStyle(.plain)
        .background(
            LinearGradient(
                colors: [Theme.brand, Color(hex: 0x5BA0F0)],
                startPoint: .leading,
                endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .glassEffect(.regular.tint(Theme.brand.opacity(0.55)).interactive(), in: .rect(cornerRadius: 18))
        .opacity(isEnabled ? 1 : 0.5)
        .disabled(!isEnabled || isLoading)
        .animation(.smooth(duration: 0.2), value: isLoading)
    }
}

/// "Powered by SGS" footer used across the auth screens.
struct PoweredBySGS: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("Powered by")
                .font(Theme.font(.subheadline, weight: .bold))
                .foregroundStyle(.primary)

            Image("SGSLogo")
                .resizable()
                .scaledToFit()
                .frame(height: 20)
        }
    }
}

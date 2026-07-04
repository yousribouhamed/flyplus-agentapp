import SwiftUI

// MARK: - Color tokens (sourced from the Figma design system)
extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red:   Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue:  Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

enum Theme {
    /// #207ce1 — primary brand blue
    static let brand        = Color(hex: 0x207CE1)
    /// #29bfff — secondary cyan (used for "Checked In")
    static let cyan         = Color(hex: 0x29BFFF)
    /// #ff5038 — destructive red (used for "Rejected")
    static let rejected     = Color(hex: 0xFF5038)
    /// #f3f8ff — app background
    static let background    = Color(hex: 0xF3F8FF)
    /// #adadad — muted text
    static let muted        = Color(hex: 0xADADAD)

    static let success      = Color(hex: 0x22C55E)
    static let warning      = Color(hex: 0xF59E0B)
    static let buttonHeight: CGFloat = 46

    /// Soft layered background gradient for the whole app.
    static var canvas: LinearGradient {
        LinearGradient(
            colors: [Color(hex: 0xF3F8FF), Color(hex: 0xE9F1FF)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .custom("InstrumentSans-Regular", size: pointSize(for: style), relativeTo: style)
            .weight(weight)
    }

    static func font(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom("InstrumentSans-Regular", fixedSize: size)
            .weight(weight)
    }

    private static func pointSize(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .headline: 17
        case .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        @unknown default: 17
        }
    }
}

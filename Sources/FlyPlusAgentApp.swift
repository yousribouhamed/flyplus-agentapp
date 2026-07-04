import SwiftUI
import CoreText

@main
struct FlyPlusAgentApp: App {
    init() {
        AppFontRegistry.registerFonts()
    }

    var body: some Scene {
        WindowGroup {
            AuthGateView()
                .font(Theme.font(.body))
        }
    }
}

private enum AppFontRegistry {
    static func registerFonts() {
        [
            "InstrumentSans-Variable",
            "InstrumentSans-Italic-Variable"
        ].forEach(registerFont)
    }

    private static func registerFont(named name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else {
            return
        }

        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }
}

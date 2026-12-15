import SwiftUI
import HidrataCore

/// Cor a partir de hex (0xRRGGBB). Cada token abaixo pode virar um Color Set no Asset Catalog
/// (Any/Dark) sem mudar quem usa `palette.xxx`.
extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

/// Tokens de cor semanticos. As telas nunca usam hex direto.
struct Palette {
    var background: Color
    var card: Color
    var border: Color
    var text: Color
    var secondaryText: Color
    var water: Color          // anel e Gotinha
    var track: Color          // trilho do anel
    var button: Color         // fundo de botao primario / texto de acao
    var buttonText: Color
    var turquoise: Color
    var gold: Color
    var coral: Color
    var forcedScheme: ColorScheme?   // tema que so existe claro ou escuro

    // Valores aprovados na previa visual (Main / Escuro).
    static let light = Palette(
        background: Color(hex: 0xF4FAFF), card: Color(hex: 0xFFFFFF), border: Color(hex: 0xD9E8F5),
        text: Color(hex: 0x0F2740), secondaryText: Color(hex: 0x4A6580),
        water: Color(hex: 0x2E9BFF), track: Color(hex: 0xD6EAFB),
        button: Color(hex: 0x1673C8), buttonText: .white,
        turquoise: Color(hex: 0x22D3C5), gold: Color(hex: 0xFFC53D), coral: Color(hex: 0xFF7A6B),
        forcedScheme: nil)

    static let dark = Palette(
        background: Color(hex: 0x0B1622), card: Color(hex: 0x14263A), border: Color(hex: 0x24405C),
        text: Color(hex: 0xEAF4FF), secondaryText: Color(hex: 0x9DB6CC),
        water: Color(hex: 0x4DB2FF), track: Color(hex: 0x1E3650),
        button: Color(hex: 0x4DB2FF), buttonText: Color(hex: 0x0B1622),
        turquoise: Color(hex: 0x22D3C5), gold: Color(hex: 0xFFD25E), coral: Color(hex: 0xFF7A6B),
        forcedScheme: nil)

    // Temas da loja (cores novas: recomendacao minha, nao vieram da previa; ver DECISOES T12).
    static let ocean = Palette(
        background: Color(hex: 0x06121F), card: Color(hex: 0x0D2236), border: Color(hex: 0x1B3A57),
        text: Color(hex: 0xE6F4FF), secondaryText: Color(hex: 0x9DB6CC),
        water: Color(hex: 0x3AA8FF), track: Color(hex: 0x12304A),
        button: Color(hex: 0x3AA8FF), buttonText: Color(hex: 0x06121F),
        turquoise: Color(hex: 0x22D3C5), gold: Color(hex: 0xFFD25E), coral: Color(hex: 0xFF7A6B),
        forcedScheme: .dark)

    static let sunset = Palette(
        background: Color(hex: 0xFFF5EC), card: Color(hex: 0xFFFFFF), border: Color(hex: 0xF4D9C4),
        text: Color(hex: 0x3B1A0B), secondaryText: Color(hex: 0x7A4A32),
        water: Color(hex: 0xFF8A3D), track: Color(hex: 0xFFE3CF),
        button: Color(hex: 0xC2410C), buttonText: .white,
        turquoise: Color(hex: 0x22D3C5), gold: Color(hex: 0xFFC53D), coral: Color(hex: 0xFF7A6B),
        forcedScheme: .light)

    static let mint = Palette(
        background: Color(hex: 0xF0FBF7), card: Color(hex: 0xFFFFFF), border: Color(hex: 0xCDEBE0),
        text: Color(hex: 0x0B2E26), secondaryText: Color(hex: 0x3F6B5F),
        water: Color(hex: 0x1FBF9A), track: Color(hex: 0xD3F3EA),
        button: Color(hex: 0x0F766E), buttonText: .white,
        turquoise: Color(hex: 0x22D3C5), gold: Color(hex: 0xFFC53D), coral: Color(hex: 0xFF7A6B),
        forcedScheme: .light)

    static func palette(forTheme id: String, scheme: ColorScheme) -> Palette {
        switch id {
        case "theme_ocean": return .ocean
        case "theme_sunset": return .sunset
        case "theme_mint": return .mint
        default: return scheme == .dark ? .dark : .light
        }
    }
}

private struct PaletteKey: EnvironmentKey { static let defaultValue = Palette.light }
extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

/// Aplica o tema equipado na raiz (cor de fundo, esquema claro/escuro e paleta no ambiente).
struct ThemedRoot<Content: View>: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) private var systemScheme
    @ViewBuilder var content: Content

    var body: some View {
        let palette = Palette.palette(forTheme: model.themeId, scheme: systemScheme)
        content
            .environment(\.palette, palette)
            .tint(palette.button)
            .preferredColorScheme(palette.forcedScheme)
            .background(palette.background.ignoresSafeArea())
    }
}

extension Font {
    /// Estilos semanticos (escalam com Dynamic Type) em fonte arredondada.
    static func hd(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded).weight(weight)
    }
}

/// Haptico ao registrar garrafa (so existe em UIKit; no-op no macOS).
enum Haptics {
    static func tap() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }
    static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}

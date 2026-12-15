import SwiftUI
import WidgetKit
import HidrataCore

/// Cores do widget (iguais as da paleta do app, claro e escuro). Duplicadas de proposito: o widget e outro
/// processo e nao importa o codigo do app.
private struct WidgetColors {
    let dark: Bool
    var water: Color { dark ? Color(hex: 0x4DB2FF) : Color(hex: 0x2E9BFF) }
    var track: Color { dark ? Color(hex: 0x1E3650) : Color(hex: 0xD6EAFB) }
    var turquoise: Color { Color(hex: 0x22D3C5) }
    var text: Color { dark ? Color(hex: 0xEAF4FF) : Color(hex: 0x0F2740) }
    var secondary: Color { dark ? Color(hex: 0x9DB6CC) : Color(hex: 0x4A6580) }
    var background: Color { dark ? Color(hex: 0x0B1622) : Color(hex: 0xF4FAFF) }
    var flame: Color { Color(hex: 0xFF7A6B) }
}

private extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

private extension View {
    /// `containerBackground` so existe no iOS 17+; antes disso o fundo e desenhado a mao.
    @ViewBuilder func widgetBackground(_ color: Color) -> some View {
        if #available(iOS 17.0, *) { containerBackground(color, for: .widget) } else { background(color) }
    }
}

/// O desenho de cada tamanho de widget. Recebe os dados e o instante (para virar o dia sozinho).
struct HidrataWidgetView: View {
    let snapshot: WidgetSnapshot?
    let date: Date
    let family: WidgetFamily
    @Environment(\.colorScheme) private var scheme

    private var colors: WidgetColors { WidgetColors(dark: scheme == .dark) }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .systemMedium: medium
            default: small
            }
        }
        .widgetBackground(colors.background)
    }

    // MARK: numeros

    private var percent: Double { snapshot?.percent(on: date) ?? 0 }
    private var percentText: String { "\(Int((percent * 100).rounded()))%" }
    private var amountText: String {
        guard let s = snapshot else { return "" }
        return "\(WidgetSnapshot.litersText(s.consumedMl(on: date))) de \(WidgetSnapshot.litersText(s.goalMl)) L"
    }
    private var remainingText: String {
        guard let s = snapshot else { return "" }
        if s.goalReached(on: date) { return "Meta batida!" }
        let n = s.bottlesRemaining(on: date)
        return n == 1 ? "Falta 1 garrafa" : "Faltam \(n) garrafas"
    }
    private var streakText: String {
        let n = snapshot?.streak(on: date) ?? 0
        return n == 0 ? "Comece sua sequência" : (n == 1 ? "1 dia seguido" : "\(n) dias seguidos")
    }

    // MARK: pecas

    private func ring(_ size: CGFloat, line: CGFloat) -> some View {
        ZStack {
            Circle().stroke(colors.track, lineWidth: line)
            Circle().trim(from: 0, to: percent)
                .stroke(percent >= 1 ? colors.turquoise : colors.water,
                        style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Image(systemName: "drop.fill").font(.system(size: size * 0.18, weight: .bold))
                    .foregroundStyle(percent >= 1 ? colors.turquoise : colors.water)
                Text(percentText).font(.system(size: size * 0.24, weight: .heavy, design: .rounded))
                    .foregroundStyle(colors.text)
                    .minimumScaleFactor(0.7).lineLimit(1)
            }
        }
        .frame(width: size, height: size)
    }

    private var empty: some View {
        VStack(spacing: 6) {
            Image(systemName: "drop.fill").font(.title2).foregroundStyle(colors.water)
            Text("Abra o Hidrata para começar")
                .font(.system(.footnote, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
                .foregroundStyle(colors.text)
        }
        .padding(8)
    }

    // MARK: tamanhos

    @ViewBuilder private var small: some View {
        if snapshot == nil { empty } else {
            VStack(spacing: 8) {
                ring(96, line: 11)
                Text(amountText)
                    .font(.system(.footnote, design: .rounded, weight: .heavy))
                    .foregroundStyle(colors.text)
                    .minimumScaleFactor(0.8).lineLimit(1)
            }
        }
    }

    @ViewBuilder private var medium: some View {
        if snapshot == nil { empty } else {
            HStack(spacing: 18) {
                ring(112, line: 12)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Hidrata").font(.system(.caption, design: .rounded, weight: .heavy))
                        .foregroundStyle(colors.secondary)
                    Text(amountText).font(.system(.title3, design: .rounded, weight: .heavy))
                        .foregroundStyle(colors.text)
                        .minimumScaleFactor(0.7).lineLimit(1)
                    Text(remainingText).font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(percent >= 1 ? colors.turquoise : colors.secondary)
                    HStack(spacing: 5) {
                        Image(systemName: "flame.fill").foregroundStyle(colors.flame)
                        Text(streakText).foregroundStyle(colors.secondary)
                    }
                    .font(.system(.caption, design: .rounded, weight: .bold))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4)
        }
    }

    // Tela de bloqueio: o sistema pinta tudo em tom unico, entao nada de cor aqui.
    @ViewBuilder private var circular: some View {
        if snapshot == nil {
            Image(systemName: "drop.fill")
        } else {
            Gauge(value: percent) {
                Image(systemName: "drop.fill")
            } currentValueLabel: {
                Text("\(Int((percent * 100).rounded()))")
            }
            .gaugeStyle(.accessoryCircularCapacity)
        }
    }

    @ViewBuilder private var rectangular: some View {
        if snapshot == nil {
            Text("Abra o Hidrata para começar").font(.footnote.weight(.bold))
        } else {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: "drop.fill")
                    Text("Hidrata").fontWeight(.heavy)
                }
                .font(.footnote)
                Text(amountText).font(.headline)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().opacity(0.3)
                        Capsule().frame(width: geo.size.width * CGFloat(percent))
                    }
                }
                .frame(height: 6)
                Text(remainingText).font(.caption2)
            }
        }
    }
}

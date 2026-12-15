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

/// Como o botao "+ garrafa" deve parecer (a acao em si e do `AddBottleControl`, que so existe na extensao).
struct AddBottleStyle {
    let compact: Bool        // true: so o "+" num circulo; false: "+ garrafa" numa pilula
    let tint: Color
    let foreground: Color
}

/// O visual do botao, sem a acao: usado pelo widget (dentro de um Button(intent:)) e pelos testes de desenho.
struct AddBottleLabel: View {
    let style: AddBottleStyle

    var body: some View {
        Group {
            if style.compact {
                Text("+").font(.system(size: 22, weight: .heavy, design: .rounded))
                    .frame(width: 32, height: 32)
            } else {
                Text("+ garrafa").font(.system(.footnote, design: .rounded, weight: .heavy))
                    .padding(.horizontal, 14).frame(height: 32)
            }
        }
        .foregroundStyle(style.foreground)
        .background(style.tint, in: Capsule())
        .accessibilityLabel("Beber uma garrafa")
    }
}

/// O desenho de cada tamanho de widget. Recebe os dados e o instante (para virar o dia sozinho) e uma funcao
/// que desenha o botao de garrafa (nos widgets da tela inicial).
struct HidrataWidgetView<AddButton: View>: View {
    let snapshot: WidgetSnapshot?
    let date: Date
    let family: WidgetFamily
    let addButton: (AddBottleStyle) -> AddButton
    @Environment(\.colorScheme) private var scheme

    private var addStyle: AddBottleStyle {
        AddBottleStyle(compact: family == .systemSmall,
                       tint: percent >= 1 ? colors.turquoise : colors.water,
                       foreground: Color(hex: 0x0F2740))
    }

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
    private var streakShort: String {
        let n = snapshot?.streak(on: date) ?? 0
        return n == 1 ? "1 dia" : "\(n) dias"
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
            VStack(spacing: 6) {
                ring(88, line: 10)
                HStack(spacing: 6) {
                    Text(amountText)
                        .font(.system(.footnote, design: .rounded, weight: .heavy))
                        .foregroundStyle(colors.text)
                        .minimumScaleFactor(0.7).lineLimit(1)
                    Spacer(minLength: 0)
                    addButton(addStyle)
                }
            }
        }
    }

    @ViewBuilder private var medium: some View {
        if snapshot == nil { empty } else {
            HStack(spacing: 18) {
                ring(112, line: 12)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Hidrata").font(.system(.caption, design: .rounded, weight: .heavy))
                            .foregroundStyle(colors.secondary)
                        Spacer(minLength: 4)
                        HStack(spacing: 4) {
                            Image(systemName: "flame.fill").foregroundStyle(colors.flame)
                            Text(streakShort).foregroundStyle(colors.secondary)
                        }
                        .font(.system(.caption, design: .rounded, weight: .bold))
                    }
                    Text(amountText).font(.system(.title3, design: .rounded, weight: .heavy))
                        .foregroundStyle(colors.text)
                        .minimumScaleFactor(0.7).lineLimit(1)
                    Text(remainingText).font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(percent >= 1 ? colors.turquoise : colors.secondary)
                    addButton(addStyle).padding(.top, 2)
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

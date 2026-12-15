import SwiftUI
import HidrataCore

struct MainView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var percentText: String { "\(Int(model.percent * 100))%" }
    private var litersText: String { Self.liters(model.consumedMl) }
    private var goalText: String { Self.liters(model.goalMl) }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header
                ring
                gotinhaCard
                drinkButton
                footer
                remindersCard
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(palette.background.ignoresSafeArea())
        .onChange(of: scenePhase) { phase in
            if phase == .active { model.refresh() }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Oi, \(model.profile?.name ?? "")!")
                .font(.hd(.title, weight: .heavy))
                .foregroundStyle(palette.text)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                Image(systemName: "flame.fill")
                Text("\(model.streak) \(model.streak == 1 ? "dia" : "dias")")
            }
            .font(.hd(.subheadline, weight: .heavy))
            .foregroundStyle(Color(hex: 0x0F2740))   // texto escuro sobre dourado nos dois temas
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(palette.gold, in: Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sequência: \(model.streak) \(model.streak == 1 ? "dia" : "dias") seguidos batendo a meta")
        }
    }

    private var ring: some View {
        ZStack {
            Circle().stroke(palette.track, lineWidth: 26)
            Circle()
                .trim(from: 0, to: model.percent)
                .stroke(model.goalReached ? palette.gold : palette.water,
                        style: StrokeStyle(lineWidth: 26, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: model.percent)
            VStack(spacing: 4) {
                Text("\(litersText) L")
                    .font(.hd(.largeTitle, weight: .heavy))
                    .foregroundStyle(palette.text)
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text("de \(goalText) L · \(percentText)")
                    .font(.hd(.callout))
                    .foregroundStyle(palette.secondaryText)
            }
            .padding(.horizontal, 36)
        }
        .frame(maxWidth: 260, maxHeight: 260)
        .aspectRatio(1, contentMode: .fit)
        .padding(13)   // metade da espessura, para o traco nao cortar
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progresso de hoje: \(litersText) de \(goalText) litros, \(percentText)")
    }

    private var gotinhaCard: some View {
        HStack(spacing: 14) {
            GotinhaView(skinId: model.skinId, cheering: model.goalReached)
                .frame(width: 48, height: 52)
            VStack(alignment: .leading, spacing: 4) {
                Text(message)
                    .font(.hd(.callout))
                    .foregroundStyle(palette.text)
                if let event = model.lastEvent, event.pointsDelta != 0 {
                    Text(Self.eventText(event))
                        .font(.hd(.footnote, weight: .heavy))
                        .foregroundStyle(palette.button)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var message: String {
        if model.goalReached { return "Meta batida! A Gotinha está radiante." }
        let n = model.bottlesRemaining
        return "Faltam \(n) \(n == 1 ? "garrafa" : "garrafas") pra bater a meta. Você consegue!"
    }

    private var drinkButton: some View {
        Button {
            model.drinkBottle()
        } label: {
            Text("+ 1 garrafa (\(model.profile?.bottleMl ?? 0) ml)")
                .font(.hd(.title2, weight: .heavy))
                .frame(maxWidth: .infinity, minHeight: 68)
                .foregroundStyle(palette.buttonText)
                .background(palette.button, in: RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Registrar uma garrafa de \(model.profile?.bottleMl ?? 0) mililitros")
        .accessibilityHint("Soma à meta de hoje e ganha pontos")
    }

    private var footer: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "star.circle.fill").foregroundStyle(palette.gold)
                Text("\(model.balance) pontos")
            }
            .font(.hd(.subheadline))
            .foregroundStyle(palette.secondaryText)
            .accessibilityElement(children: .combine)
            Spacer()
            Button("Desfazer") { model.undoBottle() }
                .font(.hd(.subheadline))
                .foregroundStyle(palette.text)
                .frame(minWidth: 44, minHeight: 44)
                .padding(.horizontal, 12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.border, lineWidth: 1))
                .disabled(model.bottles == 0)
                .opacity(model.bottles == 0 ? 0.5 : 1)
            Button("Perfil") { model.resetProfile() }
                .font(.hd(.subheadline))
                .foregroundStyle(palette.button)
                .frame(minWidth: 44, minHeight: 44)
        }
    }

    private var remindersCard: some View {
        let times = model.todayReminders
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "bell.fill").foregroundStyle(palette.button)
                Text("Lembretes de hoje")
                    .font(.hd(.subheadline, weight: .heavy))
                    .foregroundStyle(palette.text)
                Spacer(minLength: 0)
            }
            if times.isEmpty {
                Text(model.goalReached ? "Meta batida: sem mais lembretes hoje."
                                       : "Sem mais lembretes hoje. Voltam amanhã às \(Self.clock(model.wake)).")
                    .font(.hd(.footnote))
                    .foregroundStyle(palette.secondaryText)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(Array(times.enumerated()), id: \.offset) { index, date in
                        Text(date.formatted(date: .omitted, time: .shortened))
                            .font(.hd(.footnote, weight: index == 0 ? .heavy : .regular))
                            .foregroundStyle(index == 0 ? palette.buttonText : palette.text)
                            .frame(maxWidth: .infinity, minHeight: 32)
                            .background(index == 0 ? palette.button : Color.clear, in: Capsule())
                            .overlay(Capsule().stroke(palette.border, lineWidth: index == 0 ? 0 : 1))
                    }
                }
            }
            Text("Acordo às \(Self.clock(model.wake)) · durmo às \(Self.clock(model.sleep))\nO aviso toca o som da gota")
                .font(.hd(.caption))
                .foregroundStyle(palette.secondaryText)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("remindersCard")
    }

    // MARK: textos (puros, sem estado)

    /// 8:05 -> "08:05".
    static func clock(_ t: TimeOfDay) -> String { String(format: "%02d:%02d", t.hour, t.minute) }


    /// 1,5 -> "1,5"; 2,75 -> "2,75" (virgula, como no Brasil).
    static func liters(_ ml: Int) -> String {
        var text = String(format: "%.2f", Double(ml) / 1000)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        if text.isEmpty { text = "0" }
        return text.replacingOccurrences(of: ".", with: ",")
    }

    static func eventText(_ e: RewardEvent) -> String {
        var parts: [String] = []
        parts.append(e.pointsDelta > 0 ? "+\(e.pointsDelta) pontos" : "\(e.pointsDelta) pontos")
        if let m = e.milestoneReached { parts.append("\(m) dias seguidos!") }
        else if e.goalJustReached { parts.append("meta do dia!") }
        return parts.joined(separator: " · ")
    }
}

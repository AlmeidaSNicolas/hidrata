import SwiftUI
import HidrataCore

struct SetupView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.palette) private var palette
    @State private var name = ""
    @State private var height = ""
    @State private var bottleMl = 500
    @State private var wakeTime = SetupView.time(8, 0)
    @State private var sleepTime = SetupView.time(22, 0)
    @State private var errorText: String?

    /// Garrafas oferecidas (a previa aprovada mostra 300 ml, 500 ml, 750 ml e 1 L).
    private static let bottleOptions = [300, 500, 750, 1000]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                field("Como te chamo?", id: "nameField") {
                    TextField("Seu nome", text: $name)
                        .textContentType(.givenName)
                }
                field("Sua altura (em metros)", id: "heightField") {
                    TextField("Ex: 1,89", text: $height)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                }
                bottlePicker
                scheduleCard
                goalCard
                if let errorText {
                    Text(errorText)
                        .font(.hd(.callout))
                        .foregroundStyle(palette.coral)
                        .accessibilityIdentifier("errorText")
                }
                Button { save() } label: {
                    Text("Começar")
                        .font(.hd(.title3, weight: .heavy))
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .foregroundStyle(palette.buttonText)
                        .background(palette.button, in: RoundedRectangle(cornerRadius: 20))
                }
                .accessibilityIdentifier("startButton")
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(palette.background.ignoresSafeArea())
        .foregroundStyle(palette.text)
    }

    // MARK: pedacos da tela

    private var header: some View {
        HStack(spacing: 16) {
            GotinhaView(cheering: true).frame(width: 72, height: 78)
            VStack(alignment: .leading, spacing: 4) {
                Text("Vamos configurar")
                    .font(.hd(.title, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                Text("Oi! Eu sou a Gotinha.")
                    .font(.hd(.callout))
                    .foregroundStyle(palette.secondaryText)
            }
        }
    }

    private func field<Content: View>(_ label: String, id: String,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.hd(.subheadline, weight: .heavy))
            content()
                .font(.hd(.body))
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .background(palette.card, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.border))
                .accessibilityIdentifier(id)
        }
    }

    private var bottlePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sua garrafa").font(.hd(.subheadline, weight: .heavy))
            HStack(spacing: 8) {
                ForEach(Self.bottleOptions, id: \.self) { ml in
                    let selected = ml == bottleMl
                    Button { bottleMl = ml } label: {
                        Text(Self.bottleLabel(ml))
                            .font(.hd(.body, weight: .heavy))
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(selected ? palette.buttonText : palette.text)
                            .background(selected ? palette.button : palette.card,
                                        in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke(selected ? palette.button : palette.border))
                    }
                    .accessibilityLabel("Garrafa de \(Self.bottleLabel(ml))")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier("bottle-\(ml)")
                }
            }
        }
    }

    private var scheduleCard: some View {
        let wake = Self.timeOfDay(wakeTime), sleep = Self.timeOfDay(sleepTime)
        let awake = ProfileValidator.awakeMinutes(wake: wake, sleep: sleep)
        let ok = awake >= ProfileValidator.minAwakeMinutes
        return VStack(alignment: .leading, spacing: 10) {
            Text("Seu dia").font(.hd(.subheadline, weight: .heavy))
            VStack(spacing: 0) {
                timeRow("Acordo às", selection: $wakeTime, id: "wakePicker")
                Divider().overlay(palette.border)
                timeRow("Vou dormir por volta das", selection: $sleepTime, id: "sleepPicker")
            }
            .padding(.horizontal, 16)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.border))
            Text(ok
                 ? "Você fica \(awake / 60) h acordado. Vou espalhar os lembretes de água nesse tempo, todo dia."
                 : "Fique acordado por pelo menos 4 horas para eu espalhar os lembretes.")
                .font(.hd(.footnote))
                .foregroundStyle(ok ? palette.secondaryText : palette.coral)
                .accessibilityIdentifier("scheduleSummary")
        }
    }

    private func timeRow(_ label: String, selection: Binding<Date>, id: String) -> some View {
        DatePicker(label, selection: selection, displayedComponents: .hourAndMinute)
            .font(.hd(.body))
            .frame(minHeight: 52)
            .accessibilityIdentifier(id)
    }

    private var goalCard: some View {
        let goal = model.previewGoalMl(heightText: height)
        return VStack(alignment: .leading, spacing: 4) {
            Text("Sua meta diária")
                .font(.hd(.subheadline))
                .foregroundStyle(palette.secondaryText)
            if let goal {
                Text("\(MainView.liters(goal)) L")
                    .font(.hd(.largeTitle, weight: .heavy))
                    .monospacedDigit()
                    .accessibilityIdentifier("goalValue")
                Text("≈ \(Int((Double(goal) / Double(bottleMl)).rounded(.up))) garrafas de \(Self.bottleLabel(bottleMl))")
                    .font(.hd(.callout))
            } else {
                Text("Digite sua altura")
                    .font(.hd(.title3, weight: .heavy))
                    .foregroundStyle(palette.secondaryText)
                    .accessibilityIdentifier("goalValue")
            }
            Text("Estimativa pela sua altura. Não é orientação médica.")
                .font(.hd(.footnote))
                .foregroundStyle(palette.secondaryText)
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border))
        .accessibilityElement(children: .combine)
    }

    // MARK: acoes e textos

    private func save() {
        if let error = model.saveProfile(name: name, height: height, bottle: String(bottleMl),
                                       wake: Self.timeOfDay(wakeTime), sleep: Self.timeOfDay(sleepTime)) {
            errorText = Self.message(for: error)
        } else {
            errorText = nil
            NotificationScheduler.requestPermission()
        }
    }

    static func time(_ hour: Int, _ minute: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    static func timeOfDay(_ date: Date) -> TimeOfDay {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(hour: c.hour ?? 0, minute: c.minute ?? 0)
    }

    static func bottleLabel(_ ml: Int) -> String {
        ml == 1000 ? "1 L" : "\(ml) ml"
    }

    static func message(for error: ProfileError) -> String {
        switch error {
        case .emptyName: return "Digite seu nome."
        case .invalidHeightFormat: return "Altura inválida. Use algo como 1,89."
        case .heightOutOfRange: return "A altura deve estar entre 1,00 e 2,50 m."
        case .invalidBottleFormat: return "Tamanho da garrafa inválido."
        case .bottleOutOfRange: return "A garrafa deve ter entre 100 e 2000 ml."
        case .invalidSchedule: return "Os horários precisam deixar você acordado por pelo menos 4 horas."
        }
    }
}

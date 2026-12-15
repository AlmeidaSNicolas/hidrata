import SwiftUI
import HidrataCore

/// Historico: resumo, grafico dos ultimos 7 dias contra a meta e um mapa dos ultimos 30 dias.
struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.palette) private var palette

    private static let weekday: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEE"
        return f
    }()

    private static func weekdayName(_ d: Date) -> String {
        weekday.string(from: d).replacingOccurrences(of: ".", with: "")
    }

    var body: some View {
        let stats = model.historyStats
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Histórico").font(.hd(.title, weight: .heavy)).foregroundStyle(palette.text)
                        .accessibilityAddTraits(.isHeader)
                    Text("Como foi a sua água nos últimos dias.")
                        .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                }
                if stats.activeDays == 0 {
                    emptyCard
                } else {
                    summary(stats)
                }
                week
                month
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(palette.background.ignoresSafeArea())
    }

    // MARK: pecas

    private var emptyCard: some View {
        Text("Seu histórico começa a partir de hoje. Beba água e os dias aparecem aqui.")
            .font(.hd(.callout))
            .foregroundStyle(palette.secondaryText)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border, lineWidth: 1))
            .accessibilityIdentifier("emptyHistory")
    }

    private func summary(_ s: HistoryStats) -> some View {
        HStack(spacing: 10) {
            tile(value: MainView.liters(s.totalMl), unit: "L", label: "Total bebido", id: "stat-total")
            tile(value: "\(s.daysGoalReached)", unit: s.daysGoalReached == 1 ? "dia" : "dias", label: "Com meta batida", id: "stat-goal")
            tile(value: MainView.liters(s.averageMl), unit: "L", label: "Média por dia", id: "stat-average")
        }
        .fixedSize(horizontal: false, vertical: true)   // os tres cartoes com a mesma altura
    }

    private func tile(value: String, unit: String, label: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.hd(.title3, weight: .heavy)).foregroundStyle(palette.text)
                    .minimumScaleFactor(0.7).lineLimit(1)
                Text(unit).font(.hd(.caption, weight: .heavy)).foregroundStyle(palette.secondaryText)
            }
            Text(label).font(.hd(.caption)).foregroundStyle(palette.secondaryText)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.border, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value) \(unit)")
        .accessibilityIdentifier(id)
    }

    // MARK: ultimos 7 dias

    private var week: some View {
        let days = model.historyDays(7)
        let scale = max(days.map(\.consumedMl).max() ?? 0, days.map(\.goalMl).max() ?? 0, 1)
        let goal = days.last?.goalMl ?? 0
        let chartHeight: CGFloat = 150
        return VStack(alignment: .leading, spacing: 10) {
            Text("Últimos 7 dias").font(.hd(.headline, weight: .heavy)).foregroundStyle(palette.text)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 8) {
                ZStack(alignment: .bottom) {
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(days) { d in
                            RoundedRectangle(cornerRadius: 8)
                                .fill(d.goalReached ? palette.turquoise : palette.water)
                                .frame(height: max(CGFloat(d.consumedMl) / CGFloat(scale) * chartHeight, d.bottles > 0 ? 6 : 0))
                                .frame(maxWidth: .infinity)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(Self.dayLabel(d))
                        }
                    }
                    if goal > 0 {
                        Rectangle()
                            .fill(palette.secondaryText.opacity(0.6))
                            .frame(height: 1.5)
                            .offset(y: -CGFloat(goal) / CGFloat(scale) * chartHeight)
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: chartHeight, alignment: .bottom)
                HStack(spacing: 10) {
                    ForEach(days) { d in
                        Text(Self.weekdayName(d.day))
                            .font(.hd(.caption, weight: .heavy))
                            .foregroundStyle(palette.secondaryText)
                            .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
                HStack(spacing: 14) {
                    legend(palette.turquoise, "Meta batida")
                    legend(palette.water, "Abaixo da meta")
                    if goal > 0 { legend(palette.secondaryText.opacity(0.6), "Meta de hoje") }
                }
            }
            .padding(16)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border, lineWidth: 1))
            .accessibilityIdentifier("weekChart")
        }
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(text).font(.hd(.caption2)).foregroundStyle(palette.secondaryText)
        }
    }

    private static func dayLabel(_ d: DayRecord) -> String {
        let name = weekdayName(d.day)
        if d.bottles == 0 { return "\(name): nada registrado" }
        let drank = MainView.liters(d.consumedMl)
        return d.goalReached ? "\(name): \(drank) L, meta batida" : "\(name): \(drank) L, abaixo da meta"
    }

    // MARK: ultimos 30 dias

    private var month: some View {
        let days = model.historyDays(30)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 10)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Últimos 30 dias").font(.hd(.headline, weight: .heavy)).foregroundStyle(palette.text)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 10) {
                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(days) { d in
                        RoundedRectangle(cornerRadius: 5)
                            .fill(d.goalReached ? palette.turquoise : (d.bottles > 0 ? palette.water.opacity(0.55) : palette.track))
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(days.filter(\.goalReached).count) dias com meta batida nos últimos 30")
                HStack(spacing: 14) {
                    legend(palette.turquoise, "Meta")
                    legend(palette.water.opacity(0.55), "Bebeu um pouco")
                    legend(palette.track, "Nada")
                }
            }
            .padding(16)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border, lineWidth: 1))
            .accessibilityIdentifier("monthGrid")
        }
    }
}

import SwiftUI
import HidrataCore

/// Conquistas: o que ja foi desbloqueado e quanto falta para o resto. Nao rendem pontos.
struct AchievementsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.palette) private var palette

    var body: some View {
        let all = model.achievements
        let done = all.filter(\.unlocked).count
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Conquistas").font(.hd(.title, weight: .heavy)).foregroundStyle(palette.text)
                        .accessibilityAddTraits(.isHeader)
                    Text("\(done) de \(all.count) conquistadas")
                        .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                        .accessibilityIdentifier("achievementsCount")
                }
                .padding(.bottom, 4)
                ForEach(all) { card($0) }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(palette.background.ignoresSafeArea())
    }

    private func card(_ a: Achievement) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(a.unlocked ? palette.gold : palette.track)
                Image(systemName: a.unlocked ? a.def.symbol : "lock.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(a.unlocked ? Color(hex: 0x0F2740) : palette.secondaryText)
            }
            .frame(width: 48, height: 48)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(a.def.name).font(.hd(.callout, weight: .heavy)).foregroundStyle(palette.text)
                Text(a.def.detail).font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                if a.unlocked {
                    Label("Conquistada", systemImage: "checkmark.circle.fill")
                        .font(.hd(.caption, weight: .heavy))
                        .foregroundStyle(palette.turquoise)
                } else {
                    ProgressView(value: a.progress)
                        .tint(palette.water)
                        .accessibilityHidden(true)
                    Text(a.progressText).font(.hd(.caption)).foregroundStyle(palette.secondaryText)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(a.unlocked ? palette.gold : palette.border, lineWidth: a.unlocked ? 2 : 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(a.def.name). \(a.def.detail) \(a.unlocked ? "Conquistada." : a.progressText)")
        .accessibilityIdentifier("ach-\(a.def.id)")
    }
}

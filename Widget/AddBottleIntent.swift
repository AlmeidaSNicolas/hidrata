import AppIntents
import SwiftUI
import WidgetKit
import HidrataCore

/// Toque no "+ garrafa" do widget. Roda dentro da extensao (nao abre o app): como so o app mexe no
/// progresso do dia, o toque vai para a fila `PendingBottles` no Keychain compartilhado. O widget ja
/// mostra a garrafa somada e o app lanca de verdade (pontos, meta, historico) na proxima vez que abrir.
@available(iOS 17.0, *)
struct AddBottleIntent: AppIntent {
    static var title: LocalizedStringResource = "Beber uma garrafa"
    static var description = IntentDescription("Soma uma garrafa de água ao dia de hoje.")

    func perform() async throws -> some IntentResult {
        PendingBottles.append(Date(), to: KeychainStorage())
        WidgetCenter.shared.reloadTimelines(ofKind: "HidrataToday")
        return .result()
    }
}

/// O botao do widget: `Button(intent:)` so existe no iOS 17+; antes disso o widget fica sem o botao.
struct AddBottleControl: View {
    let style: AddBottleStyle

    var body: some View {
        if #available(iOS 17.0, *) {
            Button(intent: AddBottleIntent()) { AddBottleLabel(style: style) }
                .buttonStyle(.plain)
        }
    }
}

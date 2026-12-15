import SwiftUI
import HidrataCore

struct SetupView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.palette) private var palette
    @State private var name = ""
    @State private var height = ""
    @State private var bottle = "500"
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 16) {
                        GotinhaView(cheering: true).frame(width: 72, height: 78)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Vamos configurar").font(.hd(.title2, weight: .heavy))
                            Text("Oi! Eu sou a Gotinha.").font(.hd(.callout)).foregroundStyle(palette.secondaryText)
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                Section("Seu perfil") {
                    TextField("Nome", text: $name)
                    TextField("Altura em metros (ex: 1,89)", text: $height)
                        #if os(iOS)
                        .keyboardType(.decimalPad)
                        #endif
                    TextField("Garrafa em ml (ex: 500)", text: $bottle)
                        #if os(iOS)
                        .keyboardType(.numberPad)
                        #endif
                }
                if let errorText {
                    Text(errorText).font(.hd(.callout)).foregroundStyle(palette.coral)
                }
                Section {
                    Text("Meta estimada pela sua altura. Não é orientação médica.")
                        .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                }
                Button { save() } label: {
                    Text("Começar")
                        .font(.hd(.title3, weight: .heavy))
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .foregroundStyle(palette.buttonText)
                }
                .listRowBackground(palette.button)
            }
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .foregroundStyle(palette.text)
            .navigationTitle("Configuração")
        }
    }

    private func save() {
        if let error = model.saveProfile(name: name, height: height, bottle: bottle) {
            errorText = Self.message(for: error)
        } else {
            errorText = nil
            NotificationScheduler.requestPermission()
        }
    }

    static func message(for error: ProfileError) -> String {
        switch error {
        case .emptyName: return "Digite seu nome."
        case .invalidHeightFormat: return "Altura invalida. Use algo como 1,89."
        case .heightOutOfRange: return "A altura deve estar entre 1,00 e 2,50 m."
        case .invalidBottleFormat: return "Tamanho da garrafa invalido. Use so numeros (ml)."
        case .bottleOutOfRange: return "A garrafa deve ter entre 100 e 2000 ml."
        }
    }
}

import SwiftUI
import HidrataCore

@main
struct HidrataApp: App {
    @StateObject private var model = AppModel()

    init() { ForegroundNotificationDelegate.install() }

    var body: some Scene {
        WindowGroup {
            ThemedRoot {
                if model.profile == nil {
                    SetupView()
                } else {
                    RootTabs()
                }
            }
            .environmentObject(model)
        }
    }
}

struct RootTabs: View {
    var body: some View {
        TabView {
            MainView()
                .tabItem { Label("Hoje", systemImage: "drop.fill") }
            HabitsView()
                .tabItem { Label("Hábitos", systemImage: "checkmark.circle.fill") }
            HistoryView()
                .tabItem { Label("Histórico", systemImage: "chart.bar.fill") }
            AchievementsView()
                .tabItem { Label("Conquistas", systemImage: "trophy.fill") }
            ShopView()
                .tabItem { Label("Loja", systemImage: "bag.fill") }
        }
    }
}

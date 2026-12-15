import WidgetKit
import SwiftUI
import HidrataCore

struct HidrataEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

/// Le o resumo que o app grava no grupo compartilhado. Gera duas entradas: agora e a meia-noite,
/// para o anel zerar na virada do dia mesmo que o app nao seja aberto.
struct HidrataProvider: TimelineProvider {
    private func load() -> WidgetSnapshot? {
        WidgetSnapshot.load(from: KeychainStorage())
    }

    func placeholder(in context: Context) -> HidrataEntry {
        HidrataEntry(date: Date(), snapshot: .sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (HidrataEntry) -> Void) {
        completion(HidrataEntry(date: Date(), snapshot: context.isPreview ? .sample() : load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HidrataEntry>) -> Void) {
        let now = Date()
        let snapshot = load()
        let midnight = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) ?? now.addingTimeInterval(86400)
        let entries = [HidrataEntry(date: now, snapshot: snapshot), HidrataEntry(date: midnight, snapshot: snapshot)]
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }
}

struct HidrataEntryView: View {
    let entry: HidrataEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        HidrataWidgetView(snapshot: entry.snapshot, date: entry.date, family: family)
    }
}

struct HidrataTodayWidget: Widget {
    let kind = "HidrataToday"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HidrataProvider()) { entry in
            HidrataEntryView(entry: entry)
        }
        .configurationDisplayName("Água de hoje")
        .description("Quanto você já bebeu hoje e quanto falta para a meta.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

@main
struct HidrataWidgets: WidgetBundle {
    var body: some Widget {
        HidrataTodayWidget()
    }
}

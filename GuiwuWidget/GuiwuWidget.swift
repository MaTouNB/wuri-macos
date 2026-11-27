import SwiftUI
import WidgetKit

struct GuiwuWidgetEntry: TimelineEntry {
    let date: Date
    let content: WidgetDisplayContent
}

struct GuiwuWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> GuiwuWidgetEntry {
        GuiwuWidgetEntry(
            date: .now,
            content: .item(
                Item(
                    name: "MacBook Pro",
                    priceInCents: 12_999_00,
                    purchaseDate: sampleDate,
                    category: .computer,
                    iconName: "laptopcomputer"
                )
            )
        )
    }

    func getSnapshot(
        in context: Context,
        completion: @escaping (GuiwuWidgetEntry) -> Void
    ) {
        completion(entry(at: .now))
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<GuiwuWidgetEntry>) -> Void
    ) {
        let now = Date()
        let entry = entry(at: now)

        let nextMidnight = Calendar.current.nextDate(
            after: now,
            matching: DateComponents(hour: 0, minute: 0, second: 2),
            matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(86_400)

        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }

    private func entry(at date: Date) -> GuiwuWidgetEntry {
        let selection = WidgetSelectionStore.load()
        return GuiwuWidgetEntry(
            date: date,
            content: WidgetContentResolver.resolve(
                configuredID: selection?.id,
                configuredName: selection?.name
            ) {
                try ItemRepository().load()
            }
        )
    }

    private var sampleDate: Date {
        Calendar.current.date(byAdding: .day, value: -499, to: .now) ?? .now
    }
}

struct GuiwuWidgetView: View {
    let entry: GuiwuWidgetEntry

    var body: some View {
        Group {
            switch entry.content {
            case .item(let item):
                itemView(item)
            case .empty:
                messageView(
                    title: "添加一件物品",
                    message: "打开物日开始记录",
                    systemImage: "shippingbox"
                )
            case .missing(let name):
                messageView(
                    title: "物品已删除",
                    message: name.isEmpty ? "请重新选择" : "\(name) · 请重新选择",
                    systemImage: "questionmark.folder"
                )
            }
        }
        .containerBackground(for: .widget) {
            Color(nsColor: .windowBackgroundColor)
        }
        .widgetURL(widgetURL)
    }

    private func itemView(_ item: Item) -> some View {
        let days = CostCalculator.usageDays(for: item, on: entry.date)
        let dailyCost = CostCalculator.dailyCost(for: item, on: entry.date)

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                ItemIconView(iconName: item.iconName, accent: item.accent, size: 24)
                Text(item.name)
                    .font(.headline)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(GuiwuFormatting.currency(dailyCost))
                .font(.system(.title, design: .rounded, weight: .bold))
                .minimumScaleFactor(0.68)
                .lineLimit(1)

            Text("每天")
                .font(.caption)
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            Text(item.isInService ? "已持有 \(days) 天" : "已停用 · \(days) 天")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func messageView(
        title: String,
        message: String,
        systemImage: String
    ) -> some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var widgetURL: URL? {
        guard case .item(let item) = entry.content else { return nil }
        return URL(string: "guiwu://item/\(item.id.uuidString)")
    }
}

struct GuiwuWidget: Widget {
    // Keep the original kind so existing desktop instances can migrate from
    // the removed AppIntent configuration to this static provider in place.
    let kind = "GuiwuDailyCostWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: kind,
            provider: GuiwuWidgetProvider()
        ) { entry in
            GuiwuWidgetView(entry: entry)
        }
        .configurationDisplayName("物品日均成本")
        .description("在桌面查看一件物品平均每天的成本。")
        .supportedFamilies([.systemSmall])
    }
}

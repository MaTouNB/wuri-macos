import AppIntents
import WidgetKit

struct WidgetItem: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "物品"
    static let defaultQuery = WidgetItemQuery()

    let id: UUID
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct WidgetItemQuery: EntityStringQuery {
    func entities(for identifiers: [UUID]) async throws -> [WidgetItem] {
        let items = try await suggestedEntities()
        return identifiers.compactMap { id in items.first { $0.id == id } }
    }

    func suggestedEntities() async throws -> [WidgetItem] {
        try ItemRepository().load()
            .sorted { $0.purchaseDate > $1.purchaseDate }
            .map { WidgetItem(id: $0.id, name: $0.name) }
    }

    func entities(matching string: String) async throws -> [WidgetItem] {
        try await suggestedEntities().filter { $0.name.localizedStandardContains(string) }
    }
}

enum ItemCardStyle: String, AppEnum {
    case price, countdown, calendar, sleeve, forecast, film, journal, usage, receipt, passport

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "卡片样式"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .price: "价格签", .countdown: "倒数票根", .calendar: "物品日历",
        .sleeve: "唱片封套", .forecast: "再用一年", .film: "日均底片",
        .journal: "购入手记", .usage: "使用打孔卡", .receipt: "退役收据", .passport: "物品护照"
    ]
}

struct ItemCardIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "单件物品卡片"

    @Parameter(title: "物品")
    var item: WidgetItem?

    @Parameter(title: "卡片样式", default: .price)
    var style: ItemCardStyle
}

struct EquipmentCardIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "装备卡片"

    @Parameter(title: "物品", description: "按选择顺序排列。留空时显示最近购入的在用装备。", size: [
        .systemMedium: 3, .systemLarge: 9, .systemExtraLarge: 9
    ])
    var items: [WidgetItem]?
}

struct CardEntry: TimelineEntry {
    let date: Date
    let items: [Item]
    var style: ItemCardStyle = .price
    var message: String? = nil

    static let samples: [Item] = [
        ("笔记本电脑", 2320, "laptopcomputer", ItemCategory.computer),
        ("显示器", 480, "display", .peripheral),
        ("降噪耳机", 1200, "headphones", .audioVideo),
        ("键盘", 160, "keyboard", .peripheral),
        ("鼠标", 120, "computermouse", .peripheral),
        ("充电宝", 200, "battery.100", .mobile),
        ("手柄", 280, "gamecontroller", .gaming),
        ("掌机", 440, "gamecontroller", .gaming),
        ("底座", 80, "powerplug", .gaming)
    ].map { name, price, icon, category in
        Item(name: name, priceInCents: Int64(price) * 100,
             purchaseDate: Calendar.current.date(byAdding: .day, value: -399, to: .now) ?? .now,
             targetDailyCostInCents: Int64(price) / 5,
             category: category, iconName: icon, usageCount: 80, note: "第一份工资买的。")
    }

    static func dates(from today: Date) -> [Date] {
        let calendar = Calendar.current
        return [today] + (1...7).compactMap {
            calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: today))
        }
    }

    static func loadItems() throws -> [Item] {
        try ItemRepository().load().sorted {
            $0.purchaseDate == $1.purchaseDate ? $0.id.uuidString < $1.id.uuidString
                : $0.purchaseDate > $1.purchaseDate
        }
    }
}

struct ItemCardProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CardEntry {
        CardEntry(date: .now, items: [CardEntry.samples[2]])
    }

    func snapshot(for configuration: ItemCardIntent, in context: Context) async -> CardEntry {
        if context.isPreview {
            return CardEntry(date: .now, items: [CardEntry.samples[2]], style: configuration.style)
        }
        return entry(for: configuration)
    }

    func timeline(for configuration: ItemCardIntent, in context: Context) async -> Timeline<CardEntry> {
        let current = entry(for: configuration)
        return Timeline(entries: CardEntry.dates(from: current.date).map {
            CardEntry(date: $0, items: current.items, style: current.style, message: current.message)
        }, policy: .atEnd)
    }

    private func entry(for configuration: ItemCardIntent) -> CardEntry {
        do {
            let items = try CardEntry.loadItems()
            let item: Item?
            if let selected = configuration.item {
                item = items.first { $0.id == selected.id }
            } else {
                item = items.first
            }
            return CardEntry(date: .now, items: item.map { [$0] } ?? [], style: configuration.style,
                             message: item == nil && configuration.item != nil ? "物品已删除，请编辑小组件" : nil)
        } catch {
            return CardEntry(date: .now, items: [], style: configuration.style, message: "物品数据无法读取")
        }
    }
}

struct EquipmentCardProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> CardEntry {
        CardEntry(date: .now, items: CardEntry.samples)
    }

    func snapshot(for configuration: EquipmentCardIntent, in context: Context) async -> CardEntry {
        context.isPreview ? placeholder(in: context) : entry(for: configuration)
    }

    func timeline(for configuration: EquipmentCardIntent, in context: Context) async -> Timeline<CardEntry> {
        let current = entry(for: configuration)
        return Timeline(entries: CardEntry.dates(from: current.date).map {
            CardEntry(date: $0, items: current.items, message: current.message)
        }, policy: .atEnd)
    }

    private func entry(for configuration: EquipmentCardIntent) -> CardEntry {
        do {
            let items = try CardEntry.loadItems()
            guard let selection = configuration.items, !selection.isEmpty else {
                return CardEntry(date: .now, items: Array(items.filter(\.isInService).prefix(9)))
            }
            var seen = Set<UUID>()
            let selected = selection.compactMap { entity in
                seen.insert(entity.id).inserted ? items.first { $0.id == entity.id } : nil
            }
            return CardEntry(date: .now, items: Array(selected.prefix(9)),
                             message: selected.isEmpty ? "所选物品已删除，请编辑小组件" : nil)
        } catch {
            return CardEntry(date: .now, items: [], message: "物品数据无法读取")
        }
    }
}

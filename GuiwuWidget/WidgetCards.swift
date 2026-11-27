import AppIntents
import SwiftUI
import WidgetKit

struct ItemCardsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "GuiwuItemCards", intent: ItemCardIntent.self,
                               provider: ItemCardProvider()) { entry in
            ItemCardView(entry: entry)
        }
        .configurationDisplayName("单件物品卡片")
        .description("固定一件物品，并选择价格签、唱片封套、物品护照等样式。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct EquipmentListWidget: Widget {
    var body: some WidgetConfiguration { equipmentConfiguration(.list) }
}

struct EquipmentWallWidget: Widget {
    var body: some WidgetConfiguration { equipmentConfiguration(.wall) }
}

struct EquipmentDeskWidget: Widget {
    var body: some WidgetConfiguration { equipmentConfiguration(.desk) }
}

struct EquipmentSetsWidget: Widget {
    var body: some WidgetConfiguration { equipmentConfiguration(.sets) }
}

@MainActor
private func equipmentConfiguration(_ layout: EquipmentLayout) -> some WidgetConfiguration {
    AppIntentConfiguration(kind: layout.rawValue, intent: EquipmentCardIntent.self,
                           provider: EquipmentCardProvider()) { entry in
        EquipmentCardView(entry: entry, layout: layout)
    }
    .configurationDisplayName(layout.title)
    .description(layout.description)
    .supportedFamilies([layout.family])
}

enum EquipmentLayout: String {
    case list = "GuiwuEquipmentList"
    case wall = "GuiwuEquipmentWall"
    case desk = "GuiwuEquipmentDesk"
    case sets = "GuiwuEquipmentSets"

    var title: String {
        switch self {
        case .list: "桌面这套装备"
        case .wall: "九宫格装备墙"
        case .desk: "桌面摆位图"
        case .sets: "三套装备并排"
        }
    }

    var description: String {
        switch self {
        case .list: "列出三件装备和它们的日均合计。"
        case .wall: "在 3×3 方格里查看最多九件装备。"
        case .desk: "让第一件装备置于上方，其他三件摆在下方。"
        case .sets: "按物品分类汇总工作台、通勤包和游戏角。"
        }
    }

    var family: WidgetFamily {
        switch self {
        case .list: .systemMedium
        case .desk, .wall: .systemLarge
        case .sets: .systemExtraLarge
        }
    }

    var limit: Int {
        switch self {
        case .list: 3
        case .desk: 4
        case .wall, .sets: 9
        }
    }
}

private let appURL = URL(string: "guiwu://home")!

private func itemURL(_ item: Item) -> URL {
    URL(string: "guiwu://item/\(item.id.uuidString)") ?? appURL
}

struct CardEmptyView: View {
    let message: String?

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "shippingbox")
                .font(.title2)
            Text(message ?? "打开物日添加物品")
                .font(.subheadline)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetURL(appURL)
    }
}

struct ItemCardView: View {
    let entry: CardEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let item = entry.items.first {
                card(for: item)
                    .widgetURL(itemURL(item))
            } else {
                CardEmptyView(message: entry.message)
            }
        }
        .containerBackground(for: .widget) {
            ZStack(alignment: .trailing) {
                Color(nsColor: .windowBackgroundColor)
                tint.opacity(0.11)
                if entry.style == .sleeve {
                    ZStack {
                        ForEach(0..<8) { index in
                            Circle()
                                .strokeBorder(tint.opacity(0.25), lineWidth: 2)
                                .frame(width: CGFloat(48 + index * 16))
                        }
                        Circle().fill(tint.opacity(0.38)).frame(width: 44)
                    }
                    .offset(x: 58, y: 24)
                }
            }
        }
    }

    private var tint: Color {
        switch entry.style {
        case .price: .orange
        case .countdown, .usage: .green
        case .calendar, .journal, .receipt, .passport: .brown
        case .sleeve, .forecast: .teal
        case .film: .indigo
        }
    }

    private func card(for item: Item) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: item.iconName)
                    .foregroundStyle(tint)
                Text(item.name).lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(.headline)
            Spacer(minLength: 2)
            content(for: item)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder private func content(for item: Item) -> some View {
        let days = CostCalculator.usageDays(for: item, on: entry.date)
        let daily = GuiwuFormatting.currency(CostCalculator.dailyCost(for: item, on: entry.date))
        switch entry.style {
        case .price, .sleeve:
            caption("日均持有成本")
            number(daily, serif: entry.style == .sleeve)
            caption(entry.style == .price ? "购入 \(GuiwuFormatting.currency(cents: item.priceInCents))" : "唱片封套")
            caption(item.isInService ? "持有第 \(days) 天" : "已停用 · \(days) 天")
        case .countdown:
            countdown(for: item, days: days, daily: daily)
        case .calendar:
            caption("入手以来")
            number("\(days) 天", serif: true)
            caption(item.note.isEmpty ? GuiwuFormatting.fullDate(item.purchaseDate) : item.note)
        case .forecast:
            forecast(for: item, days: days, daily: daily)
        case .film:
            film(for: item, days: days)
        case .journal:
            Text(item.note.isEmpty ? "编辑物品以填写购入手记" : "“\(item.note)”")
                .font(.system(.title3, design: .serif, weight: .semibold))
                .lineLimit(family == .systemLarge ? 6 : 3)
            caption("购入于 \(GuiwuFormatting.fullDate(item.purchaseDate))")
        case .usage:
            usage(for: item)
        case .receipt:
            receipt(for: item, days: days, daily: daily)
        case .passport:
            VStack(alignment: .leading, spacing: 5) {
                caption("物品护照 · 持有")
                number("\(days) 天", serif: true)
                    .padding(family == .systemLarge ? 18 : 0)
                    .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 20))
                caption("购入 \(GuiwuFormatting.currency(cents: item.priceInCents))")
                caption("日均 \(daily)")
                if family != .systemSmall, !item.note.isEmpty { caption("“\(item.note)”") }
            }
        }
    }

    @ViewBuilder private func countdown(for item: Item, days: Int, daily: String) -> some View {
        if let target = item.targetDailyCostInCents {
            let amount = item.netCostInCents(asOf: item.retirementDate ?? entry.date)
            let needed = CostCalculator.targetUsageDays(priceInCents: amount, targetDailyCostInCents: target) ?? 1
            caption("目标 \(GuiwuFormatting.currency(cents: target)) / 天")
            number(needed <= days ? "已达标" : item.isInService ? "还有 \(needed - days) 天" : "停用未达标")
            Divider()
            caption("当前 \(daily) / 天")
        } else {
            number(daily)
            caption("编辑物品以设置日均目标")
        }
    }

    @ViewBuilder private func forecast(for item: Item, days: Int, daily: String) -> some View {
        caption("今天 \(daily) / 天")
        if item.isInService {
            let estimate = CostCalculator.dailyCost(priceInCents: item.investedCostInCents(asOf: entry.date),
                                                    days: days + 365)
            number(GuiwuFormatting.currency(estimate), serif: true)
            caption("再用 365 天 · 无新增费用")
        } else {
            number(daily, serif: true)
            caption("已停用 · 最终日均")
        }
    }

    private func film(for item: Item, days: Int) -> some View {
        let frames = [max(1, days / 4), max(1, days / 2), days]
        let uniqueFrames = Array(Set(frames)).sorted()
        return VStack(alignment: .leading, spacing: 6) {
            caption("持有日均")
            ForEach(uniqueFrames, id: \.self) { day in
                let date = Calendar.current.date(byAdding: .day, value: day - 1, to: item.purchaseDate) ?? entry.date
                HStack {
                    caption("第 \(day) 天")
                    Spacer(minLength: 2)
                    Text(GuiwuFormatting.currency(CostCalculator.dailyCost(for: item, on: date)))
                        .font(.system(.caption, design: .monospaced, weight: .semibold))
                        .lineLimit(1).minimumScaleFactor(0.65)
                }
                .padding(4)
                .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 4))
            }
        }
    }

    @ViewBuilder private func usage(for item: Item) -> some View {
        if let count = item.usageCount {
            let calendar = Calendar.current
            let monthlyCount = (item.usageDates ?? []).filter {
                $0 <= entry.date && calendar.isDate($0, equalTo: entry.date, toGranularity: .month)
            }.count
            caption("本月已记录")
            number("\(monthlyCount) 次")
            HStack(spacing: 3) {
                ForEach(0..<10) { index in
                    Circle().fill(tint.opacity(index < min(monthlyCount, 10) ? 1 : 0.2))
                        .frame(width: 6, height: 6)
                }
            }
            if let cost = CostCalculator.perUseCost(for: item) {
                caption("累计 \(count) 次 · \(GuiwuFormatting.currency(cost)) / 次")
            } else {
                caption("累计 \(count) 次")
            }
        } else {
            caption("编辑物品以开启使用次数")
        }
    }

    @ViewBuilder private func receipt(for item: Item, days: Int, daily: String) -> some View {
        if item.isInService {
            caption("停用后生成退役收据")
            number(daily, serif: true)
            caption("当前日均 · \(days) 天")
        } else {
            caption("购入 \(GuiwuFormatting.currency(cents: item.priceInCents))")
            caption("收回 \(GuiwuFormatting.currency(cents: item.resalePriceInCents ?? 0))")
            if let date = item.retirementDate {
                let extra = Item.clampedSubtracting(item.investedCostInCents(asOf: date), item.priceInCents)
                if extra != 0 { caption("附加费用 \(GuiwuFormatting.currency(cents: extra))") }
            }
            Divider()
            number(daily, serif: true)
            caption("最终日均 · \(days) 天")
        }
    }

    private func number(_ text: String, serif: Bool = false) -> some View {
        Text(text)
            .font(.system(size: family == .systemLarge ? 42 : 27, weight: .semibold,
                          design: serif ? .serif : .rounded))
            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary).lineLimit(2)
    }
}

struct EquipmentCardView: View {
    let entry: CardEntry
    let layout: EquipmentLayout

    private var items: [Item] { Array(entry.items.prefix(layout.limit)) }

    var body: some View {
        Group {
            if items.isEmpty {
                CardEmptyView(message: entry.message ?? "编辑小组件以选择装备")
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(layout.title).font(.headline).lineLimit(1)
                        Spacer()
                        Text("\(total(items)) / 天")
                            .font(.caption.weight(.semibold)).monospacedDigit().lineLimit(1)
                    }
                    switch layout {
                    case .list: list
                    case .wall: wall
                    case .desk: desk
                    case .sets: sets
                    }
                }
                .frame(maxHeight: .infinity, alignment: .topLeading)
                .widgetURL(appURL)
            }
        }
        .containerBackground(for: .widget) {
            Color(nsColor: .windowBackgroundColor)
                .overlay((layout == .wall ? Color.green : Color.blue).opacity(0.09))
        }
    }

    private var list: some View {
        VStack(spacing: 4) {
            ForEach(items) { item in
                Link(destination: itemURL(item)) {
                    HStack {
                        Image(systemName: item.iconName).frame(width: 18)
                        Text(item.name).lineLimit(1)
                        Spacer()
                        Text(total([item])).monospacedDigit()
                    }
                    .font(.caption)
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private var wall: some View {
        VStack(spacing: 5) {
            ForEach(0..<3) { row in
                HStack(spacing: 5) {
                    ForEach(0..<3) { column in
                        let index = row * 3 + column
                        if index < items.count {
                            tile(items[index])
                        } else {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(.secondary.opacity(0.06))
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
    }

    private var desk: some View {
        VStack(spacing: 8) {
            if let focal = items.first {
                tile(focal, focal: true)
            }
            if items.count > 1 {
                HStack(spacing: 6) {
                    ForEach(items.dropFirst()) { item in tile(item) }
                }
            }
        }
    }

    private var sets: some View {
        let work = items.filter { ![.mobile, .audioVideo, .imaging, .gaming].contains($0.category) }
        let commute = items.filter { [.mobile, .audioVideo, .imaging].contains($0.category) }
        let gaming = items.filter { $0.category == .gaming }
        return HStack(alignment: .top, spacing: 8) {
            group("工作台", icon: "display", items: work)
            group("通勤包", icon: "backpack", items: commute)
            group("游戏角", icon: "gamecontroller", items: gaming)
        }
    }

    private func group(_ title: String, icon: String, items: [Item]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(total(items)).font(.system(.title2, design: .serif)).lineLimit(1)
            if items.isEmpty {
                Text("没有装备").font(.caption).foregroundStyle(.secondary)
            } else {
                ViewThatFits(in: .vertical) {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(items) { item in
                            Link(item.name, destination: itemURL(item)).lineLimit(1)
                        }
                    }
                    if let first = items.first {
                        Link("\(items.count) 件 · \(first.name)", destination: itemURL(first)).lineLimit(1)
                    }
                }
                .font(.caption)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }

    private func tile(_ item: Item, focal: Bool = false) -> some View {
        Link(destination: itemURL(item)) {
            VStack(spacing: 2) {
                Image(systemName: item.iconName)
                    .font(.system(size: focal ? 38 : 15))
                    .foregroundStyle(Color.accentColor)
                Text(item.name).font(.caption).lineLimit(1)
                Text(total([item])).font(.subheadline.weight(.semibold))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.65)
            }
            .padding(4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func total(_ items: [Item]) -> String {
        GuiwuFormatting.currency(items.reduce(Decimal.zero) {
            $0 + CostCalculator.dailyCost(for: $1, on: entry.date)
        })
    }
}

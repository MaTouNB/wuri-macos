import Charts
import SwiftUI

struct StatisticsView: View {
    let items: [Item]

    @State private var period: StatisticsPeriod = .all

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            content(at: context.date)
        }
    }

    private func content(at date: Date) -> some View {
        let startDate = period.startDate(for: items, through: date)
        let purchases = items.filter { $0.purchaseDate >= startDate && $0.purchaseDate <= date }
        let resales = items.filter { item in
            guard item.resalePriceInCents != nil,
                  let retirementDate = item.retirementDate else { return false }
            return retirementDate >= startDate && retirementDate <= date
        }
        let activeItems = items.filter(\.isInService)
        let totalDailyCost = activeItems.reduce(Decimal.zero) { partial, item in
            partial + CostCalculator.dailyCost(for: item, on: date)
        }
        let dailyTrend = makeTrendPoints(from: startDate, through: date, mode: .dailyCost)
        let investmentTrend = makeTrendPoints(from: startDate, through: date, mode: .netInvestment)
        let distribution = categoryDistribution

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("统计")
                            .font(.largeTitle.weight(.semibold))
                        Text("统计的是记录成本，不代表设备当前市场价值。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Picker("时间范围", selection: $period) {
                        ForEach(StatisticsPeriod.allCases) { period in
                            Text(period.title).tag(period)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 260)
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 190), spacing: 12)],
                    spacing: 12
                ) {
                    StatisticsMetricCard(
                        title: "累计净成本",
                        value: GuiwuFormatting.currency(
                            cents: items.reduce(0) {
                                Item.clampedAdding($0, $1.netCostInCents)
                            }
                        ),
                        systemImage: "shippingbox",
                        tint: .blue
                    )
                    StatisticsMetricCard(
                        title: "当前总日均",
                        value: GuiwuFormatting.currency(totalDailyCost),
                        systemImage: "calendar.badge.clock",
                        tint: .green
                    )
                    StatisticsMetricCard(
                        title: "在用设备",
                        value: "\(activeItems.count) 件",
                        systemImage: "power",
                        tint: .orange
                    )
                    StatisticsMetricCard(
                        title: "全部记录",
                        value: "\(items.count) 件",
                        systemImage: "square.grid.2x2",
                        tint: .purple
                    )
                }

                buyAndResaleCard(purchases: purchases, resales: resales)
                trendCard(
                    title: "总日均成本趋势",
                    subtitle: period.rangeDescription,
                    points: dailyTrend,
                    tint: .green
                )
                trendCard(
                    title: "累计净投入趋势",
                    subtitle: "购入与附加费用减去已回收金额",
                    points: investmentTrend,
                    tint: .blue
                )
                distributionCard(distribution)
            }
            .padding(32)
            .frame(maxWidth: 980, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(GuiwuDesign.canvas)
        .navigationTitle("统计")
    }

    private func buyAndResaleCard(
        purchases: [Item],
        resales: [Item]
    ) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("购入与回收")
                .font(.headline)

            HStack(spacing: 12) {
                statisticsCell(
                    title: "购入金额",
                    value: GuiwuFormatting.currency(
                        cents: purchases.reduce(0) {
                            Item.clampedAdding($0, $1.priceInCents)
                        }
                    )
                )
                statisticsCell(title: "购入数量", value: "\(purchases.count)")
                statisticsCell(
                    title: "回收金额",
                    value: GuiwuFormatting.currency(
                        cents: resales.reduce(0) {
                            Item.clampedAdding(
                                $0,
                                $1.resalePriceInCents ?? 0
                            )
                        }
                    )
                )
                statisticsCell(title: "回收数量", value: "\(resales.count)")
            }
        }
        .padding(20)
        .statisticsCard()
    }

    private func statisticsCell(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
        .padding(14)
        .background(
            GuiwuDesign.secondaryCanvas.opacity(0.44),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
    }

    private func trendCard(
        title: String,
        subtitle: String,
        points: [StatisticsTrendPoint],
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.headline)
                Spacer()
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if points.count > 1 {
                Chart(points) { point in
                    AreaMark(
                        x: .value("日期", point.date),
                        y: .value("金额", point.value)
                    )
                    .foregroundStyle(
                        .linearGradient(
                            colors: [tint.opacity(0.22), tint.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("日期", point.date),
                        y: .value("金额", point.value)
                    )
                    .interpolationMethod(.monotone)
                    .foregroundStyle(tint)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5)) { value in
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(GuiwuFormatting.shortDate(date))
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine()
                        AxisTick()
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(GuiwuFormatting.currency(Decimal(amount)))
                            }
                        }
                    }
                }
                .frame(height: 220)
            } else {
                ContentUnavailableView(
                    "数据不足",
                    systemImage: "chart.line.uptrend.xyaxis",
                    description: Text("至少需要跨越两个自然日才能形成趋势。")
                )
                .frame(height: 180)
            }
        }
        .padding(20)
        .statisticsCard()
    }

    @ViewBuilder
    private func distributionCard(_ distribution: [CategoryDistributionPoint]) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("分类净成本分布")
                .font(.headline)

            if distribution.isEmpty {
                ContentUnavailableView(
                    "暂无可统计成本",
                    systemImage: "chart.pie",
                    description: Text("添加物品后会按电子产品分类展示。")
                )
                .frame(height: 180)
            } else {
                HStack(spacing: 32) {
                    Chart(distribution) { point in
                        SectorMark(
                            angle: .value("净成本", point.amount),
                            innerRadius: .ratio(0.58),
                            angularInset: 2
                        )
                        .foregroundStyle(point.category.chartColor)
                        .cornerRadius(4)
                    }
                    .frame(width: 240, height: 220)
                    .accessibilityLabel("分类净成本分布")

                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(distribution) { point in
                            HStack(spacing: 9) {
                                Circle()
                                    .fill(point.category.chartColor)
                                    .frame(width: 9, height: 9)
                                Text(point.category.title)
                                Spacer()
                                Text(GuiwuFormatting.currency(Decimal(point.amount)))
                                    .monospacedDigit()
                            }
                        }
                    }
                    .frame(maxWidth: 360)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .statisticsCard()
    }

    private var categoryDistribution: [CategoryDistributionPoint] {
        Dictionary(grouping: items, by: \.category)
            .compactMap { category, items in
                let cents = items.reduce(Int64.zero) { partial, item in
                    Item.clampedAdding(partial, max(0, item.netCostInCents))
                }
                guard cents > 0 else { return nil }
                return CategoryDistributionPoint(
                    category: category,
                    amount: Double(cents) / 100
                )
            }
            .sorted { $0.amount > $1.amount }
    }

    private func makeTrendPoints(
        from startDate: Date,
        through endDate: Date,
        mode: StatisticsTrendMode
    ) -> [StatisticsTrendPoint] {
        let calendar = Calendar.current
        return sampledDates(from: startDate, through: endDate).map { pointDate in
            let pointDay = calendar.startOfDay(for: pointDate)
            let amount: Decimal
            switch mode {
            case .dailyCost:
                amount = items.reduce(.zero) { partial, item in
                    guard calendar.startOfDay(for: item.purchaseDate) <= pointDay,
                          item.retirementDate.map({
                              calendar.startOfDay(for: $0) >= pointDay
                          }) ?? true else {
                        return partial
                    }
                    return partial + CostCalculator.dailyCost(for: item, on: pointDate)
                }
            case .netInvestment:
                let cents = items.reduce(Int64.zero) { partial, item in
                    Item.clampedAdding(
                        partial,
                        item.netCostInCents(asOf: pointDate)
                    )
                }
                amount = Decimal(cents) / 100
            }

            return StatisticsTrendPoint(
                date: pointDate,
                value: NSDecimalNumber(decimal: amount).doubleValue
            )
        }
    }

    private func sampledDates(from startDate: Date, through endDate: Date) -> [Date] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: min(startDate, endDate))
        let end = calendar.startOfDay(for: endDate)
        let totalDays = max(
            0,
            calendar.dateComponents([.day], from: start, to: end).day ?? 0
        )
        let maximumPointCount = 36

        if totalDays < maximumPointCount {
            return (0...totalDays).compactMap {
                calendar.date(byAdding: .day, value: $0, to: start)
            }
        }

        return Array(Set((0..<maximumPointCount).compactMap { index -> Date? in
            let ratio = Double(index) / Double(maximumPointCount - 1)
            let dayOffset = Int((Double(totalDays) * ratio).rounded())
            return calendar.date(byAdding: .day, value: dayOffset, to: start)
        })).sorted()
    }
}

private enum StatisticsTrendMode {
    case dailyCost
    case netInvestment
}

private enum StatisticsPeriod: String, CaseIterable, Identifiable {
    case month
    case year
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .month: "本月"
        case .year: "本年"
        case .all: "全部"
        }
    }

    var rangeDescription: String {
        switch self {
        case .month: "本月"
        case .year: "本年"
        case .all: "全部记录"
        }
    }

    func startDate(for items: [Item], through date: Date) -> Date {
        let calendar = Calendar.current
        switch self {
        case .month:
            return calendar.date(
                from: calendar.dateComponents([.year, .month], from: date)
            ) ?? date
        case .year:
            return calendar.date(
                from: calendar.dateComponents([.year], from: date)
            ) ?? date
        case .all:
            return items.map(\.purchaseDate).min() ?? date
        }
    }
}

private struct StatisticsTrendPoint: Identifiable {
    let date: Date
    let value: Double

    var id: Date { date }
}

private struct CategoryDistributionPoint: Identifiable {
    let category: ItemCategory
    let amount: Double

    var id: ItemCategory { category }
}

private struct StatisticsMetricCard: View {
    let title: String
    let value: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
        .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
        .padding(18)
        .background(
            tint.opacity(0.07),
            in: RoundedRectangle(cornerRadius: GuiwuDesign.cornerRadius, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: GuiwuDesign.cornerRadius, style: .continuous)
                .stroke(tint.opacity(0.18), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

private extension ItemCategory {
    var chartColor: Color {
        switch self {
        case .computer: .blue
        case .mobile: .cyan
        case .audioVideo: .purple
        case .imaging: .orange
        case .gaming: .pink
        case .storageNetwork: .green
        case .peripheral: .indigo
        case .smartHome: .mint
        case .other: .gray
        }
    }
}

private extension View {
    func statisticsCard() -> some View {
        background(
            GuiwuDesign.secondaryCanvas.opacity(0.30),
            in: RoundedRectangle(cornerRadius: GuiwuDesign.cornerRadius, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: GuiwuDesign.cornerRadius, style: .continuous)
                .stroke(GuiwuDesign.hairline, lineWidth: 1)
        }
    }
}

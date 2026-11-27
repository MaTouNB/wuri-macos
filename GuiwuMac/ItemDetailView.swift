import AppKit
import Charts
import SwiftUI

struct ItemDetailView: View {
    let item: Item
    let editAction: () -> Void
    let incrementUsageAction: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            content(at: context.date)
        }
    }

    private func content(at date: Date) -> some View {
        let days = CostCalculator.usageDays(for: item, on: date)

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header

                if let image = coverImage {
                    image
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(
                            RoundedRectangle(
                                cornerRadius: GuiwuDesign.cornerRadius,
                                style: .continuous
                            )
                        )
                        .accessibilityLabel("物品封面")
                }

                hero(at: date)
                metrics(at: date, days: days)

                if item.usageCount != nil {
                    usageSection
                }

                targetSection(at: date)
                trendSection(at: date, currentDays: days)

                if item.warrantyDate != nil || !item.extraCosts.isEmpty {
                    lifecycleSection(at: date)
                }

                if !item.note.isEmpty {
                    noteSection
                }
            }
            .padding(32)
            .frame(maxWidth: 920, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(GuiwuDesign.canvas)
        .navigationTitle(item.name)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            ItemIconView(iconName: item.iconName, accent: item.accent, size: 64)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.name)
                    .font(.largeTitle.weight(.semibold))
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Text(item.category.title)
                    Text("·")
                    Text("购于 \(GuiwuFormatting.fullDate(item.purchaseDate))")
                    statusChip
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button("编辑", action: editAction)
        }
    }

    @ViewBuilder
    private var statusChip: some View {
        Text(item.isInService ? "在用" : "已停用")
            .font(.caption.weight(.medium))
            .foregroundStyle(item.isInService ? Color.green : Color.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                (item.isInService ? Color.green : Color.gray).opacity(0.10),
                in: Capsule()
            )
    }

    private func hero(at date: Date) -> some View {
        HStack(alignment: .bottom, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(item.isInService ? "当前日均成本" : "最终日均成本")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Text(GuiwuFormatting.currency(CostCalculator.dailyCost(for: item, on: date)))
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                Text("每天")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let target = item.targetDailyCostInCents {
                VStack(alignment: .trailing, spacing: 5) {
                    Text("目标")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(GuiwuFormatting.currency(cents: target))
                        .font(.title2.weight(.semibold).monospacedDigit())
                    Text("每天")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(24)
        .background(
            item.accent.color.opacity(0.08),
            in: RoundedRectangle(
                cornerRadius: GuiwuDesign.cornerRadius + 2,
                style: .continuous
            )
        )
        .overlay {
            RoundedRectangle(
                cornerRadius: GuiwuDesign.cornerRadius + 2,
                style: .continuous
            )
            .stroke(item.accent.color.opacity(0.22), lineWidth: 1)
        }
    }

    private func metrics(at date: Date, days: Int) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 170), spacing: 12)],
            spacing: 12
        ) {
            metric(
                title: "购入价格",
                value: GuiwuFormatting.currency(cents: item.priceInCents),
                systemImage: "creditcard"
            )
            metric(
                title: "附加费用",
                value: GuiwuFormatting.currency(cents: item.totalExtraCostInCents),
                systemImage: "plus.circle"
            )
            metric(
                title: item.resalePriceInCents == nil ? "累计投入" : "净成本",
                value: GuiwuFormatting.currency(cents: item.netCostInCents),
                systemImage: "sum"
            )
            metric(
                title: item.isInService ? "持有天数" : "使用周期",
                value: "\(days) 天",
                systemImage: "calendar"
            )

            if let resale = item.resalePriceInCents {
                metric(
                    title: "回收金额",
                    value: GuiwuFormatting.currency(cents: resale),
                    systemImage: "arrow.uturn.backward.circle"
                )
            }

            if let perUse = CostCalculator.perUseCost(for: item) {
                metric(
                    title: "次均成本",
                    value: "\(GuiwuFormatting.currency(perUse))/次",
                    systemImage: "number"
                )
            }
        }
    }

    private var usageSection: some View {
        HStack(spacing: 16) {
            Label("使用次数", systemImage: "hand.tap")
                .font(.headline)

            Text("\(item.usageCount ?? 0) 次")
                .font(.title3.weight(.semibold).monospacedDigit())

            Spacer()

            Button("记录一次使用", systemImage: "plus", action: incrementUsageAction)
                .buttonStyle(.borderedProminent)
        }
        .padding(20)
        .cardStyle(opacity: 0.36)
    }

    @ViewBuilder
    private func targetSection(at date: Date) -> some View {
        if let targetCents = item.targetDailyCostInCents,
           let targetDays = CostCalculator.targetUsageDays(for: item),
           let targetDate = CostCalculator.targetDate(for: item),
           let remainingDays = CostCalculator.remainingDaysToTarget(for: item, on: date),
           let progress = CostCalculator.targetProgress(for: item, on: date) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Label("目标日均", systemImage: "target")
                        .font(.headline)
                    Spacer()
                    Text(GuiwuFormatting.currency(cents: targetCents))
                        .font(.title3.weight(.semibold).monospacedDigit())
                }

                ProgressView(value: progress)
                    .tint(item.accent.color)

                if remainingDays == 0 {
                    Label("已达到目标（第 \(targetDays) 个持有日）", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else if item.isInService {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("预计 \(GuiwuFormatting.fullDate(targetDate)) 达到")
                            .font(.body.weight(.medium))
                        Text("还需 \(remainingDays) 天 · 目标是第 \(targetDays) 个持有日")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Label(
                        "物品已停用，使用周期距离目标还差 \(remainingDays) 天",
                        systemImage: "pause.circle"
                    )
                    .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .cardStyle(opacity: 0.42)
            .accessibilityElement(children: .combine)
            .accessibilityValue(
                remainingDays == 0
                    ? "已达到 \(GuiwuFormatting.currency(cents: targetCents)) 每天的目标"
                    : "距离 \(GuiwuFormatting.currency(cents: targetCents)) 每天的目标还差 \(remainingDays) 天"
            )
        }
    }

    @ViewBuilder
    private func trendSection(at date: Date, currentDays: Int) -> some View {
        let chartEndDate = item.retirementDate.map { min($0, date) } ?? date
        let historical = trendPoints(
            from: max(1, currentDays - 29),
            through: currentDays
        )
        let targetDays = item.isInService ? validTargetDaysForChart : nil
        let projected = targetDays.flatMap { days in
            days > currentDays ? trendPoints(from: currentDays, through: days) : nil
        } ?? []

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("成本趋势")
                    .font(.headline)
                Spacer()
                Text(trendRangeDescription(currentDays: currentDays, hasProjection: !projected.isEmpty))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if historical.count + projected.count > 1 {
                Chart {
                    ForEach(historical) { point in
                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("日均成本", point.dailyCost)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(item.accent.color)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }

                    ForEach(projected) { point in
                        LineMark(
                            x: .value("日期", point.date),
                            y: .value("预计日均成本", point.dailyCost)
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(item.accent.color.opacity(0.55))
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    }

                    PointMark(
                        x: .value("当前日期", chartEndDate),
                        y: .value(
                            "当前日均成本",
                            NSDecimalNumber(
                                decimal: CostCalculator.dailyCost(for: item, on: chartEndDate)
                            ).doubleValue
                        )
                    )
                    .foregroundStyle(item.accent.color)
                    .symbolSize(42)

                    if let targetCents = item.targetDailyCostInCents,
                       targetCents > 0 {
                        RuleMark(y: .value("目标日均成本", Double(targetCents) / 100))
                            .foregroundStyle(.secondary.opacity(0.7))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 3)) { value in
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
                .frame(height: 210)
                .accessibilityLabel("日均成本趋势")
                .accessibilityValue(
                    chartAccessibilityValue(
                        at: chartEndDate,
                        currentDays: currentDays,
                        targetDays: targetDays
                    )
                )

                if !projected.isEmpty {
                    Label("虚线为按当前净成本推算的未来日均成本", systemImage: "line.diagonal")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Label("明天起会显示日均成本的变化", systemImage: "chart.xyaxis.line")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 96, alignment: .center)
            }
        }
        .padding(20)
        .cardStyle(opacity: 0.28)
    }

    private func lifecycleSection(at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("使用记录")
                .font(.headline)

            if let warrantyDate = item.warrantyDate {
                HStack {
                    Label("保修到期", systemImage: "checkmark.shield")
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(GuiwuFormatting.fullDate(warrantyDate))
                        Text(warrantyDescription(warrantyDate, at: date))
                            .font(.caption)
                            .foregroundStyle(
                                isWarrantyExpired(warrantyDate, at: date)
                                    ? .red
                                    : .secondary
                            )
                    }
                }
            }

            if !item.extraCosts.isEmpty {
                Divider()
                ForEach(item.extraCosts.sorted { $0.date > $1.date }) { cost in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(cost.title)
                            Text(GuiwuFormatting.fullDate(cost.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(GuiwuFormatting.currency(cents: cost.amountInCents))
                            .monospacedDigit()
                    }
                }
            }
        }
        .padding(20)
        .cardStyle(opacity: 0.36)
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("备注", systemImage: "note.text")
                .font(.headline)
            Text(item.note)
                .textSelection(.enabled)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .cardStyle(opacity: 0.36)
    }

    private func metric(title: String, value: String, systemImage: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.medium).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
        .padding(16)
        .cardStyle(opacity: 0.42)
        .accessibilityElement(children: .combine)
    }

    private var coverImage: Image? {
        guard let data = item.coverImageData,
              let image = NSImage(data: data) else { return nil }
        return Image(nsImage: image)
    }

    private var validTargetDaysForChart: Int? {
        guard CostCalculator.targetDate(for: item) != nil else { return nil }
        return CostCalculator.targetUsageDays(for: item)
    }

    private func trendPoints(from firstDay: Int, through lastDay: Int) -> [CostTrendPoint] {
        guard firstDay > 0, lastDay >= firstDay else { return [] }

        let maximumPointCount = 32
        let span = lastDay - firstDay
        let sampledDays: [Int]
        if span < maximumPointCount {
            sampledDays = Array(firstDay...lastDay)
        } else {
            sampledDays = Array(Set((0..<maximumPointCount).map { index in
                let ratio = Double(index) / Double(maximumPointCount - 1)
                return firstDay + Int((Double(span) * ratio).rounded())
            })).sorted()
        }

        let startDate = Calendar.current.startOfDay(for: item.purchaseDate)
        return sampledDays.compactMap { day in
            guard let pointDate = Calendar.current.date(
                byAdding: .day,
                value: day - 1,
                to: startDate
            ) else { return nil }

            return CostTrendPoint(
                day: day,
                date: pointDate,
                dailyCost: NSDecimalNumber(
                    decimal: CostCalculator.dailyCost(for: item, on: pointDate)
                ).doubleValue
            )
        }
    }

    private func trendRangeDescription(currentDays: Int, hasProjection: Bool) -> String {
        if hasProjection { return "最近 30 天至目标日" }
        if !item.isInService { return "停用前最近 30 天" }
        return currentDays > 30 ? "最近 30 天" : "从购入日起"
    }

    private func chartAccessibilityValue(
        at date: Date,
        currentDays: Int,
        targetDays: Int?
    ) -> String {
        let current = GuiwuFormatting.currency(CostCalculator.dailyCost(for: item, on: date))
        guard let targetDays,
              targetDays > currentDays,
              let targetCents = item.targetDailyCostInCents else {
            return "当前为 \(current) 每天"
        }
        return "当前为 \(current) 每天，预计第 \(targetDays) 个持有日达到 \(GuiwuFormatting.currency(cents: targetCents)) 每天"
    }

    private func warrantyDescription(_ warrantyDate: Date, at date: Date) -> String {
        let calendar = Calendar.current
        let remaining = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: date),
            to: calendar.startOfDay(for: warrantyDate)
        ).day ?? 0
        if remaining < 0 { return "已过期 \(abs(remaining)) 天" }
        if remaining == 0 { return "今天到期" }
        return "还剩 \(remaining) 天"
    }

    private func isWarrantyExpired(_ warrantyDate: Date, at date: Date) -> Bool {
        let calendar = Calendar.current
        return calendar.startOfDay(for: warrantyDate)
            < calendar.startOfDay(for: date)
    }
}

private struct CostTrendPoint: Identifiable {
    let day: Int
    let date: Date
    let dailyCost: Double

    var id: Int { day }
}

private extension View {
    func cardStyle(opacity: Double) -> some View {
        background(
            GuiwuDesign.secondaryCanvas.opacity(opacity),
            in: RoundedRectangle(
                cornerRadius: GuiwuDesign.cornerRadius,
                style: .continuous
            )
        )
        .overlay {
            RoundedRectangle(
                cornerRadius: GuiwuDesign.cornerRadius,
                style: .continuous
            )
            .stroke(GuiwuDesign.hairline, lineWidth: 1)
        }
    }
}

import Foundation

enum CostCalculator {
    static func usageDays(
        since purchaseDate: Date,
        through date: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let start = calendar.startOfDay(for: purchaseDate)
        let end = calendar.startOfDay(for: date)
        let elapsed = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        return max(1, elapsed + 1)
    }

    static func dailyCost(
        priceInCents: Int64,
        days: Int
    ) -> Decimal {
        guard days > 0 else { return 0 }
        return Decimal(priceInCents) / 100 / Decimal(days)
    }

    static func dailyCost(
        for item: Item,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Decimal {
        let effectiveDate = effectiveDate(for: item, on: date, calendar: calendar)
        return dailyCost(
            priceInCents: item.netCostInCents(
                asOf: effectiveDate,
                calendar: calendar
            ),
            days: usageDays(
                since: item.purchaseDate,
                through: effectiveDate,
                calendar: calendar
            )
        )
    }

    static func usageDays(
        for item: Item,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        usageDays(
            since: item.purchaseDate,
            through: effectiveDate(for: item, on: date, calendar: calendar),
            calendar: calendar
        )
    }

    static func perUseCost(for item: Item) -> Decimal? {
        guard let usageCount = item.usageCount,
              usageCount > 0 else { return nil }
        return dailyCost(priceInCents: item.netCostInCents, days: usageCount)
    }

    static func targetUsageDays(
        priceInCents: Int64,
        targetDailyCostInCents: Int64?
    ) -> Int? {
        guard priceInCents > 0,
              let targetDailyCostInCents,
              targetDailyCostInCents > 0 else { return nil }

        let quotient = priceInCents / targetDailyCostInCents
        let roundedUp = quotient + (priceInCents % targetDailyCostInCents == 0 ? 0 : 1)
        return Int(exactly: max(1, roundedUp))
    }

    static func targetUsageDays(for item: Item) -> Int? {
        targetUsageDays(
            priceInCents: item.netCostInCents,
            targetDailyCostInCents: item.targetDailyCostInCents
        )
    }

    static func targetDate(
        for item: Item,
        calendar: Calendar = .current
    ) -> Date? {
        guard let targetDays = targetUsageDays(for: item) else { return nil }
        return calendar.date(
            byAdding: .day,
            value: targetDays - 1,
            to: calendar.startOfDay(for: item.purchaseDate)
        )
    }

    static func remainingDaysToTarget(
        for item: Item,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Int? {
        guard let targetDays = targetUsageDays(for: item) else { return nil }
        let currentDays = usageDays(for: item, on: date, calendar: calendar)
        return max(0, targetDays - currentDays)
    }

    static func targetProgress(
        for item: Item,
        on date: Date = .now,
        calendar: Calendar = .current
    ) -> Double? {
        guard let targetDays = targetUsageDays(for: item) else { return nil }
        let currentDays = usageDays(for: item, on: date, calendar: calendar)
        return min(1, Double(currentDays) / Double(targetDays))
    }

    private static func effectiveDate(
        for item: Item,
        on date: Date,
        calendar: Calendar
    ) -> Date {
        guard let retirementDate = item.retirementDate,
              calendar.startOfDay(for: retirementDate)
                <= calendar.startOfDay(for: date) else { return date }
        return retirementDate
    }
}

import Foundation
import XCTest

final class CostCalculatorTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testPurchaseDayCountsAsFirstDay() throws {
        let purchase = try date(year: 2026, month: 8, day: 27, hour: 1)
        let laterThatDay = try date(year: 2026, month: 8, day: 27, hour: 23)

        XCTAssertEqual(
            CostCalculator.usageDays(since: purchase, through: laterThatDay, calendar: calendar),
            1
        )
    }

    func testNextCalendarDayCountsAsSecondDay() throws {
        let purchase = try date(year: 2026, month: 8, day: 27, hour: 23)
        let nextDay = try date(year: 2026, month: 8, day: 28, hour: 1)

        XCTAssertEqual(
            CostCalculator.usageDays(since: purchase, through: nextDay, calendar: calendar),
            2
        )
    }

    func testDailyCostUsesCentsWithoutFloatingPointDrift() {
        XCTAssertEqual(
            CostCalculator.dailyCost(priceInCents: 10_000, days: 4),
            Decimal(25)
        )
    }

    func testTenCalendarDaysProduceExpectedDailyCost() throws {
        let purchase = try date(year: 2026, month: 8, day: 18, hour: 18)
        let current = try date(year: 2026, month: 8, day: 27, hour: 9)
        let days = CostCalculator.usageDays(
            since: purchase,
            through: current,
            calendar: calendar
        )

        XCTAssertEqual(days, 10)
        XCTAssertEqual(
            CostCalculator.dailyCost(priceInCents: 100_000, days: days),
            Decimal(100)
        )
    }

    func testCalendarTimeZoneDefinesDayBoundary() throws {
        let purchase = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-08-27T15:30:00Z")
        )
        let current = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-08-27T16:30:00Z")
        )

        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!

        var shanghaiCalendar = Calendar(identifier: .gregorian)
        shanghaiCalendar.timeZone = try XCTUnwrap(
            TimeZone(identifier: "Asia/Shanghai")
        )

        XCTAssertEqual(
            CostCalculator.usageDays(
                since: purchase,
                through: current,
                calendar: utcCalendar
            ),
            1
        )
        XCTAssertEqual(
            CostCalculator.usageDays(
                since: purchase,
                through: current,
                calendar: shanghaiCalendar
            ),
            2
        )
    }

    func testTargetUsageDaysRoundsUpToWholeCalendarDay() {
        XCTAssertEqual(
            CostCalculator.targetUsageDays(
                priceInCents: 10_000,
                targetDailyCostInCents: 3_333
            ),
            4
        )
        XCTAssertEqual(
            CostCalculator.targetUsageDays(
                priceInCents: 10_000,
                targetDailyCostInCents: 2_500
            ),
            4
        )
    }

    func testTargetDateIncludesPurchaseDay() throws {
        let purchase = try date(year: 2026, month: 8, day: 27, hour: 18)
        let item = Item(
            name: "目标测试",
            priceInCents: 10_000,
            purchaseDate: purchase,
            targetDailyCostInCents: 2_500
        )

        XCTAssertEqual(
            CostCalculator.targetDate(for: item, calendar: calendar),
            try date(year: 2026, month: 8, day: 30, hour: 0)
        )
    }

    func testTargetProgressAndRemainingDaysUseCurrentCalendarDay() throws {
        let purchase = try date(year: 2026, month: 8, day: 27, hour: 18)
        let current = try date(year: 2026, month: 8, day: 28, hour: 9)
        let item = Item(
            name: "目标测试",
            priceInCents: 10_000,
            purchaseDate: purchase,
            targetDailyCostInCents: 2_500
        )

        XCTAssertEqual(
            CostCalculator.remainingDaysToTarget(
                for: item,
                on: current,
                calendar: calendar
            ),
            2
        )
        XCTAssertEqual(
            CostCalculator.targetProgress(
                for: item,
                on: current,
                calendar: calendar
            ),
            0.5
        )
    }

    func testMissingOrInvalidTargetProducesNoGoal() {
        XCTAssertNil(
            CostCalculator.targetUsageDays(
                priceInCents: 10_000,
                targetDailyCostInCents: nil
            )
        )
        XCTAssertNil(
            CostCalculator.targetUsageDays(
                priceInCents: 10_000,
                targetDailyCostInCents: 0
            )
        )
    }

    func testExtraCostsAndResaleChangeDailyCostOnTheirDates() throws {
        let purchase = try date(year: 2026, month: 8, day: 1, hour: 12)
        let extraDate = try date(year: 2026, month: 8, day: 3, hour: 12)
        let retirement = try date(year: 2026, month: 8, day: 4, hour: 12)
        let item = Item(
            name: "扩展成本测试",
            priceInCents: 10_000,
            purchaseDate: purchase,
            retirementDate: retirement,
            resalePriceInCents: 4_000,
            extraCosts: [
                ExtraCost(title: "升级", amountInCents: 6_000, date: extraDate)
            ]
        )

        XCTAssertEqual(
            CostCalculator.dailyCost(
                for: item,
                on: try date(year: 2026, month: 8, day: 2, hour: 12),
                calendar: calendar
            ),
            Decimal(50)
        )
        XCTAssertEqual(
            CostCalculator.dailyCost(
                for: item,
                on: try date(year: 2026, month: 8, day: 3, hour: 12),
                calendar: calendar
            ),
            Decimal(160) / 3
        )
        XCTAssertEqual(
            CostCalculator.dailyCost(
                for: item,
                on: try date(year: 2026, month: 8, day: 20, hour: 12),
                calendar: calendar
            ),
            Decimal(30)
        )
        XCTAssertEqual(
            CostCalculator.usageDays(
                for: item,
                on: try date(year: 2026, month: 8, day: 20, hour: 12),
                calendar: calendar
            ),
            4
        )
    }

    func testPerUseCostAndTargetUseNetCost() {
        let item = Item(
            name: "使用次数测试",
            priceInCents: 10_000,
            purchaseDate: .now,
            targetDailyCostInCents: 2_000,
            usageCount: 4,
            retirementDate: .now,
            resalePriceInCents: 2_000,
            extraCosts: [
                ExtraCost(title: "配件", amountInCents: 4_000, date: .now)
            ]
        )

        XCTAssertEqual(CostCalculator.perUseCost(for: item), Decimal(30))
        XCTAssertEqual(CostCalculator.targetUsageDays(for: item), 6)
    }

    private func date(year: Int, month: Int, day: Int, hour: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: hour
        )))
    }
}

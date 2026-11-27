import Foundation
import XCTest

final class GuiwuFormattingTests: XCTestCase {
    func testCurrencyUsesChineseYuanSymbol() {
        XCTAssertEqual(
            GuiwuFormatting.currency(Decimal(string: "15.77")!),
            "¥15.77"
        )
    }

    func testFullDateUsesChineseOrder() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = try XCTUnwrap(calendar.date(from: DateComponents(
            year: 2025,
            month: 10,
            day: 17,
            hour: 12
        )))

        XCTAssertEqual(GuiwuFormatting.fullDate(date), "2025年10月17日")
    }
}

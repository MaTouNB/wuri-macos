import Foundation
import XCTest

final class WidgetContentResolverTests: XCTestCase {
    func testReadFailureReturnsSafeEmptyState() {
        let content = WidgetContentResolver.resolve(
            configuredID: nil,
            configuredName: nil
        ) {
            throw CocoaError(.fileReadCorruptFile)
        }

        XCTAssertEqual(content, .empty)
    }

    func testDeletedConfiguredItemReturnsMissingStateWithoutFallback() {
        let configuredID = UUID()
        let otherItem = Item(
            name: "另一件物品",
            priceInCents: 10_000,
            purchaseDate: .now
        )

        let content = WidgetContentResolver.resolve(
            configuredID: configuredID,
            configuredName: "已删除物品"
        ) {
            [otherItem]
        }

        XCTAssertEqual(content, .missing(name: "已删除物品"))
    }

    func testConfiguredItemIsResolvedByStableID() {
        let expected = Item(
            name: "目标物品",
            priceInCents: 12_345,
            purchaseDate: .now
        )
        let other = Item(
            name: "另一件物品",
            priceInCents: 99_900,
            purchaseDate: .now
        )

        let content = WidgetContentResolver.resolve(
            configuredID: expected.id,
            configuredName: expected.name
        ) {
            [other, expected]
        }

        XCTAssertEqual(content, .item(expected))
    }
}

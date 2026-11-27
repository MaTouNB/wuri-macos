import Foundation
import XCTest

final class WidgetSelectionStoreTests: XCTestCase {
    func testSelectionRoundTrip() {
        let defaults = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let item = Item(
            name: "桌面物品",
            priceInCents: 12_345,
            purchaseDate: .now
        )

        WidgetSelectionStore.save(item, defaults: defaults)

        XCTAssertEqual(
            WidgetSelectionStore.load(defaults: defaults),
            WidgetSelection(id: item.id, name: item.name)
        )
    }

    func testClearingSelectionRemovesStoredValue() {
        let defaults = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let item = Item(
            name: "桌面物品",
            priceInCents: 12_345,
            purchaseDate: .now
        )
        WidgetSelectionStore.save(item, defaults: defaults)

        WidgetSelectionStore.save(nil, defaults: defaults)

        XCTAssertNil(WidgetSelectionStore.load(defaults: defaults))
    }

    private var suiteName: String {
        "GuiwuWidgetSelectionStoreTests"
    }

    private func makeDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}

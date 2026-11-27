import Foundation
import XCTest

final class ItemsStoreTests: XCTestCase {
    @MainActor
    func testInitializationRequestsWidgetRefresh() {
        let rootURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: rootURL) }

        var refreshCount = 0
        _ = ItemsStore(
            repository: ItemRepository(baseURL: rootURL),
            reloadWidgetTimelines: { refreshCount += 1 }
        )

        XCTAssertEqual(refreshCount, 1)
    }

    @MainActor
    func testSaveFailureLeavesPublishedItemsUnchangedAndShowsError() throws {
        let rootURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: rootURL) }

        let blockedBaseURL = rootURL.appendingPathComponent("not-a-directory")
        try Data("blocker".utf8).write(to: blockedBaseURL)

        let store = ItemsStore(
            repository: ItemRepository(baseURL: blockedBaseURL),
            reloadWidgetTimelines: {}
        )
        let item = Item(name: "不会保存", priceInCents: 10_000, purchaseDate: .now)

        store.upsert(item)

        XCTAssertTrue(store.items.isEmpty)
        XCTAssertFalse(store.isDataLocked)
        XCTAssertTrue(store.errorMessage?.hasPrefix("保存失败：") == true)
    }

    @MainActor
    func testUnreadableDataLocksMutationsAndKeepsOriginalBytes() throws {
        let rootURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: rootURL) }

        let repository = ItemRepository(baseURL: rootURL)
        let malformedData = Data("{not valid json".utf8)
        try malformedData.write(to: repository.dataURL, options: .atomic)

        let store = ItemsStore(
            repository: repository,
            reloadWidgetTimelines: {}
        )

        XCTAssertTrue(store.items.isEmpty)
        XCTAssertTrue(store.isDataLocked)
        XCTAssertTrue(store.errorMessage?.hasPrefix("读取数据失败：") == true)

        store.upsert(Item(name: "不应覆盖", priceInCents: 10_000, purchaseDate: .now))

        XCTAssertTrue(store.items.isEmpty)
        XCTAssertEqual(try Data(contentsOf: repository.dataURL), malformedData)
        XCTAssertEqual(
            store.errorMessage,
            "原始数据无法读取。请先导入有效备份，避免覆盖现有文件。"
        )
    }

    @MainActor
    func testIncrementUsagePersistsAndRefreshesWidget() throws {
        let rootURL = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: rootURL) }

        let repository = ItemRepository(baseURL: rootURL)
        let item = Item(
            name: "相机",
            priceInCents: 100_000,
            purchaseDate: .now,
            usageCount: 3
        )
        try repository.save([item])
        var refreshCount = 0
        let store = ItemsStore(
            repository: repository,
            reloadWidgetTimelines: { refreshCount += 1 }
        )

        store.incrementUsage(for: item)

        XCTAssertEqual(store.items.first?.usageCount, 4)
        XCTAssertEqual(try repository.load().first?.usageCount, 4)
        XCTAssertEqual(try repository.load().first?.usageDates?.count, 1)
        XCTAssertEqual(refreshCount, 2)
    }

    private func makeTemporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("GuiwuItemsStoreTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
        return url
    }
}

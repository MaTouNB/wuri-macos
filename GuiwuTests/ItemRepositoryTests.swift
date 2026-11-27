import Foundation
import XCTest

final class ItemRepositoryTests: XCTestCase {
    private var directoryURL: URL!
    private var repository: ItemRepository!

    override func setUpWithError() throws {
        directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("GuiwuTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
        repository = ItemRepository(baseURL: directoryURL)
    }

    override func tearDownWithError() throws {
        if let directoryURL {
            try? FileManager.default.removeItem(at: directoryURL)
        }
        repository = nil
        directoryURL = nil
    }

    func testSaveAndLoadRoundTrip() throws {
        let date = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-08-27T00:00:00Z")
        )
        let expected = [
            Item(
                name: "测试物品",
                priceInCents: 12_345,
                purchaseDate: date,
                targetDailyCostInCents: 250,
                category: .storageNetwork,
                iconName: "externaldrive",
                accent: .green,
                warrantyDate: date.addingTimeInterval(31_536_000),
                usageCount: 8,
                retirementDate: date.addingTimeInterval(2 * 86_400),
                resalePriceInCents: 2_000,
                extraCosts: [
                    ExtraCost(
                        title: "扩容",
                        amountInCents: 3_000,
                        date: date.addingTimeInterval(86_400)
                    )
                ],
                note: "包含全部扩展字段",
                coverImageData: Data([0x01, 0x02, 0x03])
            )
        ]

        try repository.save(expected)

        XCTAssertEqual(try repository.load(), expected)
    }

    func testLegacyJSONWithoutTargetDailyCostStillImports() throws {
        let legacyData = Data(
            """
            [
              {
                "id": "17A31BCE-1ACB-4EB3-915D-114585A902C3",
                "name": "旧版记录",
                "priceInCents": 12345,
                "purchaseDate": "2026-08-27T00:00:00Z"
              }
            ]
            """.utf8
        )

        let imported = try repository.importData(legacyData)

        XCTAssertEqual(imported.count, 1)
        XCTAssertEqual(imported.first?.name, "旧版记录")
        XCTAssertNil(imported.first?.targetDailyCostInCents)
        XCTAssertEqual(imported.first?.category, .computer)
        XCTAssertEqual(imported.first?.iconName, "shippingbox")
        XCTAssertEqual(imported.first?.accent, .blue)
        XCTAssertNil(imported.first?.warrantyDate)
        XCTAssertNil(imported.first?.usageCount)
        XCTAssertTrue(imported.first?.isInService == true)
        XCTAssertTrue(imported.first?.extraCosts.isEmpty == true)
        XCTAssertEqual(imported.first?.note, "")
        XCTAssertNil(imported.first?.coverImageData)
    }

    func testLegacyElectronicProductNameGetsSuggestedIcon() throws {
        let legacyData = Data(
            """
            [
              {
                "id": "8318DAF8-F17A-4C53-B49A-B0B3BD284CC0",
                "name": "MacBook Pro",
                "priceInCents": 500000,
                "purchaseDate": "2025-10-17T00:00:00Z"
              }
            ]
            """.utf8
        )

        let imported = try repository.importData(legacyData)

        XCTAssertEqual(imported.first?.iconName, "laptopcomputer")
    }

    func testImportRejectsBlankItemName() throws {
        let invalidItems = [
            Item(name: "   ", priceInCents: 10_000, purchaseDate: .now)
        ]
        let data = try repository.exportData(invalidItems)

        XCTAssertThrowsError(try repository.importData(data)) { error in
            XCTAssertEqual(error as? ItemRepositoryError, .invalidItem)
        }
    }

    func testMalformedDataIsPreservedBeforeRecovery() throws {
        let malformedData = Data("{not valid json".utf8)
        try malformedData.write(to: repository.dataURL, options: .atomic)

        XCTAssertThrowsError(try repository.load())

        let preservedURL = try XCTUnwrap(repository.preserveUnreadableData())
        XCTAssertEqual(try Data(contentsOf: repository.dataURL), malformedData)
        XCTAssertEqual(try Data(contentsOf: preservedURL), malformedData)
    }

    func testImportRejectsDuplicateIDsAndInvalidExtraCosts() throws {
        let id = UUID()
        let duplicateItems = [
            Item(id: id, name: "设备一", priceInCents: 10_000, purchaseDate: .now),
            Item(id: id, name: "设备二", priceInCents: 20_000, purchaseDate: .now)
        ]

        XCTAssertThrowsError(
            try repository.importData(repository.exportData(duplicateItems))
        )

        let invalidCostItem = Item(
            name: "设备",
            priceInCents: 10_000,
            purchaseDate: .now,
            extraCosts: [
                ExtraCost(title: "", amountInCents: 0, date: .now)
            ]
        )

        XCTAssertThrowsError(
            try repository.importData(repository.exportData([invalidCostItem]))
        )
    }

    func testImportRejectsDuplicateExtraCostIDsAndOverflowingAggregate() throws {
        let costID = UUID()
        let duplicateCosts = Item(
            name: "重复费用",
            priceInCents: 10_000,
            purchaseDate: .now,
            extraCosts: [
                ExtraCost(id: costID, title: "配件", amountInCents: 100, date: .now),
                ExtraCost(id: costID, title: "维修", amountInCents: 200, date: .now)
            ]
        )
        XCTAssertThrowsError(
            try repository.importData(repository.exportData([duplicateCosts]))
        )

        let overflowing = Item(
            name: "超大金额",
            priceInCents: .max,
            purchaseDate: .now,
            extraCosts: [
                ExtraCost(title: "附加费用", amountInCents: 1, date: .now)
            ]
        )
        XCTAssertEqual(overflowing.totalInvestedInCents, .max)
        XCTAssertThrowsError(
            try repository.importData(repository.exportData([overflowing]))
        )
    }
}

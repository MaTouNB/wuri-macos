import Foundation

struct ItemRepository {
    private let fileManager: FileManager
    private let baseURL: URL
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(
        baseURL: URL? = nil,
        fileManager: FileManager = .default
    ) {
        self.fileManager = fileManager
        self.baseURL = baseURL ?? AppGroup.containerURL

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder
    }

    var dataURL: URL {
        baseURL.appendingPathComponent("items.json")
    }

    func load() throws -> [Item] {
        guard fileManager.fileExists(atPath: dataURL.path) else { return [] }
        let data = try Data(contentsOf: dataURL)
        return try decoder.decode([Item].self, from: data)
    }

    func save(_ items: [Item]) throws {
        let directory = dataURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try exportData(items)
        try data.write(to: dataURL, options: .atomic)
    }

    func exportData(_ items: [Item]) throws -> Data {
        try encoder.encode(items)
    }

    func importData(_ data: Data) throws -> [Item] {
        let items = try decoder.decode([Item].self, from: data)
        let uniqueIDs = Set(items.map(\.id))
        guard uniqueIDs.count == items.count,
              items.allSatisfy(Self.isValid) else {
            throw ItemRepositoryError.invalidItem
        }
        return items.sorted { $0.purchaseDate > $1.purchaseDate }
    }

    private static func isValid(_ item: Item) -> Bool {
        let hasValidName = !item.name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty
        let hasValidTarget = item.targetDailyCostInCents.map { $0 > 0 } ?? true
        let hasValidUsageCount = item.usageCount.map { $0 >= 0 } ?? true
        let hasValidUsageDates = (item.usageDates?.count ?? 0) <= (item.usageCount ?? 0)
        let hasValidWarranty = item.warrantyDate.map { $0 >= item.purchaseDate } ?? true
        let hasValidRetirement = item.retirementDate.map { $0 >= item.purchaseDate } ?? true
        let hasValidResale = item.resalePriceInCents.map { $0 >= 0 } ?? true
        let hasValidLifecycle = item.resalePriceInCents == nil || item.retirementDate != nil
        let hasValidExtraCosts = item.extraCosts.allSatisfy { cost in
            !cost.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && cost.amountInCents > 0
                && cost.date >= item.purchaseDate
        }
        let hasUniqueExtraCostIDs = Set(item.extraCosts.map(\.id)).count
            == item.extraCosts.count
        let aggregateCost = item.extraCosts.reduce(Decimal(item.priceInCents)) {
            $0 + Decimal($1.amountInCents)
        }
        let hasValidAggregateCost = aggregateCost <= Decimal(Int64.max)
        let hasValidImage = item.coverImageData.map { $0.count <= 3_000_000 } ?? true

        return hasValidName
            && item.priceInCents > 0
            && !item.iconName.isEmpty
            && hasValidTarget
            && hasValidUsageCount
            && hasValidUsageDates
            && hasValidWarranty
            && hasValidRetirement
            && hasValidResale
            && hasValidLifecycle
            && hasValidExtraCosts
            && hasUniqueExtraCostIDs
            && hasValidAggregateCost
            && hasValidImage
    }

    @discardableResult
    func preserveUnreadableData() throws -> URL? {
        guard fileManager.fileExists(atPath: dataURL.path) else { return nil }
        let backupURL = baseURL.appendingPathComponent(
            "items-corrupt-\(UUID().uuidString).json"
        )
        try fileManager.copyItem(at: dataURL, to: backupURL)
        return backupURL
    }
}

enum ItemRepositoryError: LocalizedError, Equatable {
    case invalidItem

    var errorDescription: String? {
        switch self {
        case .invalidItem:
            "备份中包含无效的物品。"
        }
    }
}

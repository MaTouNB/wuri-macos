import Foundation

enum WidgetDisplayContent: Equatable, Sendable {
    case item(Item)
    case empty
    case missing(name: String)
}

enum WidgetContentResolver {
    static func resolve(
        configuredID: UUID?,
        configuredName: String?,
        loadItems: () throws -> [Item]
    ) -> WidgetDisplayContent {
        guard let items = try? loadItems() else {
            return .empty
        }

        if let configuredID {
            if let item = items.first(where: { $0.id == configuredID }) {
                return .item(item)
            }
            return .missing(name: configuredName ?? "")
        }

        if let firstItem = items.first {
            return .item(firstItem)
        }

        return .empty
    }
}

import Foundation

struct WidgetSelection: Equatable, Sendable {
    let id: UUID
    let name: String
}

enum WidgetSelectionStore {
    private static let itemIDKey = "widget.selectedItemID"
    private static let itemNameKey = "widget.selectedItemName"

    static func load(defaults: UserDefaults = sharedDefaults) -> WidgetSelection? {
        guard let rawID = defaults.string(forKey: itemIDKey),
              let id = UUID(uuidString: rawID) else {
            return nil
        }

        return WidgetSelection(
            id: id,
            name: defaults.string(forKey: itemNameKey) ?? ""
        )
    }

    static func save(
        _ item: Item?,
        defaults: UserDefaults = sharedDefaults
    ) {
        guard let item else {
            defaults.removeObject(forKey: itemIDKey)
            defaults.removeObject(forKey: itemNameKey)
            return
        }

        defaults.set(item.id.uuidString, forKey: itemIDKey)
        defaults.set(item.name, forKey: itemNameKey)
    }

    private static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: AppGroup.identifier) ?? .standard
    }
}

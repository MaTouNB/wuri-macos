import Combine
import Foundation
import WidgetKit

@MainActor
final class ItemsStore: ObservableObject {
    @Published private(set) var items: [Item] = []
    @Published private(set) var isDataLocked = false
    @Published var errorMessage: String?

    private let repository: ItemRepository
    private let reloadWidgetTimelines: () -> Void

    init(
        repository: ItemRepository = ItemRepository(),
        reloadWidgetTimelines: @escaping () -> Void = {
            WidgetCenter.shared.reloadAllTimelines()
        }
    ) {
        self.repository = repository
        self.reloadWidgetTimelines = reloadWidgetTimelines
        reload()
        reloadWidgetTimelines()
    }

    func reload() {
        do {
            items = try repository.load().sorted { $0.purchaseDate > $1.purchaseDate }
            isDataLocked = false
        } catch {
            items = []
            isDataLocked = true
            errorMessage = "读取数据失败：\(error.localizedDescription)"
        }
    }

    func upsert(_ item: Item) {
        guard canModifyData else { return }

        var updatedItems = items
        if let index = updatedItems.firstIndex(where: { $0.id == item.id }) {
            updatedItems[index] = item
        } else {
            updatedItems.append(item)
        }
        updatedItems.sort { $0.purchaseDate > $1.purchaseDate }
        commit(updatedItems)
    }

    func delete(_ item: Item) {
        guard canModifyData else { return }

        var updatedItems = items
        updatedItems.removeAll { $0.id == item.id }
        commit(updatedItems)
    }

    func incrementUsage(for item: Item) {
        guard canModifyData,
              let index = items.firstIndex(where: { $0.id == item.id }),
              let currentCount = items[index].usageCount,
              currentCount < Int.max else { return }

        var updatedItems = items
        updatedItems[index].usageCount = currentCount + 1
        var dates = updatedItems[index].usageDates ?? []
        dates.append(.now)
        updatedItems[index].usageDates = dates
        commit(updatedItems)
    }

    func preferredWidgetItemID() -> UUID? {
        if let savedID = WidgetSelectionStore.load()?.id,
           items.contains(where: { $0.id == savedID }) {
            return savedID
        }
        return items.first?.id
    }

    func selectWidgetItem(_ id: UUID?) {
        let item = id.flatMap { selectedID in
            items.first { $0.id == selectedID }
        }
        WidgetSelectionStore.save(item)
        reloadWidgetTimelines()
    }

    func exportData() throws -> Data {
        try repository.exportData(items)
    }

    func validatedImportItems(from data: Data) throws -> [Item] {
        try repository.importData(data)
    }

    func replaceItems(with importedItems: [Item]) {
        do {
            if isDataLocked {
                try repository.preserveUnreadableData()
            }
            try repository.save(importedItems)
            items = importedItems.sorted { $0.purchaseDate > $1.purchaseDate }
            isDataLocked = false
            reloadWidgetTimelines()
        } catch {
            errorMessage = "恢复失败：\(error.localizedDescription)"
        }
    }

    private var canModifyData: Bool {
        guard !isDataLocked else {
            errorMessage = "原始数据无法读取。请先导入有效备份，避免覆盖现有文件。"
            return false
        }
        return true
    }

    private func commit(_ updatedItems: [Item]) {
        do {
            try repository.save(updatedItems)
            items = updatedItems
            reloadWidgetTimelines()
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
        }
    }
}

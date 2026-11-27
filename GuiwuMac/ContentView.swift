import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var store: ItemsStore

    @State private var selection: SidebarDestination?
    @State private var searchText = ""
    @State private var categoryFilter: ItemCategory?
    @State private var stateFilter: ItemStateFilter = .all
    @State private var sortOption: ItemSortOption = .purchaseDate

    @State private var editorItem: Item?
    @State private var isShowingEditor = false
    @State private var itemPendingDeletion: Item?
    @State private var exportDocument: ItemsDocument?
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var pendingImport: PendingImport?

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 270, ideal: 310)
        } detail: {
            detail
        }
        .toolbar { toolbar }
        .sheet(isPresented: $isShowingEditor) {
            ItemEditorView(item: editorItem) { item in
                store.upsert(item)
                if store.items.contains(where: { $0.id == item.id }) {
                    selection = .item(item.id)
                    store.selectWidgetItem(item.id)
                }
            }
        }
        .alert("删除这件物品？", isPresented: deletionAlertBinding, presenting: itemPendingDeletion) { item in
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                store.delete(item)
                if selection == .item(item.id) {
                    selection = store.items.first.map { .item($0.id) } ?? .statistics
                }
            }
        } message: { item in
            Text("“\(item.name)”及其封面、附加费用和使用记录将从本机与桌面组件中移除。")
        }
        .alert("出现问题", isPresented: errorAlertBinding) {
            Button("好", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "未知错误")
        }
        .alert(
            "恢复这份备份？",
            isPresented: importConfirmationBinding,
            presenting: pendingImport
        ) { candidate in
            Button("取消", role: .cancel) {}
            Button(candidate.items.isEmpty ? "清空并恢复" : "替换当前数据", role: .destructive) {
                store.replaceItems(with: candidate.items)
                selection = candidate.items.first.map { .item($0.id) } ?? .statistics
            }
        } message: { candidate in
            if candidate.items.isEmpty {
                Text("备份中没有物品。继续将清空当前全部数据，此操作无法撤销。")
            } else {
                Text("备份包含 \(candidate.items.count) 件物品及其中嵌入的封面。继续将替换当前全部数据，此操作无法撤销。")
            }
        }
        .fileExporter(
            isPresented: $isExporting,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "物日备份"
        ) { result in
            if case .failure(let error) = result {
                store.errorMessage = "导出失败：\(error.localizedDescription)"
            }
            exportDocument = nil
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                guard url.startAccessingSecurityScopedResource() else {
                    store.errorMessage = "无法读取所选文件。"
                    return
                }
                defer { url.stopAccessingSecurityScopedResource() }
                let items = try store.validatedImportItems(from: Data(contentsOf: url))
                pendingImport = PendingImport(items: items)
            } catch {
                store.errorMessage = "导入失败：\(error.localizedDescription)"
            }
        }
        .onAppear(perform: restoreSelection)
        .onChange(of: selection) { _, destination in
            if case .item(let id) = destination {
                store.selectWidgetItem(id)
            }
        }
        .onChange(of: store.items.map(\.id)) { _, ids in
            if case .item(let id) = selection,
               !ids.contains(id) {
                selection = ids.first.map(SidebarDestination.item) ?? .statistics
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .addItem)) { _ in
            presentNewItem()
        }
        .onOpenURL(perform: openDeepLink)
    }

    private var sidebar: some View {
        Group {
            if store.isDataLocked {
                ContentUnavailableView {
                    Label("数据暂时无法读取", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("请从“更多”菜单导入一份有效备份。原始文件不会被自动覆盖。")
                }
            } else if store.items.isEmpty {
                ContentUnavailableView {
                    Label("还没有电子产品", systemImage: "laptopcomputer.and.iphone")
                } description: {
                    Text("记录价格与购买日期，看看设备平均每天花了多少钱。")
                } actions: {
                    Button("添加第一件物品", action: presentNewItem)
                        .buttonStyle(.borderedProminent)
                }
            } else {
                List(selection: $selection) {
                    Section("概览") {
                        Label("统计", systemImage: "chart.pie")
                            .tag(SidebarDestination.statistics)
                    }

                    Section("电子产品") {
                        if filteredItems.isEmpty {
                            Text("没有符合条件的物品")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(filteredItems) { item in
                                ItemRow(item: item)
                                    .tag(SidebarDestination.item(item.id))
                                    .contextMenu {
                                        Button("编辑") { presentEditor(for: item) }
                                        Divider()
                                        Button("删除", role: .destructive) {
                                            itemPendingDeletion = item
                                        }
                                    }
                            }
                        }
                    }
                }
                .listStyle(.sidebar)
                .listRowSeparator(.hidden)
                .searchable(text: $searchText, prompt: "搜索名称、分类或备注")
            }
        }
        .navigationTitle("物日")
    }

    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .statistics:
            StatisticsView(items: store.items)
        case .item(let id):
            if let item = store.items.first(where: { $0.id == id }) {
                ItemDetailView(
                    item: item,
                    editAction: { presentEditor(for: item) },
                    incrementUsageAction: { store.incrementUsage(for: item) }
                )
            } else {
                ContentUnavailableView("物品不存在", systemImage: "questionmark.folder")
            }
        case nil:
            ContentUnavailableView("选择一件物品", systemImage: "cursorarrow.click")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Button(action: presentNewItem) {
                Label("添加物品", systemImage: "plus")
            }

            if !store.items.isEmpty {
                Menu {
                    Menu("设备分类") {
                        Button {
                            categoryFilter = nil
                        } label: {
                            filterChoiceLabel("全部分类", selected: categoryFilter == nil)
                        }
                        Divider()
                        ForEach(ItemCategory.allCases) { category in
                            Button {
                                categoryFilter = category
                            } label: {
                                filterChoiceLabel(
                                    category.title,
                                    selected: categoryFilter == category
                                )
                            }
                        }
                    }

                    Menu("使用状态") {
                        ForEach(ItemStateFilter.allCases) { state in
                            Button {
                                stateFilter = state
                            } label: {
                                filterChoiceLabel(state.title, selected: stateFilter == state)
                            }
                        }
                    }

                    Divider()

                    Menu("排序方式") {
                        ForEach(ItemSortOption.allCases) { option in
                            Button {
                                sortOption = option
                            } label: {
                                filterChoiceLabel(option.title, selected: sortOption == option)
                            }
                        }
                    }

                    if categoryFilter != nil || stateFilter != .all {
                        Divider()
                        Button("清除筛选", systemImage: "xmark.circle") {
                            categoryFilter = nil
                            stateFilter = .all
                        }
                    }
                } label: {
                    Label("筛选与排序", systemImage: activeFilterIcon)
                }
            }

            Menu {
                Button("导入备份…", systemImage: "square.and.arrow.down") {
                    isImporting = true
                }
                Button("导出备份…", systemImage: "square.and.arrow.up") {
                    do {
                        exportDocument = ItemsDocument(data: try store.exportData())
                        isExporting = true
                    } catch {
                        store.errorMessage = "导出失败：\(error.localizedDescription)"
                    }
                }
            } label: {
                Label("更多", systemImage: "ellipsis.circle")
            }
        }
    }

    private var filteredItems: [Item] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Date()

        return store.items
            .filter { item in
                categoryFilter.map { item.category == $0 } ?? true
            }
            .filter { item in
                switch stateFilter {
                case .all: true
                case .inService: item.isInService
                case .retired: !item.isInService
                }
            }
            .filter { item in
                guard !query.isEmpty else { return true }
                return item.name.localizedCaseInsensitiveContains(query)
                    || item.category.title.localizedCaseInsensitiveContains(query)
                    || item.note.localizedCaseInsensitiveContains(query)
            }
            .sorted { first, second in
                switch sortOption {
                case .purchaseDate:
                    first.purchaseDate > second.purchaseDate
                case .name:
                    first.name.localizedStandardCompare(second.name) == .orderedAscending
                case .dailyCost:
                    CostCalculator.dailyCost(for: first, on: now)
                        > CostCalculator.dailyCost(for: second, on: now)
                case .netCost:
                    first.netCostInCents > second.netCostInCents
                }
            }
    }

    private var activeFilterIcon: String {
        categoryFilter == nil && stateFilter == .all
            ? "line.3.horizontal.decrease.circle"
            : "line.3.horizontal.decrease.circle.fill"
    }

    private func filterChoiceLabel(_ title: String, selected: Bool) -> some View {
        HStack {
            Text(title)
            if selected {
                Image(systemName: "checkmark")
            }
        }
    }

    private var deletionAlertBinding: Binding<Bool> {
        Binding(
            get: { itemPendingDeletion != nil },
            set: { if !$0 { itemPendingDeletion = nil } }
        )
    }

    private var errorAlertBinding: Binding<Bool> {
        Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )
    }

    private var importConfirmationBinding: Binding<Bool> {
        Binding(
            get: { pendingImport != nil },
            set: { if !$0 { pendingImport = nil } }
        )
    }

    private func restoreSelection() {
        guard selection == nil else { return }
        selection = .statistics
    }

    private func presentNewItem() {
        editorItem = nil
        isShowingEditor = true
    }

    private func presentEditor(for item: Item) {
        editorItem = item
        isShowingEditor = true
    }

    private func openDeepLink(_ url: URL) {
        guard url.scheme == "guiwu",
              url.host == "item",
              let id = UUID(uuidString: url.lastPathComponent),
              store.items.contains(where: { $0.id == id }) else { return }
        selection = .item(id)
    }
}

private struct PendingImport: Identifiable {
    let id = UUID()
    let items: [Item]
}

private enum SidebarDestination: Hashable {
    case statistics
    case item(UUID)
}

private enum ItemStateFilter: String, CaseIterable, Identifiable {
    case all
    case inService
    case retired

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "全部状态"
        case .inService: "在用"
        case .retired: "已停用"
        }
    }
}

private enum ItemSortOption: String, CaseIterable, Identifiable {
    case purchaseDate
    case name
    case dailyCost
    case netCost

    var id: String { rawValue }

    var title: String {
        switch self {
        case .purchaseDate: "购入日期"
        case .name: "名称"
        case .dailyCost: "日均成本"
        case .netCost: "净成本"
        }
    }
}

private struct ItemRow: View {
    let item: Item

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            row(at: context.date)
        }
    }

    private func row(at date: Date) -> some View {
        HStack(spacing: 12) {
            ItemIconView(iconName: item.iconName, accent: item.accent, size: 36)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text(rowSubtitle(at: date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(GuiwuFormatting.currency(CostCalculator.dailyCost(for: item, on: date)))
                .font(.callout.monospacedDigit().weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }

    private func rowSubtitle(at date: Date) -> String {
        let days = CostCalculator.usageDays(for: item, on: date)
        return item.isInService
            ? "\(item.category.title) · \(days) 天"
            : "\(item.category.title) · 已停用"
    }
}

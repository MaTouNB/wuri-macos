import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ItemEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let item: Item?
    let onSave: (Item) -> Void

    @State private var name: String
    @State private var priceText: String
    @State private var purchaseDate: Date
    @State private var targetDailyCostText: String

    @State private var category: ItemCategory
    @State private var iconName: String
    @State private var accent: ItemAccent
    @State private var hasWarranty: Bool
    @State private var warrantyDate: Date
    @State private var tracksUsage: Bool
    @State private var usageCountText: String
    @State private var isInService: Bool
    @State private var retirementDate: Date
    @State private var resalePriceText: String
    @State private var extraCosts: [ExtraCostDraft]
    @State private var note: String
    @State private var coverImageData: Data?

    @State private var isShowingIconPicker = false
    @State private var isImportingImage = false
    @State private var validationMessage: String?

    init(item: Item?, onSave: @escaping (Item) -> Void) {
        self.item = item
        self.onSave = onSave

        let calendar = Calendar.current
        _name = State(initialValue: item?.name ?? "")
        _priceText = State(initialValue: item.map(Self.priceString) ?? "")
        _purchaseDate = State(initialValue: item?.purchaseDate ?? .now)
        _targetDailyCostText = State(
            initialValue: item?.targetDailyCostInCents.map(Self.moneyString) ?? ""
        )
        _category = State(initialValue: item?.category ?? .computer)
        _iconName = State(initialValue: item?.iconName ?? ItemCategory.computer.defaultIconName)
        _accent = State(initialValue: item?.accent ?? .blue)
        _hasWarranty = State(initialValue: item?.warrantyDate != nil)
        _warrantyDate = State(
            initialValue: item?.warrantyDate
                ?? calendar.date(byAdding: .year, value: 1, to: .now)
                ?? .now
        )
        _tracksUsage = State(initialValue: item?.usageCount != nil)
        _usageCountText = State(initialValue: item?.usageCount.map(String.init) ?? "0")
        _isInService = State(initialValue: item?.isInService ?? true)
        _retirementDate = State(initialValue: item?.retirementDate ?? .now)
        _resalePriceText = State(
            initialValue: item?.resalePriceInCents.map(Self.moneyString) ?? ""
        )
        _extraCosts = State(
            initialValue: item?.extraCosts.map(ExtraCostDraft.init) ?? []
        )
        _note = State(initialValue: item?.note ?? "")
        _coverImageData = State(initialValue: item?.coverImageData)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(item == nil ? "添加电子产品" : "编辑电子产品")
                    .font(.title2.weight(.semibold))
                Spacer()
                Text("图片会压缩并包含在 JSON 备份中")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Form {
                Section("基本信息") {
                    HStack(spacing: 16) {
                        ItemIconView(iconName: iconName, accent: accent, size: 58)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(ElectronicIconCatalog.icons.first(where: { $0.name == iconName })?.title ?? "设备")
                                .font(.body.weight(.medium))
                            Text("\(category.title) · \(accent.title)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if ElectronicIconCatalog.suggestedIconName(for: name) != nil {
                            Button("按名称推荐", action: applySuggestedIcon)
                        }
                        Button("选择图标…") { isShowingIconPicker = true }
                    }

                    Picker("设备分类", selection: $category) {
                        ForEach(ItemCategory.allCases) { category in
                            Text(category.title).tag(category)
                        }
                    }

                    TextField("名称", text: $name, prompt: Text("例如：MacBook Pro"))
                    moneyField(title: "购入价格", text: $priceText, prompt: "0.00")
                    CalendarDateField(
                        title: "购入日期",
                        selection: $purchaseDate,
                        maximumDate: .now
                    )
                }

                Section("使用价值") {
                    moneyField(
                        title: "目标日均",
                        text: $targetDailyCostText,
                        prompt: "可选"
                    )

                    Text("目标留空时只计算当前日均；附加费用会计入总成本。")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Toggle("记录使用次数", isOn: $tracksUsage)
                    if tracksUsage {
                        HStack {
                            Text("当前使用次数")
                            Spacer()
                            TextField("0", text: $usageCountText)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 140)
                            Text("次")
                                .foregroundStyle(.secondary)
                        }
                    }

                    Toggle("设置保修到期日", isOn: $hasWarranty)
                    if hasWarranty {
                        CalendarDateField(
                            title: "保修到期",
                            selection: $warrantyDate,
                            minimumDate: purchaseDate
                        )
                    }

                    Toggle("仍在使用", isOn: $isInService)
                    if !isInService {
                        CalendarDateField(
                            title: "停用或售出日期",
                            selection: $retirementDate,
                            minimumDate: purchaseDate,
                            maximumDate: .now
                        )
                        moneyField(
                            title: "回收或售出金额",
                            text: $resalePriceText,
                            prompt: "可选"
                        )
                    }
                }

                Section("附加费用") {
                    if extraCosts.isEmpty {
                        Text("可以记录维修、升级配件或服务费用。")
                            .foregroundStyle(.secondary)
                    }

                    ForEach($extraCosts) { $draft in
                        HStack(spacing: 10) {
                            TextField("费用名称", text: $draft.title)
                                .frame(minWidth: 130)
                            Text("¥")
                                .foregroundStyle(.secondary)
                            TextField("金额", text: $draft.amountText)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 90)
                            CalendarDateField(
                                title: nil,
                                accessibilityTitle: "费用日期",
                                selection: $draft.date,
                                minimumDate: purchaseDate,
                                maximumDate: .now
                            )
                            Button(role: .destructive) {
                                extraCosts.removeAll { $0.id == draft.id }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .help("移除这项费用")
                        }
                    }

                    Button("添加费用", systemImage: "plus.circle") {
                        extraCosts.append(
                            ExtraCostDraft(
                                title: "",
                                amountText: "",
                                date: max(purchaseDate, .now)
                            )
                        )
                    }
                }

                Section("封面与备注") {
                    HStack(alignment: .top, spacing: 16) {
                        coverPreview

                        VStack(alignment: .leading, spacing: 8) {
                            Button("选择图片…") { isImportingImage = true }
                            if coverImageData != nil {
                                Button("移除图片", role: .destructive) {
                                    coverImageData = nil
                                }
                            }
                            Text("最多保留 1200 px 的单张 JPEG 封面。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    TextEditor(text: $note)
                        .frame(minHeight: 76)
                        .overlay(alignment: .topLeading) {
                            if note.isEmpty {
                                Text("添加备注，例如序列号、配置或使用场景…")
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 6)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }
                        }
                }
            }
            .formStyle(.grouped)

            if let validationMessage {
                Label(validationMessage, systemImage: "exclamationmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("取消", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("保存", action: save)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 620, height: 720)
        .sheet(isPresented: $isShowingIconPicker) {
            ElectronicIconPickerView(
                iconName: $iconName,
                accent: $accent,
                category: $category
            )
        }
        .fileImporter(
            isPresented: $isImportingImage,
            allowedContentTypes: [.image]
        ) { result in
            importImage(result)
        }
    }

    @ViewBuilder
    private var coverPreview: some View {
        if let coverImageData,
           let image = NSImage(data: coverImageData) {
            Image(nsImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 160, height: 96)
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: GuiwuDesign.cornerRadius,
                        style: .continuous
                    )
                )
        } else {
            VStack(spacing: 8) {
                Image(systemName: "photo")
                    .font(.title2)
                Text("暂无封面")
                    .font(.caption)
            }
            .foregroundStyle(.secondary)
            .frame(width: 160, height: 96)
            .background(
                GuiwuDesign.secondaryCanvas.opacity(0.5),
                in: RoundedRectangle(
                    cornerRadius: GuiwuDesign.cornerRadius,
                    style: .continuous
                )
            )
        }
    }

    private func moneyField(
        title: String,
        text: Binding<String>,
        prompt: String
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("¥")
                .foregroundStyle(.secondary)
            TextField(prompt, text: text)
                .multilineTextAlignment(.trailing)
                .frame(width: 140)
        }
    }

    private func applySuggestedIcon() {
        guard let suggestion = ElectronicIconCatalog.suggestedIconName(for: name) else { return }
        iconName = suggestion
        if let icon = ElectronicIconCatalog.icons.first(where: { $0.name == suggestion }) {
            category = icon.category
        }
    }

    private func importImage(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let hasSecurityAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasSecurityAccess { url.stopAccessingSecurityScopedResource() }
            }
            let data = try Data(contentsOf: url)
            coverImageData = try ImageDataProcessor.normalizedJPEGData(from: data)
            validationMessage = nil
        } catch {
            validationMessage = "图片导入失败：\(error.localizedDescription)"
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            validationMessage = "请输入物品名称。"
            return
        }

        guard let cents = parsePositiveCents(priceText) else {
            validationMessage = "请输入有效的购入价格。"
            return
        }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let purchaseDay = calendar.startOfDay(for: purchaseDate)
        guard purchaseDay <= today else {
            validationMessage = "购入日期不能晚于今天。"
            return
        }

        let trimmedTarget = targetDailyCostText
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let targetDailyCostInCents: Int64?
        if trimmedTarget.isEmpty {
            targetDailyCostInCents = nil
        } else if let targetCents = parsePositiveCents(trimmedTarget) {
            targetDailyCostInCents = targetCents
        } else {
            validationMessage = "目标日均成本需为大于 0 的金额，或留空。"
            return
        }

        let parsedUsageCount: Int?
        if tracksUsage {
            guard let count = Int(usageCountText), count >= 0 else {
                validationMessage = "使用次数需为大于或等于 0 的整数。"
                return
            }
            parsedUsageCount = count
        } else {
            parsedUsageCount = nil
        }

        if hasWarranty,
           calendar.startOfDay(for: warrantyDate) < purchaseDay {
            validationMessage = "保修到期日不能早于购入日期。"
            return
        }

        let parsedRetirementDate: Date?
        let parsedResalePrice: Int64?
        if isInService {
            parsedRetirementDate = nil
            parsedResalePrice = nil
        } else {
            let retirementDay = calendar.startOfDay(for: retirementDate)
            guard retirementDay >= purchaseDay,
                  retirementDay <= today else {
                validationMessage = "停用日期需介于购入日期和今天之间。"
                return
            }
            parsedRetirementDate = retirementDay

            let trimmedResale = resalePriceText
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedResale.isEmpty {
                parsedResalePrice = nil
            } else if let resale = parseNonnegativeCents(trimmedResale) {
                parsedResalePrice = resale
            } else {
                validationMessage = "请输入有效的回收或售出金额，或留空。"
                return
            }
        }

        var parsedExtraCosts: [ExtraCost] = []
        for draft in extraCosts {
            let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty,
                  let amount = parsePositiveCents(draft.amountText) else {
                validationMessage = "每项附加费用都需要名称和大于 0 的金额。"
                return
            }
            let costDay = calendar.startOfDay(for: draft.date)
            guard costDay >= purchaseDay,
                  costDay <= today else {
                validationMessage = "附加费用日期需介于购入日期和今天之间。"
                return
            }
            parsedExtraCosts.append(
                ExtraCost(
                    id: draft.id,
                    title: title,
                    amountInCents: amount,
                    date: costDay
                )
            )
        }

        onSave(Item(
            id: item?.id ?? UUID(),
            name: trimmedName,
            priceInCents: cents,
            purchaseDate: purchaseDay,
            targetDailyCostInCents: targetDailyCostInCents,
            category: category,
            iconName: iconName,
            accent: accent,
            warrantyDate: hasWarranty ? calendar.startOfDay(for: warrantyDate) : nil,
            usageCount: parsedUsageCount,
            usageDates: parsedUsageCount == item?.usageCount ? item?.usageDates : nil,
            retirementDate: parsedRetirementDate,
            resalePriceInCents: parsedResalePrice,
            extraCosts: parsedExtraCosts,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            coverImageData: coverImageData
        ))
        dismiss()
    }

    private func parsePositiveCents(_ value: String) -> Int64? {
        guard let cents = parseNonnegativeCents(value), cents > 0 else { return nil }
        return cents
    }

    private func parseNonnegativeCents(_ value: String) -> Int64? {
        let normalized = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let amount = Decimal(
            string: normalized,
            locale: Locale(identifier: "en_US_POSIX")
        ), amount >= 0 else { return nil }

        var cents = amount * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &cents, 0, .plain)
        let number = NSDecimalNumber(decimal: rounded)
        guard number != .notANumber,
              rounded <= Decimal(Int64.max) else { return nil }
        return number.int64Value
    }

    private static func priceString(_ item: Item) -> String {
        moneyString(item.priceInCents)
    }

    private static func moneyString(_ cents: Int64) -> String {
        NSDecimalNumber(decimal: Decimal(cents) / 100).stringValue
    }
}

private struct CalendarDateField: View {
    let title: String?
    var accessibilityTitle: String? = nil
    @Binding var selection: Date
    var minimumDate: Date? = nil
    var maximumDate: Date? = nil

    @State private var isShowingCalendar = false

    private let calendar = Calendar.current

    var body: some View {
        HStack {
            if let title {
                Text(title)
                Spacer()
            }

            Button {
                isShowingCalendar = true
            } label: {
                Label(
                    GuiwuFormatting.fullDate(selection),
                    systemImage: "calendar"
                )
                .monospacedDigit()
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(accessibilityTitle ?? title ?? "选择日期")
            .accessibilityValue(GuiwuFormatting.fullDate(selection))
            .popover(isPresented: $isShowingCalendar, arrowEdge: .bottom) {
                calendarPopover
            }
        }
    }

    private var calendarPopover: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(accessibilityTitle ?? title ?? "选择日期")
                .font(.headline)

            DatePicker(
                accessibilityTitle ?? title ?? "选择日期",
                selection: $selection,
                in: validRange,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()

            Divider()

            HStack {
                if validRange.contains(today) {
                    Button("今天") {
                        selection = today
                    }
                }

                Spacer()

                Button("完成") {
                    isShowingCalendar = false
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 330)
    }

    private var today: Date {
        calendar.startOfDay(for: .now)
    }

    private var validRange: ClosedRange<Date> {
        let fallbackMinimum = calendar.date(
            from: DateComponents(year: 1900, month: 1, day: 1)
        ) ?? Date(timeIntervalSince1970: 0)
        let fallbackMaximum = calendar.date(
            byAdding: .year,
            value: 100,
            to: today
        ) ?? today
        let lower = calendar.startOfDay(for: minimumDate ?? fallbackMinimum)
        let requestedUpper = calendar.startOfDay(for: maximumDate ?? fallbackMaximum)
        return lower...max(lower, requestedUpper)
    }
}

private struct ExtraCostDraft: Identifiable {
    let id: UUID
    var title: String
    var amountText: String
    var date: Date

    init(
        id: UUID = UUID(),
        title: String,
        amountText: String,
        date: Date
    ) {
        self.id = id
        self.title = title
        self.amountText = amountText
        self.date = date
    }

    init(_ cost: ExtraCost) {
        id = cost.id
        title = cost.title
        amountText = NSDecimalNumber(
            decimal: Decimal(cost.amountInCents) / 100
        ).stringValue
        date = cost.date
    }
}

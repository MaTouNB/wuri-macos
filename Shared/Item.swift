import Foundation

struct Item: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var priceInCents: Int64
    var purchaseDate: Date
    var targetDailyCostInCents: Int64?

    var category: ItemCategory
    var iconName: String
    var accent: ItemAccent
    var warrantyDate: Date?
    var usageCount: Int?
    var usageDates: [Date]?
    var retirementDate: Date?
    var resalePriceInCents: Int64?
    var extraCosts: [ExtraCost]
    var note: String
    var coverImageData: Data?

    init(
        id: UUID = UUID(),
        name: String,
        priceInCents: Int64,
        purchaseDate: Date,
        targetDailyCostInCents: Int64? = nil,
        category: ItemCategory = .computer,
        iconName: String = "shippingbox",
        accent: ItemAccent = .blue,
        warrantyDate: Date? = nil,
        usageCount: Int? = nil,
        usageDates: [Date]? = nil,
        retirementDate: Date? = nil,
        resalePriceInCents: Int64? = nil,
        extraCosts: [ExtraCost] = [],
        note: String = "",
        coverImageData: Data? = nil
    ) {
        self.id = id
        self.name = name
        self.priceInCents = priceInCents
        self.purchaseDate = purchaseDate
        self.targetDailyCostInCents = targetDailyCostInCents
        self.category = category
        self.iconName = iconName
        self.accent = accent
        self.warrantyDate = warrantyDate
        self.usageCount = usageCount
        self.usageDates = usageDates
        self.retirementDate = retirementDate
        self.resalePriceInCents = resalePriceInCents
        self.extraCosts = extraCosts
        self.note = note
        self.coverImageData = coverImageData
    }

    var isInService: Bool {
        retirementDate == nil
    }

    var totalExtraCostInCents: Int64 {
        extraCosts.reduce(0) {
            Self.clampedAdding($0, $1.amountInCents)
        }
    }

    var totalInvestedInCents: Int64 {
        Self.clampedAdding(priceInCents, totalExtraCostInCents)
    }

    var netCostInCents: Int64 {
        Self.clampedSubtracting(
            totalInvestedInCents,
            resalePriceInCents ?? 0
        )
    }

    func investedCostInCents(
        asOf date: Date,
        calendar: Calendar = .current
    ) -> Int64 {
        let day = calendar.startOfDay(for: date)
        guard calendar.startOfDay(for: purchaseDate) <= day else { return 0 }
        return extraCosts
            .filter { calendar.startOfDay(for: $0.date) <= day }
            .reduce(priceInCents) {
                Self.clampedAdding($0, $1.amountInCents)
            }
    }

    func netCostInCents(
        asOf date: Date,
        calendar: Calendar = .current
    ) -> Int64 {
        let invested = investedCostInCents(asOf: date, calendar: calendar)
        guard let retirementDate,
              calendar.startOfDay(for: retirementDate)
                <= calendar.startOfDay(for: date) else { return invested }
        return Self.clampedSubtracting(
            invested,
            resalePriceInCents ?? 0
        )
    }

    static func clampedAdding(_ lhs: Int64, _ rhs: Int64) -> Int64 {
        let (result, overflow) = lhs.addingReportingOverflow(rhs)
        guard overflow else { return result }
        return rhs >= 0 ? .max : .min
    }

    static func clampedSubtracting(_ lhs: Int64, _ rhs: Int64) -> Int64 {
        let (result, overflow) = lhs.subtractingReportingOverflow(rhs)
        guard overflow else { return result }
        return rhs >= 0 ? .min : .max
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case priceInCents
        case purchaseDate
        case targetDailyCostInCents
        case category
        case iconName
        case accent
        case warrantyDate
        case usageCount
        case usageDates
        case retirementDate
        case resalePriceInCents
        case extraCosts
        case note
        case coverImageData
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        priceInCents = try container.decode(Int64.self, forKey: .priceInCents)
        purchaseDate = try container.decode(Date.self, forKey: .purchaseDate)
        targetDailyCostInCents = try container.decodeIfPresent(
            Int64.self,
            forKey: .targetDailyCostInCents
        )
        category = try container.decodeIfPresent(ItemCategory.self, forKey: .category) ?? .computer
        iconName = try container.decodeIfPresent(String.self, forKey: .iconName)
            ?? ElectronicIconCatalog.suggestedIconName(for: name)
            ?? "shippingbox"
        accent = try container.decodeIfPresent(ItemAccent.self, forKey: .accent) ?? .blue
        warrantyDate = try container.decodeIfPresent(Date.self, forKey: .warrantyDate)
        usageCount = try container.decodeIfPresent(Int.self, forKey: .usageCount)
        usageDates = try container.decodeIfPresent([Date].self, forKey: .usageDates)
        retirementDate = try container.decodeIfPresent(Date.self, forKey: .retirementDate)
        resalePriceInCents = try container.decodeIfPresent(Int64.self, forKey: .resalePriceInCents)
        extraCosts = try container.decodeIfPresent([ExtraCost].self, forKey: .extraCosts) ?? []
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        coverImageData = try container.decodeIfPresent(Data.self, forKey: .coverImageData)
    }
}

struct ExtraCost: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var title: String
    var amountInCents: Int64
    var date: Date

    init(
        id: UUID = UUID(),
        title: String,
        amountInCents: Int64,
        date: Date
    ) {
        self.id = id
        self.title = title
        self.amountInCents = amountInCents
        self.date = date
    }
}

enum ItemCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case computer
    case mobile
    case audioVideo
    case imaging
    case gaming
    case storageNetwork
    case peripheral
    case smartHome
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .computer: "电脑"
        case .mobile: "移动设备"
        case .audioVideo: "影音"
        case .imaging: "影像"
        case .gaming: "游戏"
        case .storageNetwork: "存储与网络"
        case .peripheral: "外设"
        case .smartHome: "智能家居"
        case .other: "其他"
        }
    }

    var defaultIconName: String {
        switch self {
        case .computer: "laptopcomputer"
        case .mobile: "iphone"
        case .audioVideo: "headphones"
        case .imaging: "camera"
        case .gaming: "gamecontroller"
        case .storageNetwork: "externaldrive"
        case .peripheral: "keyboard"
        case .smartHome: "homepod"
        case .other: "shippingbox"
        }
    }
}

enum ItemAccent: String, Codable, CaseIterable, Identifiable, Sendable {
    case blue
    case cyan
    case purple
    case orange
    case green
    case pink
    case gray

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blue: "蓝色"
        case .cyan: "青色"
        case .purple: "紫色"
        case .orange: "橙色"
        case .green: "绿色"
        case .pink: "粉色"
        case .gray: "灰色"
        }
    }
}

struct ElectronicIcon: Identifiable, Hashable, Sendable {
    let name: String
    let title: String
    let category: ItemCategory

    var id: String { name }
}

enum ElectronicIconCatalog {
    static let icons: [ElectronicIcon] = [
        ElectronicIcon(name: "laptopcomputer", title: "笔记本电脑", category: .computer),
        ElectronicIcon(name: "desktopcomputer", title: "台式电脑", category: .computer),
        ElectronicIcon(name: "display", title: "显示器", category: .computer),
        ElectronicIcon(name: "macstudio", title: "迷你主机", category: .computer),
        ElectronicIcon(name: "memorychip", title: "芯片", category: .computer),
        ElectronicIcon(name: "cpu", title: "处理器", category: .computer),

        ElectronicIcon(name: "iphone", title: "手机", category: .mobile),
        ElectronicIcon(name: "ipad", title: "平板电脑", category: .mobile),
        ElectronicIcon(name: "applewatch", title: "智能手表", category: .mobile),
        ElectronicIcon(name: "apps.iphone", title: "移动设备", category: .mobile),
        ElectronicIcon(name: "battery.100", title: "移动电源", category: .mobile),

        ElectronicIcon(name: "headphones", title: "头戴耳机", category: .audioVideo),
        ElectronicIcon(name: "airpodspro", title: "无线耳机", category: .audioVideo),
        ElectronicIcon(name: "hifispeaker", title: "音箱", category: .audioVideo),
        ElectronicIcon(name: "tv", title: "电视", category: .audioVideo),
        ElectronicIcon(name: "microphone", title: "麦克风", category: .audioVideo),
        ElectronicIcon(name: "music.note.list", title: "播放器", category: .audioVideo),

        ElectronicIcon(name: "camera", title: "相机", category: .imaging),
        ElectronicIcon(name: "video", title: "摄像机", category: .imaging),
        ElectronicIcon(name: "web.camera", title: "网络摄像头", category: .imaging),
        ElectronicIcon(name: "photo.on.rectangle", title: "影像设备", category: .imaging),

        ElectronicIcon(name: "gamecontroller", title: "游戏手柄", category: .gaming),
        ElectronicIcon(name: "arcade.stick.console", title: "街机控制器", category: .gaming),
        ElectronicIcon(name: "playstation.logo", title: "游戏主机", category: .gaming),
        ElectronicIcon(name: "visionpro", title: "头戴设备", category: .gaming),

        ElectronicIcon(name: "externaldrive", title: "外置硬盘", category: .storageNetwork),
        ElectronicIcon(name: "internaldrive", title: "内置硬盘", category: .storageNetwork),
        ElectronicIcon(name: "externaldrive.connected.to.line.below", title: "NAS", category: .storageNetwork),
        ElectronicIcon(name: "wifi.router", title: "路由器", category: .storageNetwork),
        ElectronicIcon(name: "network", title: "网络设备", category: .storageNetwork),
        ElectronicIcon(name: "opticaldiscdrive", title: "光驱", category: .storageNetwork),

        ElectronicIcon(name: "keyboard", title: "键盘", category: .peripheral),
        ElectronicIcon(name: "computermouse", title: "鼠标", category: .peripheral),
        ElectronicIcon(name: "printer", title: "打印机", category: .peripheral),
        ElectronicIcon(name: "scanner", title: "扫描仪", category: .peripheral),
        ElectronicIcon(name: "cable.connector", title: "线材", category: .peripheral),
        ElectronicIcon(name: "powerplug", title: "充电器", category: .peripheral),

        ElectronicIcon(name: "homepod", title: "智能音箱", category: .smartHome),
        ElectronicIcon(name: "lightbulb", title: "智能灯", category: .smartHome),
        ElectronicIcon(name: "appletv", title: "电视盒子", category: .smartHome),
        ElectronicIcon(name: "thermometer.medium", title: "传感器", category: .smartHome),
        ElectronicIcon(name: "lock.shield", title: "智能门锁", category: .smartHome),

        ElectronicIcon(name: "shippingbox", title: "其他设备", category: .other),
        ElectronicIcon(name: "wrench.and.screwdriver", title: "工具设备", category: .other),
        ElectronicIcon(name: "questionmark.square", title: "未分类", category: .other)
    ]

    static func icons(for category: ItemCategory) -> [ElectronicIcon] {
        icons.filter { $0.category == category }
    }

    static func suggestedIconName(for text: String) -> String? {
        let normalized = text.lowercased()
        let mappings: [(keywords: [String], icon: String)] = [
            (["macbook", "笔记本", "laptop"], "laptopcomputer"),
            (["imac", "台式", "desktop"], "desktopcomputer"),
            (["显示器", "monitor", "display"], "display"),
            (["iphone", "手机", "phone"], "iphone"),
            (["ipad", "平板", "tablet"], "ipad"),
            (["watch", "手表"], "applewatch"),
            (["airpods", "耳机", "headphone"], "headphones"),
            (["音箱", "speaker", "homepod"], "hifispeaker"),
            (["相机", "camera"], "camera"),
            (["摄像", "video"], "video"),
            (["手柄", "controller"], "gamecontroller"),
            (["nas"], "externaldrive.connected.to.line.below"),
            (["ssd", "硬盘", "drive"], "externaldrive"),
            (["路由", "router"], "wifi.router"),
            (["键盘", "keyboard"], "keyboard"),
            (["鼠标", "mouse"], "computermouse"),
            (["打印机", "printer"], "printer"),
            (["充电", "charger"], "powerplug")
        ]

        return mappings.first { entry in
            entry.keywords.contains { normalized.contains($0) }
        }?.icon
    }
}

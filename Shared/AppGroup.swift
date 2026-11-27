import Foundation

enum AppGroup {
    private static let fallbackIdentifier = "235RU2HLL4.com.karl.guiwu.shared"

    static var identifier: String {
        Bundle.main.object(forInfoDictionaryKey: "GuiwuAppGroupIdentifier") as? String
            ?? fallbackIdentifier
    }

    static var containerURL: URL {
        if let sharedURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: identifier
        ) {
            return sharedURL
        }

        let fallback = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("Guiwu", isDirectory: true)

        try? FileManager.default.createDirectory(
            at: fallback,
            withIntermediateDirectories: true
        )
        return fallback
    }
}


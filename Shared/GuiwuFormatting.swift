import Foundation

enum GuiwuFormatting {
    static let locale = Locale(identifier: "zh_Hans_CN")

    static func currency(_ amount: Decimal) -> String {
        amount.formatted(
            .currency(code: "CNY")
                .locale(locale)
        )
    }

    static func currency(cents: Int64) -> String {
        currency(Decimal(cents) / 100)
    }

    static func fullDate(_ date: Date) -> String {
        date.formatted(
            .dateTime
                .year()
                .month()
                .day()
                .locale(locale)
        )
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(
            .dateTime
                .month()
                .day()
                .locale(locale)
        )
    }
}

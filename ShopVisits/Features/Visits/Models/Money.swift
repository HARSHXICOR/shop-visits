import Foundation

/// Money is kept in paise, as whole numbers, so adding it up never drifts.
enum Money {
    static let currencyCode = "INR"
    /// 9,99,99,999 rupees. Far above a real order, and safe to multiply and add.
    static let maxPaise = 99_999_999 * 100

    static func text(_ paise: Int) -> String {
        (Decimal(paise) / 100).formatted(.currency(code: currencyCode).precision(.fractionLength(paise % 100 == 0 ? 0 : 2)))
    }

    /// What someone typed, in paise. nil if it isn't an amount, so a typing
    /// mistake is never saved as a different number.
    static func paise(from text: String, locale: Locale = .current) -> Int? {
        let plain = text
            .replacingOccurrences(of: locale.groupingSeparator ?? ",", with: "")
            .replacingOccurrences(of: locale.decimalSeparator ?? ".", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard plain.wholeMatch(of: /[0-9]{1,8}(\.[0-9]{0,2})?/) != nil,
              let amount = Decimal(string: plain, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return NSDecimalNumber(decimal: amount * 100).intValue
    }

    /// An amount as it would be typed, to fill in a text field.
    static func typed(_ paise: Int, locale: Locale = .current) -> String {
        (Decimal(paise) / 100).formatted(.number.grouping(.never).precision(.fractionLength(0...2)).locale(locale))
    }
}

import Foundation

/// Who to ask for at a shop, and how to reach them.
struct ShopContact: Codable, Equatable, Sendable {
    var name = ""
    var phone = ""

    /// Used when a number is typed without a country code.
    static let defaultCountryCode = "91"

    var isEmpty: Bool { name.isEmpty && phone.isEmpty }

    /// Digits only, with the country code. nil if it can't be a phone number.
    var internationalDigits: String? {
        var digits = phone.filter { $0.isASCII && $0.isNumber }
        if !phone.trimmingCharacters(in: .whitespaces).hasPrefix("+") {
            if digits.hasPrefix("00") {
                digits.removeFirst(2)
            } else {
                if digits.hasPrefix("0") { digits.removeFirst() }
                if digits.count == 10 { digits = Self.defaultCountryCode + digits }
            }
        }
        return (8...15).contains(digits.count) ? digits : nil
    }

    var callURL: URL? { internationalDigits.flatMap { URL(string: "tel:+\($0)") } }
    /// Opens WhatsApp, or its web page if the app isn't installed.
    var whatsAppURL: URL? { internationalDigits.flatMap { URL(string: "https://wa.me/\($0)") } }
}

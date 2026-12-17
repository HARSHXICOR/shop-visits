import Foundation

/// One line of an order: what, how many, and the price of one.
struct OrderItem: Codable, Hashable, Sendable {
    var name: String
    var quantity: Int
    var pricePaise: Int

    var totalPaise: Int { quantity * pricePaise }

    enum CodingKeys: String, CodingKey {
        case name, quantity
        case pricePaise = "price_paise"
    }
}

extension [OrderItem] {
    var totalPaise: Int { reduce(0) { $0 + $1.totalPaise } }
}

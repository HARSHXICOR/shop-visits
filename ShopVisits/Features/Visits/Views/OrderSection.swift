import SwiftUI

/// What was ordered, shown once the outcome is "Order placed". Optional, so a
/// visit can still be logged in a few seconds.
struct OrderSection: View {
    @Bindable var viewModel: LogVisitViewModel

    var body: some View {
        Section {
            ForEach($viewModel.items) { $item in
                VStack(alignment: .leading, spacing: Spacing.s) {
                    HStack {
                        TextField("Item", text: $item.name)
                            .font(.headline)
                            .textInputAutocapitalization(.words)
                        Button("Remove \(item.name.isEmpty ? "item" : item.name)", systemImage: "trash", role: .destructive) {
                            viewModel.removeItem(item.id)
                        }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: Size.minimumTarget, minHeight: Size.minimumTarget)
                    }
                    AmountField(title: "Price each", text: $item.price)
                    Stepper("Quantity: \(item.quantity)", value: $item.quantity, in: 1...VisitLimits.quantity)
                }
                .buttonStyle(.borderless) // otherwise a tap anywhere on the row removes it
            }
            if viewModel.pastItems.isEmpty {
                Button("Add item", systemImage: "plus") { viewModel.addItem() }
            } else {
                Menu {
                    Button("New item", systemImage: "plus") { viewModel.addItem() }
                    Section("Ordered before") {
                        ForEach(viewModel.pastItems, id: \.self) { item in
                            Button("\(item.name), \(Money.text(item.pricePaise))") { viewModel.addItem(item) }
                        }
                    }
                } label: {
                    Label("Add item", systemImage: "plus").frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } header: {
            Text("Order")
        } footer: {
            if viewModel.orderTotal > 0 {
                Text("Order total: \(Money.text(viewModel.orderTotal))")
            } else {
                Text(viewModel.features.showsBalance ? "Optional. Add items to track what the shop owes." : "Optional.")
            }
        }
    }
}

struct AmountField: View {
    let title: String
    @Binding var text: String
    var placeholder = "0"

    var body: some View {
        // Not LabeledContent, which makes VoiceOver read the title twice.
        HStack(spacing: Spacing.xs) {
            Text(title).accessibilityHidden(true)
            Spacer()
            Text("₹").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(placeholder, text: $text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 120)
                .accessibilityLabel("\(title), in rupees")
        }
    }
}

enum BalanceText {
    static func make(_ paise: Int) -> String {
        switch paise {
        case 0: "nothing owed"
        case ..<0: "\(Money.text(-paise)) paid in advance"
        default: "\(Money.text(paise)) owed"
        }
    }
}

import SwiftUI

struct ContactRow: View {
    let contact: ShopContact

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            if !contact.name.isEmpty { Text(contact.name).font(.headline) }
            if !contact.phone.isEmpty { Text(contact.phone).foregroundStyle(.secondary).textSelection(.enabled) }
            if let call = contact.callURL, let whatsApp = contact.whatsAppURL {
                HStack(spacing: Spacing.m) {
                    Link(destination: call) { label("Call", "phone.fill") }
                    Link(destination: whatsApp) { label("WhatsApp", "message.fill") }
                }
                .buttonStyle(.bordered) // also keeps the two taps apart inside a list row
            }
        }
        .padding(.vertical, Spacing.s)
    }

    private func label(_ title: String, _ image: String) -> some View {
        Label(title, systemImage: image).frame(maxWidth: .infinity, minHeight: Size.minimumTarget)
    }
}

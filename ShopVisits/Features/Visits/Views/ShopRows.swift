import SwiftUI

/// A shop to go back to.
struct FollowUpRow: View {
    let shop: Shop
    let dueText: String
    let isDue: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(shop.name).font(.headline)
            if !shop.area.isEmpty {
                Text(shop.area).font(.subheadline).foregroundStyle(.secondary)
            }
            StatusBadge(text: dueText, systemImage: isDue ? "bell.fill" : "calendar", tone: isDue ? .warning : .neutral)
                .padding(.top, Spacing.xs)
        }
        .padding(.vertical, Spacing.s)
        .accessibilityElement(children: .combine)
    }
}

/// A shop already on record, offered in the form.
struct ShopSuggestionRow: View {
    let shop: Shop
    let today: Date

    var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: "clock.arrow.circlepath").foregroundStyle(Color.brand).accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text(shop.name).foregroundStyle(Color.primary)
                Text(([shop.area].filter { !$0.isEmpty } + ["Last visit \(shop.lastVisit.formatted(date: .abbreviated, time: .omitted))"])
                    .joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Color(.secondaryLabel)) // .secondary would be a faint tint in a button
                if let due = shop.followUpDue {
                    StatusBadge(text: "Follow-up: \(FollowUp.text(due: due, today: today))",
                                systemImage: due <= today ? "bell.fill" : "calendar",
                                tone: due <= today ? .warning : .neutral)
                }
            }
        }
        .frame(minHeight: Size.minimumTarget)
        .accessibilityElement(children: .combine)
    }
}

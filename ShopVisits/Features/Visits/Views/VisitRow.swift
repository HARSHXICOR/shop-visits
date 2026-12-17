import SwiftUI

struct VisitRow: View {
    let visit: Visit
    let status: SyncStatus
    var showsDate = false
    /// The shop's page spells these out below the row instead.
    var showsSummary = true
    @ScaledMetric(relativeTo: .headline) private var iconSize = Size.minimumTarget

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            Image(systemName: Outcome(rawValue: visit.outcome)?.systemImage ?? "storefront")
                .font(.headline)
                .foregroundStyle(Color.brand)
                .frame(width: min(iconSize, 68), height: min(iconSize, 68))
                .background(Color.brand.opacity(0.12), in: .rect(cornerRadius: Radius.control))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(visit.shopName).font(.headline)
                if !visit.shopArea.isEmpty {
                    Text(visit.shopArea).font(.subheadline).foregroundStyle(.secondary)
                }
                Text("\(visit.outcome) · \(visit.createdAt.formatted(date: showsDate ? .abbreviated : .omitted, time: .shortened))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !visit.note.isEmpty {
                    Text(visit.note).font(.subheadline)
                }
                if showsSummary, let summary {
                    Text(summary).font(.subheadline).foregroundStyle(.secondary)
                }
                StatusBadge(text: status.text, systemImage: status.systemImage, tone: status.tone)
                    .padding(.top, Spacing.xs)
            }
        }
        .padding(.vertical, Spacing.s)
        .accessibilityElement(children: .combine)
    }

    private var summary: String? {
        var parts: [String] = []
        let total = visit.items.totalPaise
        if total > 0 { parts.append("Order \(Money.text(total))") }
        if visit.collectedPaise > 0 { parts.append("Collected \(Money.text(visit.collectedPaise))") }
        if visit.photoCount > 0 { parts.append(visit.photoCount == 1 ? "1 photo" : "\(visit.photoCount) photos") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

import SwiftUI

/// The order, payment, notes and photos of one visit. Empty if it has none.
struct VisitDetails: View {
    let visit: Visit
    @State private var opened: VisitPhoto?

    var body: some View {
        let items = visit.items
        VStack(alignment: .leading, spacing: Spacing.s) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                line("\(item.quantity) × \(item.name)", Money.text(item.totalPaise))
            }
            if items.count > 1 { line("Order total", Money.text(items.totalPaise)).bold() }
            if visit.collectedPaise > 0 { line("Collected", Money.text(visit.collectedPaise)) }
            if visit.adjustmentPaise != 0 {
                line("Balance corrected", (visit.adjustmentPaise > 0 ? "+" : "") + Money.text(visit.adjustmentPaise))
            }
            if !visit.stockNote.isEmpty { note("Stock", visit.stockNote) }
            if !visit.competitorNote.isEmpty { note("Competitors", visit.competitorNote) }
            if visit.photoCount > 0 {
                ScrollView(.horizontal) {
                    HStack(spacing: Spacing.s) {
                        ForEach(visit.photos) { photo in
                            Button { opened = photo } label: { PhotoThumbnail(id: photo.id, jpeg: photo.jpeg) }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(photo.kind) photo")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .font(.subheadline)
        .sheet(item: $opened) { PhotoViewer(photo: $0) }
    }

    private func line(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
            Spacer()
            Text(value).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).foregroundStyle(.secondary)
            Text(text)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct PhotoViewer: View {
    let photo: VisitPhoto
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let image = UIImage(data: photo.jpeg) {
                    Image(uiImage: image).resizable().scaledToFit().accessibilityLabel("\(photo.kind) photo")
                } else {
                    ContentUnavailableView("Can't show this photo", systemImage: "photo")
                }
            }
            .navigationTitle(photo.kind)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

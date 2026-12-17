import SwiftUI

struct SyncSummaryCard: View {
    let synced: Int
    let total: Int
    var refused = 0
    let isSyncing: Bool
    let onSync: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private var waiting: Int { total - synced }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                details
            } else {
                GoldenSplit {
                    details
                    ProgressRing(
                        progress: total == 0 ? 0 : Double(synced) / Double(total),
                        systemImage: waiting == 0 ? "checkmark" : "arrow.up",
                        tint: waiting == 0 ? .success : .brand
                    )
                }
            }
        }
        .padding(.vertical, Spacing.s)
    }

    private var message: String {
        if waiting == 0 { return "The server has every visit." }
        if refused == 0 { return "The rest are safe on this phone and retry by themselves." }
        return refused == 1 ? "One visit needs fixing. Tap it below." : "\(refused) visits need fixing. Tap them below."
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(waiting == 0 ? "All synced" : "\(synced) of \(total) synced")
                .font(.title2.bold())
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if waiting > 0 {
                Button(action: onSync) {
                    Text("Sync now").font(.headline).frame(minHeight: Size.minimumTarget)
                }
                .buttonStyle(.borderless)
                .disabled(isSyncing)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

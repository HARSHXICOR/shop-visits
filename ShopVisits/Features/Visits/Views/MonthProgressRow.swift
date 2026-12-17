import SwiftUI

/// This month's visits, sales and payments, against the target if there is one.
struct MonthProgressRow: View {
    let progress: MonthProgress
    let target: MonthlyTarget?
    let features: Set<Feature>

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            goal("Visits", value: progress.visits, of: target?.visits) { $0.formatted() }
            if features.contains(.orders) {
                goal("Sales", value: progress.salesPaise, of: target?.salesPaise, text: Money.text)
            }
            if features.contains(.payments) {
                goal("Collected", value: progress.collectedPaise, of: nil, text: Money.text)
            }
        }
        .padding(.vertical, Spacing.s)
    }

    private func goal(_ title: String, value: Int, of target: Int?, text: (Int) -> String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                Spacer()
                Text(target.map { "\(text(value)) of \(text($0))" } ?? text(value))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if let target, target > 0 {
                ProgressView(value: min(Double(value) / Double(target), 1)).tint(value >= target ? .success : .brand)
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

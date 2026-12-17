import SwiftUI

struct ProgressRing: View {
    let progress: Double
    let systemImage: String
    var tint = Color.brand
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.15), lineWidth: Spacing.s)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(tint, style: StrokeStyle(lineWidth: Spacing.s, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: systemImage)
                .font(.title2.weight(.semibold))
                .foregroundStyle(tint)
        }
        .padding(Spacing.xs)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 89)
        .animation(reduceMotion ? nil : .smooth, value: progress)
        .accessibilityHidden(true) // the text beside it says the same thing
    }
}

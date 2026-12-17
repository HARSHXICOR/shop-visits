import SwiftUI

/// The optional parts of the app, each switched on or off with a tap.
/// Pairs, with any odd one out across the full width. One column when text is very large.
struct FeatureTiles: View {
    let viewModel: TodayViewModel
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let features = Feature.allCases
        let perRow = typeSize.isAccessibilitySize ? 1 : 2
        return Grid(horizontalSpacing: Spacing.m, verticalSpacing: Spacing.m) {
            ForEach(Array(stride(from: 0, to: features.count, by: perRow)), id: \.self) { start in
                let row = features[start..<min(start + perRow, features.count)]
                GridRow {
                    ForEach(row) { feature in
                        FeatureTile(feature: feature, isOn: Binding { viewModel.features.enabled.contains(feature) }
                                    set: { viewModel.setFeature(feature, on: $0) })
                            .gridCellColumns(row.count == perRow ? 1 : perRow)
                    }
                }
            }
        }
    }
}

private struct FeatureTile: View {
    let feature: Feature
    @Binding var isOn: Bool
    @ScaledMetric(relativeTo: .title2) private var iconHeight: CGFloat = 28

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.card)
        Button { isOn.toggle() } label: {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack {
                    Image(systemName: feature.systemImage).foregroundStyle(isOn ? Color.brand : Color.secondary)
                    Spacer()
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isOn ? Color.brand : Color.secondary)
                }
                .font(.title2)
                .frame(height: iconHeight) // icons differ, and the titles should line up
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(feature.title).font(.headline).foregroundStyle(Color.primary)
                    Text(feature.detail).font(.footnote).foregroundStyle(Color.primary.opacity(0.7))
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Spacing.m)
            // Fills the row's height, so that neighbours match.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(isOn ? Color.brand.opacity(StatusBadge.backgroundOpacity) : .clear, in: shape)
            .background(Color(.secondarySystemGroupedBackground), in: shape)
            .overlay(shape.strokeBorder(isOn ? Color.brand : .clear, lineWidth: 2))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        // VoiceOver treats it as the switch it is.
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) {
                Text(feature.title)
                Text(feature.detail)
            }
        }
    }
}

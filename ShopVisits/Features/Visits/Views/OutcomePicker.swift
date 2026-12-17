import SwiftUI

/// Four large tiles: quicker to hit while standing in a shop than a menu.
struct OutcomePicker: View {
    @Binding var selection: Outcome?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let column = GridItem(.flexible(), spacing: Spacing.m)
        LazyVGrid(columns: typeSize.isAccessibilitySize ? [column] : [column, column], spacing: Spacing.m) {
            ForEach(Outcome.allCases) { tile($0) }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func tile(_ outcome: Outcome) -> some View {
        let isSelected = selection == outcome
        return Button { selection = outcome } label: {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack {
                    Image(systemName: outcome.systemImage)
                    Spacer()
                    if isSelected { Image(systemName: "checkmark.circle.fill") }
                }
                .font(.title3)
                .accessibilityHidden(true)
                Text(outcome.rawValue).font(.subheadline.weight(.semibold))
            }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, minHeight: 89, alignment: .leading)
            .foregroundStyle(isSelected ? Color.onBrand : Color.primary)
            .background(isSelected ? Color.brand : Color(.secondarySystemGroupedBackground),
                        in: .rect(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

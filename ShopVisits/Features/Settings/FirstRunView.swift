import SwiftUI

/// The one screen a new user sees before their visits: which optional parts of
/// the app they want. The same choices are in Settings afterwards.
struct FirstRunView: View {
    let viewModel: TodayViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text("Choose what you need")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                    Text("You can always log visits, even without signal. Add the extras you use, and change them later in Settings.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                FeatureTiles(viewModel: viewModel)
            }
            .padding(Spacing.l)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .bottomAction {
            Button("Start") { viewModel.features.finishSetUp() }
        }
    }
}

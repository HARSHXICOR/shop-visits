import SwiftUI

struct LogVisitView: View {
    @State var viewModel: LogVisitViewModel
    @State private var confirmDiscard = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Shop") {
                    TextField("Shop name", text: $viewModel.shopName)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                }
                Section("Outcome") {
                    OutcomePicker(selection: $viewModel.outcome)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                Section("Note") {
                    TextField("Optional", text: $viewModel.note, axis: .vertical)
                        .lineLimit(3...)
                        .accessibilityLabel("Note, optional")
                }
                if let message = viewModel.tooLongMessage {
                    Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(Color.warning)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .contentMargins(.horizontal, Spacing.l, for: .scrollContent)
            .bottomAction {
                Button("Save visit") {
                    if viewModel.save() { dismiss() }
                }
                .disabled(!viewModel.canSave)
            }
            .navigationTitle("Log visit")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(viewModel.hasInput)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if viewModel.hasInput { confirmDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog("Discard this visit?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                        Button("Discard", role: .destructive) { dismiss() }
                    }
                }
            }
            .alert("Visit not saved", isPresented: $viewModel.saveFailed) {
            } message: {
                Text("The phone couldn't store it. What you typed is still here, so please try again.")
            }
        }
    }
}

import SwiftUI

struct LogVisitView: View {
    @State var viewModel: LogVisitViewModel
    @State private var confirmDiscard = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                shopSection
                if !viewModel.suggestions.isEmpty {
                    Section("Visited before") {
                        ForEach(viewModel.suggestions) { shop in
                            Button { viewModel.choose(shop) } label: {
                                ShopSuggestionRow(shop: shop, today: viewModel.today)
                            }
                        }
                    }
                }
                Section("Outcome") {
                    OutcomePicker(selection: $viewModel.outcome)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                if viewModel.outcome == .followUp {
                    Section("Follow up") {
                        DatePicker("Go back on", selection: $viewModel.followUpOn,
                                   in: viewModel.today..., displayedComponents: .date)
                    }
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

    @ViewBuilder private var shopSection: some View {
        Section {
            if viewModel.isShopFixed {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(viewModel.shopName).font(.headline)
                    if !viewModel.shopArea.isEmpty {
                        Text(viewModel.shopArea).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            } else {
                TextField("Shop name", text: $viewModel.shopName)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                TextField("Area or street (optional)", text: $viewModel.shopArea)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
            }
        } header: {
            Text("Shop")
        } footer: {
            if let notice = viewModel.followUpNotice {
                Text(notice)
            } else if let known = viewModel.knownShop {
                Text("Visited before. Last time: \(known.lastOutcome), \(known.lastVisit.formatted(date: .abbreviated, time: .omitted)).")
            } else if !viewModel.isShopFixed {
                Text("Add an area to tell branches with the same name apart.")
            }
        }
    }
}

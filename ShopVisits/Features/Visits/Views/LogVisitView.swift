import SwiftUI

struct LogVisitView: View {
    @State var viewModel: LogVisitViewModel
    @State private var confirmDiscard = false
    @State private var photoKind = PhotoKind.shelf
    @State private var isTakingPhoto = false
    @State private var cameraDenied = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Form {
                if viewModel.isRestored {
                    Label("Picked up where you left off. Cancel to start again.", systemImage: "arrow.uturn.backward")
                        .foregroundStyle(.secondary)
                }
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
                if viewModel.outcome == .orderPlaced && viewModel.features.contains(.orders) { OrderSection(viewModel: viewModel) }
                if viewModel.features.contains(.payments) {
                    Section {
                        if viewModel.features.showsBalance {
                            AmountField(title: "Owed before", text: $viewModel.owedBefore, placeholder: viewModel.recordedBalanceText)
                        }
                        AmountField(title: "Amount collected", text: $viewModel.collected)
                    } header: {
                        Text("Payment")
                    } footer: {
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            if let balance = viewModel.balanceAfter { Text("After this visit: \(BalanceText.make(balance)).") }
                            if let notice = viewModel.adjustmentNotice { Text(notice) }
                        }
                    }
                }
                if viewModel.features.contains(.photos) {
                    PhotoSection(viewModel: viewModel, kind: $photoKind, isTakingPhoto: $isTakingPhoto, cameraDenied: $cameraDenied)
                }
                Section("Note") {
                    TextField("Optional", text: $viewModel.note, axis: .vertical)
                        .lineLimit(3...)
                        .accessibilityLabel("Note, optional")
                }
                if viewModel.features.contains(.notes) {
                    Section("Stock and competitors") {
                        TextField("What is running low or missing", text: $viewModel.stockNote, axis: .vertical)
                            .accessibilityLabel("Stock note, optional")
                        TextField("Competitor prices or offers", text: $viewModel.competitorNote, axis: .vertical)
                            .accessibilityLabel("Competitor note, optional")
                    }
                }
                if viewModel.features.contains(.contacts) {
                    Section("Shop contact") {
                        TextField("Owner's name", text: $viewModel.contact.name)
                            .textContentType(.name)
                            .textInputAutocapitalization(.words)
                        TextField("Phone number", text: $viewModel.contact.phone)
                            .textContentType(.telephoneNumber)
                            .keyboardType(.phonePad)
                    }
                }
                if let message = viewModel.tooLongMessage ?? viewModel.amountMessage {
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
            .navigationTitle(viewModel.isFixing ? "Fix visit" : "Log visit")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(viewModel.hasInput)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if viewModel.hasInput { confirmDiscard = true } else { dismiss() }
                    }
                    .confirmationDialog(viewModel.isFixing ? "Discard your changes?" : "Discard this visit?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                        Button("Discard", role: .destructive) {
                            viewModel.close()
                            dismiss()
                        }
                    }
                }
            }
            .task(id: viewModel.draftVersion) {
                // Once typing pauses. Leaving the app keeps it at once.
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                viewModel.keepDraft()
            }
            .onChange(of: scenePhase) { if scenePhase != .active { viewModel.keepDraft() } }
            .camera(isPresented: $isTakingPhoto, isDenied: $cameraDenied) { image in
                let kind = photoKind
                Task { await viewModel.addPhoto(kind) { image.jpegData(compressionQuality: 0.9) } }
            }
            .alert("Photo not added", isPresented: $viewModel.photoFailed) {
            } message: {
                Text("That photo couldn't be read. Please try another one.")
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

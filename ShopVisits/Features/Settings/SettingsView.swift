import SwiftUI

/// What to show in the app. Also the one screen a new user sees first.
struct SettingsView: View {
    let viewModel: TodayViewModel
    let isFirstRun: Bool
    let onDeleteAccount: () async -> Bool
    @State private var confirmDelete = false
    @State private var isDeleting = false
    @State private var deleteFailed = false
    @State private var notificationsDenied = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Form {
                if isFirstRun {
                    Section {
                        Text("Visits are saved on this phone, and sync when there is signal.")
                    }
                }
                Section {
                    ForEach(Feature.allCases) { feature in
                        Toggle(isOn: Binding { viewModel.features.enabled.contains(feature) }
                               set: { viewModel.setFeature(feature, on: $0) }) {
                            Text(feature.title)
                            Text(feature.detail)
                        }
                    }
                } header: {
                    Text("Show in the app")
                } footer: {
                    Text(isFirstRun ? "You can change these later in Settings, in the account menu."
                                    : "Switching something off hides it. Nothing already saved is deleted.")
                }
                if notificationsDenied && viewModel.features.enabled.contains(.reminders) {
                    Section {
                        Text("Notifications are off for this app, so reminders can't appear.")
                        Button("Open iPhone Settings") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        }
                    }
                }
                if !isFirstRun {
                    Section {
                        if isDeleting {
                            ProgressView("Deleting account…")
                        } else {
                            Button("Delete account", role: .destructive) { confirmDelete = true }
                        }
                    } header: {
                        Text("Account")
                    } footer: {
                        Text(Self.version)
                    }
                }
            }
            .disabled(isDeleting)
            .interactiveDismissDisabled(isDeleting)
            .alert("Delete your account?", isPresented: $confirmDelete) {
                Button("Delete account", role: .destructive) { Task { await deleteAccount() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes your account, shops, visits, payments and photos, from this phone and the server. Nothing is kept, and it can't be undone.")
            }
            .alert("Account not deleted", isPresented: $deleteFailed) {
            } message: {
                Text("This needs signal. Check your connection and try again.")
            }
            .navigationTitle(isFirstRun ? "Choose what you need" : "Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(isFirstRun ? "Start" : "Done") { dismiss() }.disabled(isDeleting)
                }
            }
        }
        .task(id: scenePhase) { notificationsDenied = await viewModel.notificationsDenied() }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    private func deleteAccount() async {
        isDeleting = true
        deleteFailed = await !onDeleteAccount()
        isDeleting = false
    }
}

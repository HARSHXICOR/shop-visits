import SwiftUI

/// What to show in the app, and the account.
struct SettingsView: View {
    let viewModel: TodayViewModel
    let onDeleteAccount: () async -> Bool
    @State private var confirmDelete = false
    @State private var isDeleting = false
    @State private var deleteFailed = false
    @State private var notificationsDenied = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xl) {
                    section("Show in the app", footer: "Switching something off hides it. Nothing already saved is deleted.") {
                        FeatureTiles(viewModel: viewModel)
                        if notificationsDenied && viewModel.features.enabled.contains(.reminders) { notificationsCard }
                    }
                    section("Account", footer: Self.version) { accountCard }
                }
                .padding(Spacing.l)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .background(Color(.systemGroupedBackground))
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
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.disabled(isDeleting)
                }
            }
        }
        .task(id: scenePhase) { notificationsDenied = await viewModel.notificationsDenied() }
    }

    private func section(_ title: String, footer: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            content()
            Text(footer).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var notificationsCard: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Label("Notifications are off for this app, so reminders can't appear.", systemImage: "bell.slash")
                .foregroundStyle(Color.warning)
            Button("Open iPhone Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.headline)
            .frame(minHeight: Size.minimumTarget)
        }
        .settingsCard()
    }

    private var accountCard: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Label {
                VStack(alignment: .leading) {
                    Text(viewModel.user.name).font(.headline)
                    if let email = viewModel.user.email, email != viewModel.user.name {
                        Text(email).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } icon: {
                Image(systemName: "person.crop.circle").font(.title2).foregroundStyle(Color.brand)
            }
            .accessibilityElement(children: .combine)
            Divider()
            if isDeleting {
                ProgressView("Deleting account…").frame(minHeight: Size.minimumTarget)
            } else {
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label("Delete account", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: Size.minimumTarget, alignment: .leading)
                        .contentShape(.rect)
                }
                .foregroundStyle(.red)
            }
        }
        .settingsCard()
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

private extension View {
    func settingsCard() -> some View {
        padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Radius.card))
    }
}

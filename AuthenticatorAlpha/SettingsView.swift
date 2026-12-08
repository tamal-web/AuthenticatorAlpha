import SwiftUI
import ClerkKit

struct SecurityView: View {
    var vault: VaultStore
    @Binding var showAuth: Bool
    @Environment(Clerk.self) private var clerk
    @State private var recovery = false
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 25) {
                    Text("Peace of mind.").font(.system(size: 34, weight: .bold, design: .rounded)).tracking(-1)
                    Text("A few small steps. A safer digital life.").font(.subheadline).foregroundStyle(.secondary)
                    VStack(spacing: 16) {
                        BrandMark(size: 78)
                        Text("Your vault, protected").font(.title2.bold())
                        Text("\(vault.visible.count) \(vault.visible.count == 1 ? "account" : "accounts") stored in your device’s Keychain.")
                            .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding(28).frame(maxWidth: .infinity).background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 24))
                    VStack(alignment: .leading, spacing: 20) {
                        Label("Device lock", systemImage: "faceid").font(.headline)
                        Text("Require Face ID, Touch ID, or your device passcode when you return to Alpha.").font(.subheadline).foregroundStyle(.secondary)
                        Toggle("Lock my vault", isOn: Binding(get: { vault.lockEnabled }, set: { enabled in Task { await vault.setLock(enabled) } }))
                    }.padding(22).background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 22))
                    VStack(alignment: .leading, spacing: 18) {
                        HStack { Label("Encrypted cloud backup", systemImage: "icloud").font(.headline); Spacer() }
                        Text("Keep your accounts in sync across devices. Your recovery key encrypts your vault before it leaves this device.")
                            .font(.subheadline).foregroundStyle(.secondary).lineSpacing(3)
                        Label(vault.syncMessage, systemImage: vault.lastSync == nil ? "iphone" : "checkmark.icloud")
                            .font(.caption).foregroundStyle(Color.alphaTeal)
                        if let lastSync = vault.lastSync { Text("Last synced \(lastSync.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary) }
                        if clerk.user == nil {
                            AlphaButton(title: "Sign in to sync", icon: "arrow.right") { showAuth = true }
                            Text("Your local vault stays separate from your signed-in vault.").font(.caption).foregroundStyle(.secondary)
                        } else {
                            AlphaButton(title: "Sync now", icon: "arrow.triangle.2.circlepath", busy: vault.isSyncing) {
                                Task {
                                    do {
                                        guard let token = try await clerk.auth.getToken() else { throw VaultError.message("Sign in again to sync your vault.") }
                                        await vault.sync(token: token)
                                    } catch { vault.error = error.localizedDescription }
                                }
                            }
                            Button { recovery = true } label: { Label("Manage recovery key", systemImage: "key").font(.subheadline.weight(.semibold)) }
                            if !SyncAPI.configured { InlineNotice(text: "Cloud sync will be available once the sync service is connected. Your local codes are ready to use.") }
                        }
                    }.padding(22).background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 22))
                    InlineNotice(text: "Keep backup codes from each service in a safe place. They help you sign in if you lose access to your authenticator.", symbol: "lightbulb")
                }.padding(24).frame(maxWidth: 650).frame(maxWidth: .infinity)
            }.background(Color.alphaCanvas).navigationTitle("Security").navigationBarTitleDisplayMode(.inline)
                .sheet(isPresented: $recovery) { RecoveryKeyView(vault: vault) }
                .onChange(of: scenePhase) { _, phase in if phase == .background { recovery = false } }
        }
    }
}

struct RecoveryKeyView: View {
    @Environment(\.dismiss) private var dismiss
    var vault: VaultStore
    @State private var key = ""
    @State private var input = ""
    @State private var revealed = false
    @State private var message: String?
    @State private var copied = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BrandMark(size: 64)
                    Text("The key to your vault.").font(.title.bold())
                    Text("Save this recovery key in a password manager. You’ll need the same key to restore your encrypted backup on another device. Alpha can’t recover it for you.")
                        .font(.subheadline).foregroundStyle(.secondary).lineSpacing(4)
                    if revealed {
                        Text(key).font(.body.monospaced()).textSelection(.enabled).padding(20).frame(maxWidth: .infinity)
                            .background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 16))
                        AlphaButton(title: copied ? "Copied" : "Copy recovery key", icon: copied ? "checkmark" : "doc.on.doc") {
                            UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: key]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)])
                            copied = true
                        }
                    } else {
                        AlphaButton(title: "Reveal recovery key", icon: "key") {
                            Task {
                                await vault.unlock()
                                guard !vault.locked, vault.error == nil else { return }
                                do { key = try vault.recoveryKey(); revealed = true } catch { message = error.localizedDescription }
                            }
                        }
                    }
                    Divider()
                    FormField(title: "Restore from another device") { SecureField("Paste your saved recovery key", text: $input).textInputAutocapitalization(.never).autocorrectionDisabled() }
                    Button("Use this recovery key") {
                        do { try vault.restoreKey(input); key = ""; revealed = false; input = ""; message = "Recovery key saved. Tap Sync now to restore your accounts." }
                        catch { message = error.localizedDescription }
                    }.disabled(input.isEmpty || vault.isSyncing)
                    Text("Restoring a key replaces the key on this device. Use the key that belongs to your cloud backup.").font(.caption).foregroundStyle(.secondary)
                    if let message { InlineNotice(text: message) }
                }.padding(24)
            }.background(Color.alphaCanvas).navigationTitle("Recovery key").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(.alphaTeal)
    }
}

struct SettingsView: View {
    var vault: VaultStore
    @Binding var showAuth: Bool
    @Environment(Clerk.self) private var clerk
    @AppStorage("usesLocalVault") private var usesLocalVault = false
    @AppStorage("appearance") private var appearance = "system"
    @State private var signingOut = false
    @State private var confirmSignOut = false
    @State private var importMessage: String?
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 15) {
                        BrandMark(size: 56)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(clerk.user == nil ? "On-device account" : "Your Alpha account").font(.headline)
                            Text(clerk.user?.primaryEmailAddress?.emailAddress ?? "Private. Offline. Always with you.").font(.caption).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 12)
                    if clerk.user == nil { Button("Sign in or create an account") { showAuth = true } }
                }
                Section("Make it yours") {
                    Picker(selection: $appearance) {
                        Text("System").tag("system"); Text("Light").tag("light"); Text("Dark").tag("dark")
                    } label: { Label("Appearance", systemImage: "circle.lefthalf.filled") }
                }
                Section("Good to know") {
                    NavigationLink { HelpView() } label: { Label("How Alpha works", systemImage: "questionmark.circle") }
                    NavigationLink { PrivacyView() } label: { Label("Privacy & storage", systemImage: "hand.raised") }
                    LabeledContent { Text("1.0").foregroundStyle(.secondary) } label: { Label("Version", systemImage: "info.circle") }
                }
                if clerk.user != nil {
                    Section {
                        Button("Import on-device accounts") {
                            do { let count = try vault.importLocalAccounts(); importMessage = "Imported \(count) accounts. Your on-device originals are unchanged. Sync to back them up." }
                            catch { vault.error = error.localizedDescription }
                        }
                        if let importMessage { Text(importMessage).font(.caption).foregroundStyle(.secondary) }
                    } header: { Text("Bring your codes with you") } footer: { Text("Copy accounts added in local mode into this signed-in vault.") }
                    Section {
                        Button(signingOut ? "Signing out…" : "Sign out", role: .destructive) { confirmSignOut = true }.disabled(signingOut || vault.isSyncing)
                    } footer: { Text("Your vault remains securely stored on this device and becomes available when you sign back in to the same account.") }
                } else if usesLocalVault {
                    Section { Button("Return to welcome screen") { usesLocalVault = false } }
                }
                Section { HStack { Spacer(); VStack(spacing: 7) { Text("alpha").font(.title2.bold()).tracking(-1); Text("A safer everyday.").font(.caption).foregroundStyle(.secondary) }; Spacer() }.listRowBackground(Color.clear).padding(.vertical, 15) }
            }.navigationTitle("Settings")
                .confirmationDialog("Sign out of Alpha?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                    Button("Sign out", role: .destructive) {
                        signingOut = true
                        Task {
                            do { try await clerk.auth.signOut(); usesLocalVault = false }
                            catch { vault.error = error.localizedDescription }
                            signingOut = false
                        }
                    }
                }
        }
    }
}

struct HelpView: View {
    var body: some View {
        List {
            Section("1. Connect an account") { Text("On the website or app you want to protect, open Security → Two-factor authentication and choose an authenticator app. In Alpha, tap Add account to scan its QR code or enter its setup key.") }
            Section("2. Use your code") { Text("When that service asks for a verification code, open Alpha and tap the code to copy it. Codes refresh automatically and work offline. Set your iPhone’s date and time to automatic for accurate codes.") }
            Section("3. Keep a way back in") { Text("Save each service’s backup codes. For cloud sync, sign into the same Alpha account on both devices, restore the same recovery key, and tap Sync now. Save the recovery key outside Alpha before changing devices.") }
            Section("Supported accounts") { Text("Alpha supports standard time-based (TOTP) QR codes, SHA-1/256/512, 6 or 8 digits, and refresh intervals from 15 to 120 seconds. Push approvals, HOTP, and bulk transfer QR codes aren’t supported.") }
        }.navigationTitle("How Alpha works").navigationBarTitleDisplayMode(.inline)
    }
}

struct PrivacyView: View {
    var body: some View {
        List {
            Section("On your device") { Text("Account details and setup keys are stored in the iOS Keychain and are available only while the device is unlocked. Codes are calculated on your device. Clipboard copies expire and aren’t shared with other devices.") }
            Section("Your Alpha account") { Text("Email and password authentication is processed by our authentication provider. Your Alpha sign-in password is separate from your vault recovery key.") }
            Section("When you sync") { Text("Your vault is encrypted with AES-GCM on your device. The sync service stores the encrypted backup associated with your account ID. The recovery key stays on your device unless you copy it. Anyone with the recovery key and access to the backup can decrypt it.") }
            Section("Separate vaults") { Text("Local mode and each signed-in account have separate vaults. Signing out does not delete codes. Accounts removed locally are removed from the cloud backup the next time you sync; sync other devices to apply that removal there too.") }
        }.navigationTitle("Privacy & storage").navigationBarTitleDisplayMode(.inline)
    }
}

import SwiftUI
import ClerkKit

struct ContentView: View {
    @Environment(Clerk.self) private var clerk
    @Environment(\.scenePhase) private var scenePhase
    @State private var vault = VaultStore()
    @AppStorage("usesLocalVault") private var usesLocalVault = false
    @State private var selectedTab = 0
    @State private var search = ""
    @State private var favoritesOnly = false
    @State private var adding = false
    @State private var showAuth = false
    @State private var selection: OTPAccount?
    @State private var copied: UUID?

    var body: some View {
        ZStack {
            if clerk.user != nil || usesLocalVault {
                TabView(selection: $selectedTab) {
                    dashboard.tabItem { Label("Accounts", systemImage: "square.grid.2x2") }.tag(0)
                    SecurityView(vault: vault, showAuth: $showAuth)
                        .tabItem { Label("Security", systemImage: "shield.lefthalf.filled") }.tag(1)
                    SettingsView(vault: vault, showAuth: $showAuth)
                        .tabItem { Label("Settings", systemImage: "slider.horizontal.3") }.tag(2)
                }
            } else {
                AuthView(allowsLocal: true) { usesLocalVault = true }
            }
            if (vault.locked && (usesLocalVault || clerk.user != nil)) || scenePhase != .active {
                Color.alphaCanvas.ignoresSafeArea()
                VStack(spacing: 22) {
                    BrandMark(size: 82)
                    Text("Your vault is locked").font(.title2.bold())
                    Text("A little privacy. A lot of peace of mind.").font(.subheadline).foregroundStyle(.secondary)
                    if scenePhase == .active {
                        AlphaButton(title: "Unlock vault", icon: "faceid") { Task { await vault.unlock() } }.frame(maxWidth: 280)
                    }
                }
            }
        }.tint(.alphaTeal)
            .background(PrivacyShield().frame(width: 0, height: 0))
            .task(id: clerk.user?.id) {
                vault.load(owner: clerk.user?.id ?? "local")
                vault.locked = vault.lockEnabled
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background && vault.lockEnabled {
                    vault.locked = true; adding = false; showAuth = false; selection = nil
                }
            }
            .sheet(isPresented: $adding) { AddAccountView(vault: vault) }
            .sheet(isPresented: $showAuth) { AuthView() }
            .sheet(item: $selection) { account in AccountDetailView(account: account, vault: vault) }
            .alert("Something needs attention", isPresented: Binding(get: { vault.error != nil }, set: { if !$0 { vault.error = nil } })) {
                Button("OK", role: .cancel) { vault.error = nil }
            } message: { Text(vault.error ?? "") }
    }
    private var filtered: [OTPAccount] {
        vault.visible.filter { (!favoritesOnly || $0.favorite) && (search.isEmpty || "\($0.issuer) \($0.name)".localizedCaseInsensitiveContains(search)) }
            .sorted { lhs, rhs in
                if lhs.favorite != rhs.favorite { return lhs.favorite }
                return lhs.issuer.localizedCaseInsensitiveCompare(rhs.issuer) == .orderedAscending
            }
    }
    private var dashboard: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 25) {
                    HStack(spacing: 11) {
                        BrandMark(size: 38)
                        Text("alpha").font(.title2.bold()).tracking(-1)
                        Spacer()
                        Button { selectedTab = 2 } label: {
                            Image(systemName: clerk.user == nil ? "person.crop.circle" : "person.crop.circle.fill")
                                .font(.system(size: 30)).foregroundStyle(Color.alphaTeal)
                        }.accessibilityLabel("Account settings")
                    }.padding(.top, 10)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Your accounts").font(.system(size: 34, weight: .bold, design: .rounded)).tracking(-1)
                        Text("A little code. A lot of protection.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Button { selectedTab = 1 } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "checkmark.shield.fill").font(.title2)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(vault.lastSync != nil ? "Backed up. Breathe easy." : "Safe on this device").font(.subheadline.weight(.semibold))
                                Text(vault.lastSync != nil ? "Your encrypted vault is synced" : "Your codes work even when you’re offline").font(.caption).opacity(0.8)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.caption.bold())
                        }.foregroundStyle(Color.alphaTeal).padding(18)
                            .background(Color.alphaMint.opacity(0.65), in: RoundedRectangle(cornerRadius: 20))
                    }.buttonStyle(.plain)
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Search accounts", text: $search).textInputAutocapitalization(.never).autocorrectionDisabled()
                        if !search.isEmpty { Button { search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.accessibilityLabel("Clear search") }
                    }.padding(15).background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 15))
                    HStack {
                        filterChip("All accounts", selected: !favoritesOnly) { favoritesOnly = false }
                        filterChip("Favorites", selected: favoritesOnly) { favoritesOnly = true }
                        Spacer()
                        Text("\(filtered.count)").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    if filtered.isEmpty { emptyState }
                    else {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            LazyVStack(spacing: 14) {
                                ForEach(filtered) { account in
                                    AccountCard(account: account, date: context.date, copied: copied == account.id,
                                                copy: { copy(account) }, details: { selection = account })
                                }
                            }
                        }
                        Label("Tap a code to copy it securely", systemImage: "hand.tap")
                            .font(.caption).foregroundStyle(.tertiary).frame(maxWidth: .infinity)
                    }
                }.padding(.horizontal, 22).padding(.bottom, 20).frame(maxWidth: 700).frame(maxWidth: .infinity)
            }.background(Color.alphaCanvas)
                .toolbar(.hidden, for: .navigationBar)
                .safeAreaInset(edge: .bottom) {
                    AlphaButton(title: "Add account", icon: "plus") { adding = true }
                        .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 14)
                        .frame(maxWidth: 700).frame(maxWidth: .infinity).background(.ultraThinMaterial)
                }
        }
    }
    private var emptyState: some View {
        VStack(spacing: 15) {
            Image(systemName: search.isEmpty ? "qrcode.viewfinder" : "magnifyingglass")
                .font(.system(size: 48, weight: .light)).foregroundStyle(Color.alphaTeal)
                .frame(width: 104, height: 104).background(Color.alphaMint.opacity(0.4), in: RoundedRectangle(cornerRadius: 32))
            Text(search.isEmpty ? (favoritesOnly ? "Your favorites go here" : "Make your first connection") : "No accounts found")
                .font(.title3.weight(.semibold))
            Text(search.isEmpty ? (favoritesOnly ? "Star an account to keep it close at hand." : "Scan a QR code from an account’s security settings, or enter a setup key.") : "Try another name or email address.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).lineSpacing(4)
        }.padding(.horizontal, 20).padding(.vertical, 36).frame(maxWidth: .infinity)
    }
    private func filterChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.caption.weight(.semibold)).padding(.horizontal, 15).padding(.vertical, 10)
            .foregroundStyle(selected ? Color.white : .secondary)
            .background(selected ? Color.alphaTeal : Color.alphaCard, in: Capsule()) }.buttonStyle(.plain)
    }
    private func copy(_ account: OTPAccount) {
        guard !vault.locked, let code = account.code() else { return }
        UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: code]], options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(30)])
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        copied = account.id
        Task { try? await Task.sleep(for: .seconds(2)); if copied == account.id { copied = nil } }
    }
}

struct AccountCard: View {
    let account: OTPAccount
    let date: Date
    var copied: Bool
    var copy: () -> Void
    var details: () -> Void
    var body: some View {
        VStack(spacing: 19) {
            HStack(spacing: 12) {
                ServiceIcon(issuer: account.issuer)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(account.issuer).font(.headline)
                        if account.favorite { Image(systemName: "star.fill").font(.caption2).foregroundStyle(.orange) }
                    }
                    Text(account.name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Button(action: details) { Image(systemName: "ellipsis").font(.title3).foregroundStyle(.secondary).frame(width: 36, height: 44) }
                    .accessibilityLabel("Manage \(account.issuer)")
            }
            HStack {
                Button(action: copy) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(formattedCode).font(.system(size: 33, weight: .semibold, design: .monospaced)).tracking(2).minimumScaleFactor(0.6)
                        Text(copied ? "Copied to clipboard" : "ONE-TIME CODE").font(.system(size: 9, weight: .semibold)).tracking(1.5)
                            .foregroundStyle(copied ? Color.alphaTeal : .secondary)
                    }.foregroundStyle(Color.alphaTeal).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Copy code for \(account.issuer)")
                ZStack {
                    Circle().stroke(Color.alphaTeal.opacity(0.1), lineWidth: 3)
                    Circle().trim(from: 0, to: Double(account.remaining(at: date)) / Double(account.period))
                        .stroke(account.remaining(at: date) <= 5 ? Color.orange : Color.alphaTeal, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(account.remaining(at: date))").font(.caption.monospacedDigit().weight(.medium)).foregroundStyle(.secondary)
                }.frame(width: 38, height: 38).accessibilityLabel("Refreshes in \(account.remaining(at: date)) seconds")
            }
        }.padding(19).background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 23))
            .overlay(RoundedRectangle(cornerRadius: 23).stroke(.primary.opacity(0.035)))
    }
    private var formattedCode: String {
        let code = account.code(at: date) ?? "------"
        let middle = code.index(code.startIndex, offsetBy: code.count / 2)
        return String(code[..<middle]) + " " + String(code[middle...])
    }
}

struct AccountDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State var account: OTPAccount
    var vault: VaultStore
    @State private var confirmDelete = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) { ServiceIcon(issuer: account.issuer); Text(account.issuer).font(.title2.bold()) }.padding(.vertical, 12)
                    TextField("Service", text: $account.issuer)
                    TextField("Account name", text: $account.name)
                    Toggle("Favorite", isOn: $account.favorite)
                }
                Section("Code settings") {
                    LabeledContent("Algorithm", value: account.algorithm.rawValue)
                    LabeledContent("Digits", value: "\(account.digits)")
                    LabeledContent("Refresh interval", value: "\(account.period) seconds")
                }
                Section {
                    Button("Remove account", role: .destructive) { confirmDelete = true }
                } footer: { Text("Removing an account here doesn’t turn off two-factor authentication on the service.") }
            }.navigationTitle("Account details").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { vault.update(account); if vault.error == nil { dismiss() } }
                            .disabled(account.issuer.trimmingCharacters(in: .whitespaces).isEmpty || account.name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .confirmationDialog("Remove \(account.issuer)? Make sure you have another way to sign in.", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Remove account", role: .destructive) { account.deleted = true; vault.update(account); if vault.error == nil { dismiss() } }
                }
        }.tint(.alphaTeal)
    }
}

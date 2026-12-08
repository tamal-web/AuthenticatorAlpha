import Foundation
import Security
import CryptoKit
import Observation
import LocalAuthentication

struct KeychainStore {
    static func read(_ key: String) throws -> Data? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.tamal.auth.alpha.vault", kSecAttrAccount as String: key,
            kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw VaultError.message("Your secure storage is unavailable. Unlock your device and try again.") }
        return result as? Data
    }
    static func write(_ data: Data, key: String) throws {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.tamal.auth.alpha.vault", kSecAttrAccount as String: key]
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = data
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(insert as CFDictionary, nil) == errSecSuccess else { throw VaultError.message("Couldn’t save to secure storage.") }
        } else if status != errSecSuccess { throw VaultError.message("Couldn’t update secure storage.") }
    }
}

@MainActor @Observable final class VaultStore {
    private(set) var accounts: [OTPAccount] = []
    private(set) var owner = "local"
    var error: String?
    var locked = false
    var isSyncing = false
    var syncMessage = "Stored on this device"
    var lastSync: Date?
    var storageReady = false
    var lockEnabled = UserDefaults.standard.bool(forKey: "vaultLockEnabled") {
        didSet { UserDefaults.standard.set(lockEnabled, forKey: "vaultLockEnabled") }
    }
    var visible: [OTPAccount] { accounts.filter { !$0.deleted } }

    func load(owner: String) {
        guard self.owner != owner || !storageReady else { return }
        self.owner = owner
        accounts = []; storageReady = false; lastSync = nil; syncMessage = "Stored on this device"
        do {
            if let data = try KeychainStore.read("accounts.\(owner)") {
                accounts = try JSONDecoder().decode([OTPAccount].self, from: data)
            }
            storageReady = true
        } catch { self.error = error.localizedDescription }
    }
    private func save(_ values: [OTPAccount]) throws {
        guard storageReady else { throw VaultError.message("Secure storage hasn’t loaded. Reopen the app before making changes.") }
        try KeychainStore.write(JSONEncoder().encode(values), key: "accounts.\(owner)")
        accounts = values
    }
    func add(_ account: OTPAccount) throws {
        guard !visible.contains(where: { $0.secret == account.secret && $0.name == account.name && $0.issuer == account.issuer }) else {
            throw VaultError.message("This account is already in your vault.")
        }
        try save(accounts + [account])
        syncMessage = "Changes saved on this device"
    }
    func update(_ account: OTPAccount) {
        do {
            var item = account; item.updatedAt = Date()
            try save(accounts.map { $0.id == item.id ? item : $0 })
            syncMessage = "Changes saved on this device"
        } catch { self.error = error.localizedDescription }
    }
    func unlock() async {
        let context = LAContext()
        do { locked = !(try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock your authenticator codes")) }
        catch { self.error = error.localizedDescription }
    }
    func setLock(_ enabled: Bool) async {
        do {
            let context = LAContext()
            if try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Change your vault lock settings") {
                lockEnabled = enabled
            }
        } catch { self.error = error.localizedDescription }
    }
    func importLocalAccounts() throws -> Int {
        guard owner != "local", let data = try KeychainStore.read("accounts.local") else { return 0 }
        let local = try JSONDecoder().decode([OTPAccount].self, from: data).filter { !$0.deleted }
        let additions = local.filter { item in !visible.contains { $0.id == item.id || ($0.secret == item.secret && $0.name == item.name && $0.issuer == item.issuer) } }
            .map { item in var copy = item; copy.id = UUID(); copy.updatedAt = Date(); return copy }
        try save(accounts + additions)
        syncMessage = "Imported \(additions.count) on-device accounts"
        return additions.count
    }
    func recoveryKey() throws -> String {
        if let data = try KeychainStore.read("recovery.\(owner)") { return data.base64EncodedString() }
        let key = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        try KeychainStore.write(key, key: "recovery.\(owner)")
        return key.base64EncodedString()
    }
    func restoreKey(_ value: String) throws {
        guard let key = Data(base64Encoded: value.trimmingCharacters(in: .whitespacesAndNewlines)), key.count == 32 else {
            throw VaultError.message("Enter the complete recovery key you saved on your other device.")
        }
        try KeychainStore.write(key, key: "recovery.\(owner)")
    }
    func sync(token: String) async {
        guard !isSyncing, owner != "local", storageReady else { return }
        isSyncing = true
        let syncingOwner = owner
        defer { isSyncing = false }
        do {
            let remote = try await SyncAPI.fetch(token: token)
            guard owner == syncingOwner else { return }
            let key = SymmetricKey(data: Data(base64Encoded: try recoveryKey())!)
            var merged = accounts
            if let payload = remote.payload {
                guard let data = Data(base64Encoded: payload) else { throw VaultError.message("The cloud backup is invalid.") }
                let plain: Data
                do { plain = try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: key) }
                catch { throw VaultError.message("Restore your recovery key from your other device before syncing. Your local accounts are safe.") }
                let other = try JSONDecoder().decode([OTPAccount].self, from: plain)
                merged = Self.merge(local: accounts, remote: other)
            }
            let encrypted = try AES.GCM.seal(JSONEncoder().encode(merged), using: key).combined!.base64EncodedString()
            try await SyncAPI.upload(token: token, payload: encrypted, revision: remote.revision)
            guard owner == syncingOwner else { return }
            // Preserve edits made while the network request was in flight.
            let final = Self.merge(local: accounts, remote: merged)
            try save(final)
            lastSync = Date()
            syncMessage = Set(final.map(\.id)) == Set(merged.map(\.id)) && final.allSatisfy({ item in merged.contains(item) })
                ? "Encrypted backup synced" : "Newer changes saved locally. Sync again."
        } catch { self.error = error.localizedDescription; syncMessage = "Sync needs attention" }
    }
    static func merge(local: [OTPAccount], remote: [OTPAccount]) -> [OTPAccount] {
        var result = Dictionary(local.map { ($0.id, $0) }, uniquingKeysWith: { a, b in a.updatedAt >= b.updatedAt ? a : b })
        for item in remote {
            if let current = result[item.id], current.updatedAt > item.updatedAt { continue }
            result[item.id] = item
        }
        return result.values.sorted { $0.issuer.localizedCaseInsensitiveCompare($1.issuer) == .orderedAscending }
    }
}

struct SyncAPI {
    struct Backup: Codable { var payload: String?; var revision: Int }
    static var configured: Bool { endpoint != nil }
    static var endpoint: URL? {
        guard let string = Bundle.main.object(forInfoDictionaryKey: "SyncAPIURL") as? String,
              let url = URL(string: string), url.scheme == "https", url.host != nil else { return nil }
        return url.appendingPathComponent("v1/vault")
    }
    static func request(token: String, method: String, body: Data? = nil) async throws -> Data {
        guard let endpoint else { throw VaultError.message("Cloud sync isn’t configured yet. Your accounts are saved securely on this device.") }
        var request = URLRequest(url: endpoint)
        request.httpMethod = method; request.httpBody = body; request.timeoutInterval = 25
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw VaultError.message("Invalid sync response.") }
        if http.statusCode == 409 { throw VaultError.message("Another device updated your backup. Sync again to merge the latest changes.") }
        if http.statusCode == 401 { throw VaultError.message("Your session expired. Sign in again to sync.") }
        guard (200...299).contains(http.statusCode) else { throw VaultError.message("Cloud sync is unavailable. Try again later.") }
        return data
    }
    static func fetch(token: String) async throws -> Backup {
        try JSONDecoder().decode(Backup.self, from: await request(token: token, method: "GET"))
    }
    static func upload(token: String, payload: String, revision: Int) async throws {
        _ = try await request(token: token, method: "PUT", body: JSONEncoder().encode(Backup(payload: payload, revision: revision)))
    }
}

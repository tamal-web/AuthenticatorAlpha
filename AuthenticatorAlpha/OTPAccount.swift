import Foundation
import CryptoKit

struct OTPAccount: Identifiable, Codable, Equatable {
    var id = UUID()
    var issuer: String
    var name: String
    var secret: String
    var algorithm: Algorithm = .sha1
    var digits = 6
    var period = 30
    var favorite = false
    var updatedAt = Date()
    var deleted = false

    enum Algorithm: String, Codable, CaseIterable { case sha1 = "SHA1", sha256 = "SHA256", sha512 = "SHA512" }

    static func normalize(_ value: String) -> String {
        value.uppercased().filter { !$0.isWhitespace }.replacingOccurrences(of: "-", with: "")
    }

    static func decodeBase32(_ value: String) -> Data? {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        let input = normalize(value)
        let body = input.prefix { $0 != "=" }
        let suffix = input.dropFirst(body.count)
        guard suffix.allSatisfy({ $0 == "=" }), !body.isEmpty,
              [0, 2, 4, 5, 7].contains(body.count % 8) else { return nil }
        var buffer: UInt32 = 0, bits = 0, bytes = [UInt8]()
        for char in body {
            guard let index = alphabet.firstIndex(of: char) else { return nil }
            buffer = (buffer << 5) | UInt32(index)
            bits += 5
            if bits >= 8 {
                bits -= 8
                bytes.append(UInt8((buffer >> bits) & 255))
            }
        }
        guard bits == 0 || (buffer & ((1 << bits) - 1)) == 0 else { return nil }
        return Data(bytes)
    }

    func code(at date: Date = Date()) -> String? {
        guard let data = Self.decodeBase32(secret), !data.isEmpty,
              (6...8).contains(digits), (15...120).contains(period), date.timeIntervalSince1970 >= 0 else { return nil }
        let counter = UInt64(date.timeIntervalSince1970 / Double(period))
        let message = Data((0..<8).reversed().map { UInt8((counter >> ($0 * 8)) & 255) })
        let key = SymmetricKey(data: data)
        let hash: [UInt8]
        switch algorithm {
        case .sha1: hash = Array(HMAC<Insecure.SHA1>.authenticationCode(for: message, using: key))
        case .sha256: hash = Array(HMAC<SHA256>.authenticationCode(for: message, using: key))
        case .sha512: hash = Array(HMAC<SHA512>.authenticationCode(for: message, using: key))
        }
        let offset = Int(hash.last! & 15)
        let binary = (UInt32(hash[offset] & 127) << 24) | (UInt32(hash[offset + 1]) << 16)
            | (UInt32(hash[offset + 2]) << 8) | UInt32(hash[offset + 3])
        return String(format: "%0*u", digits, binary % UInt32(pow(10.0, Double(digits))))
    }

    func remaining(at date: Date) -> Int { period - Int(date.timeIntervalSince1970) % period }

    static func parse(_ string: String) throws -> OTPAccount {
        guard let url = URLComponents(string: string.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "otpauth", url.host?.lowercased() == "totp" else {
            throw VaultError.message("Scan a time-based authenticator QR code (otpauth://totp). Transfer QR codes and counter-based codes aren’t supported.")
        }
        let items = url.queryItems ?? []
        guard Set(items.map(\.name)).count == items.count else { throw VaultError.message("This QR code contains duplicate settings.") }
        func value(_ key: String) -> String? { items.first { $0.name == key }?.value }
        guard let secret = value("secret"), let decoded = decodeBase32(secret), decoded.count >= 10 else {
            throw VaultError.message("The setup key is invalid. Enter a Base32 key with at least 16 characters.")
        }
        let label = String(url.path.dropFirst())
        let parts = label.split(separator: ":", maxSplits: 1).map(String.init)
        let labelIssuer = parts.count > 1 ? parts[0] : nil
        if let issuer = value("issuer"), let labelIssuer, issuer != labelIssuer {
            throw VaultError.message("The issuer in this QR code doesn’t match its label.")
        }
        guard let algorithm = Algorithm(rawValue: (value("algorithm") ?? "SHA1").uppercased()),
              let digits = Int(value("digits") ?? "6"), [6, 8].contains(digits),
              let period = Int(value("period") ?? "30"), (15...120).contains(period), !label.isEmpty else {
            throw VaultError.message("This QR code has unsupported code settings or an empty account name.")
        }
        return OTPAccount(issuer: value("issuer") ?? labelIssuer ?? "Account", name: parts.last ?? label,
                          secret: normalize(secret), algorithm: algorithm, digits: digits, period: period)
    }
}

enum VaultError: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let message) = self { return message }; return nil }
}

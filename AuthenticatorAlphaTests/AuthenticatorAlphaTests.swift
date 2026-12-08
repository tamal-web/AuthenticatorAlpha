import Foundation
import Testing
import CryptoKit
@testable import AuthenticatorAlpha

struct AuthenticatorAlphaTests {
    @Test func rfc6238SHA1Vectors() {
        let account = OTPAccount(issuer: "Test", name: "RFC", secret: "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", digits: 8)
        let vectors: [(TimeInterval, String)] = [(59, "94287082"), (1111111109, "07081804"), (1111111111, "14050471"), (1234567890, "89005924"), (2000000000, "69279037"), (20000000000, "65353130")]
        for (time, expected) in vectors { #expect(account.code(at: Date(timeIntervalSince1970: time)) == expected) }
    }
    @Test func rfc6238SHA256AndSHA512() {
        let key256 = Data("12345678901234567890123456789012".utf8)
        let key512 = Data("1234567890123456789012345678901234567890123456789012345678901234".utf8)
        let account256 = OTPAccount(issuer: "Test", name: "RFC", secret: base32(key256), algorithm: .sha256, digits: 8)
        let account512 = OTPAccount(issuer: "Test", name: "RFC", secret: base32(key512), algorithm: .sha512, digits: 8)
        #expect(account256.code(at: Date(timeIntervalSince1970: 59)) == "46119246")
        #expect(account512.code(at: Date(timeIntervalSince1970: 59)) == "90693936")
    }
    @Test func periodBoundaryAndLeadingZeros() {
        let account = OTPAccount(issuer: "Test", name: "RFC", secret: "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ")
        #expect(account.code(at: Date(timeIntervalSince1970: 1111111109)) == "081804")
        #expect(account.remaining(at: Date(timeIntervalSince1970: 29)) == 1)
        #expect(account.remaining(at: Date(timeIntervalSince1970: 30)) == 30)
        #expect(account.code(at: Date(timeIntervalSince1970: 29)) != account.code(at: Date(timeIntervalSince1970: 30)))
    }
    @Test func parsesStandardQR() throws {
        let account = try OTPAccount.parse("otpauth://totp/Google%3Ahello%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=Google&algorithm=SHA256&digits=8&period=60")
        #expect(account.issuer == "Google")
        #expect(account.name == "hello@example.com")
        #expect(account.algorithm == .sha256 && account.digits == 8 && account.period == 60)
    }
    @Test func rejectsMalformedQR() {
        for input in ["https://example.com", "otpauth://hotp/Test?secret=JBSWY3DPEHPK3PXP", "otpauth://totp/Test?secret=invalid0", "otpauth://totp/Test?secret=JBSWY3DPEHPK3PXP&period=0", "otpauth://totp/Test?secret=JBSWY3DPEHPK3PXP&secret=JBSWY3DPEHPK3PXP", "otpauth://totp/A%3Ab?secret=JBSWY3DPEHPK3PXP&issuer=B"] {
            #expect(throws: (any Error).self) { try OTPAccount.parse(input) }
        }
    }
    @Test func validatesBase32() {
        #expect(OTPAccount.decodeBase32("mzxw6===") == Data("foo".utf8))
        #expect(OTPAccount.decodeBase32("MZ======") == nil)
        #expect(OTPAccount.decodeBase32("ABC01") == nil)
        #expect(OTPAccount.decodeBase32("MY=ABC") == nil)
    }
    @Test @MainActor func mergesDeletionWithoutResurrection() {
        let original = OTPAccount(issuer: "Test", name: "me", secret: "JBSWY3DPEHPK3PXP", updatedAt: Date(timeIntervalSince1970: 10))
        var removed = original; removed.deleted = true; removed.updatedAt = Date(timeIntervalSince1970: 20)
        let result = VaultStore.merge(local: [original], remote: [removed])
        #expect(result.count == 1 && result[0].deleted)
        #expect(VaultStore.merge(local: result, remote: [original])[0].deleted)
    }
    @Test func encryptedBackupRejectsWrongKeyAndTampering() throws {
        let key = SymmetricKey(size: .bits256)
        let data = Data("private account".utf8)
        let box = try AES.GCM.seal(data, using: key)
        #expect(try AES.GCM.open(box, using: key) == data)
        #expect(throws: (any Error).self) { try AES.GCM.open(box, using: SymmetricKey(size: .bits256)) }
        var tampered = box.combined!; tampered[15] ^= 1
        #expect(throws: (any Error).self) { try AES.GCM.open(AES.GCM.SealedBox(combined: tampered), using: key) }
    }
    private func base32(_ data: Data) -> String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var buffer = 0, bits = 0, result = ""
        for byte in data {
            buffer = ((buffer & 65535) << 8) | Int(byte); bits += 8
            while bits >= 5 { bits -= 5; result.append(alphabet[(buffer >> bits) & 31]) }
        }
        if bits > 0 { result.append(alphabet[(buffer << (5 - bits)) & 31]) }
        return result
    }
}

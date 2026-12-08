import SwiftUI
import ClerkKit

struct AuthView: View {
    @Environment(Clerk.self) private var clerk
    @Environment(\.dismiss) private var dismiss
    var allowsLocal = false
    var onLocal: () -> Void = {}
    @State private var mode: Mode = .signIn
    @State private var email = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var code = ""
    @State private var showPassword = false
    @State private var busy = false
    @State private var error: String?
    @State private var signIn: SignIn?
    @State private var signUp: SignUp?
    @State private var verification: VerificationStep?
    @State private var resendAfter = Date.distantPast
    enum Mode { case signIn, signUp, reset }
    enum VerificationStep { case signUp, firstFactor, emailMFA, totp, phoneMFA, reset, newPassword }

    private var title: String {
        if let verification {
            switch verification {
            case .newPassword: return "A fresh start."
            case .totp: return "One more step."
            case .phoneMFA: return "Check your phone."
            default: return "Check your inbox."
            }
        }
        switch mode {
        case .signIn: return "Welcome back."
        case .signUp: return "A safer everyday."
        case .reset: return "Let’s get you back in."
        }
    }
    private var subtitle: String {
        if let verification {
            if verification == .newPassword { return "Choose a new password for your Alpha account." }
            if verification == .totp { return "Enter the code from your existing authenticator." }
            if verification == .phoneMFA { return "Enter the verification code sent to your phone." }
            return "Enter the verification code sent to \(email)."
        }
        switch mode {
        case .signIn: return "Your accounts. Your peace of mind.\nSign in to your encrypted vault."
        case .signUp: return "One secure place for all your codes.\nCreate your Alpha account to get started."
        case .reset: return "We’ll email you a code to reset your password."
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                HStack(spacing: 10) {
                    BrandMark(size: 40)
                    Text("alpha").font(.title2.weight(.bold)).tracking(-1)
                    Spacer()
                    Text("AUTHENTICATOR").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(.secondary)
                }.padding(.top, 22)
                VStack(alignment: .leading, spacing: 14) {
                    BrandMark(size: 76).padding(.bottom, 8)
                    Text(title).font(.system(size: 36, weight: .bold, design: .rounded)).tracking(-1.2)
                    Text(subtitle).font(.callout).foregroundStyle(.secondary).lineSpacing(5)
                }.padding(.top, 25).padding(.bottom, 6)
                if verification == nil {
                    HStack(spacing: 4) {
                        authTab("Sign in", mode: .signIn)
                        authTab("Create account", mode: .signUp)
                    }.padding(5).background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 15))
                    FormField(title: "Email address") {
                        TextField("you@example.com", text: $email).keyboardType(.emailAddress)
                            .textContentType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                }
                if verification != nil && verification != .newPassword {
                    FormField(title: "Verification code") {
                        TextField("000000", text: $code).keyboardType(.numberPad).textContentType(.oneTimeCode)
                            .font(.title2.monospaced()).tracking(5).accessibilityIdentifier("verificationCode")
                    }
                }
                if (verification == nil && mode != .reset) || verification == .newPassword {
                    FormField(title: verification == .newPassword ? "New password" : "Password") {
                        HStack {
                            Group {
                                if showPassword { TextField("Enter your password", text: $password) }
                                else { SecureField("Enter your password", text: $password) }
                            }.textContentType(mode == .signUp || verification == .newPassword ? .newPassword : .password)
                            Button { showPassword.toggle() } label: { Image(systemName: showPassword ? "eye.slash" : "eye").foregroundStyle(.secondary) }
                                .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                        }
                    }
                    if mode == .signUp || verification == .newPassword {
                        FormField(title: "Confirm password") { SecureField("Re-enter your password", text: $confirmation).textContentType(.newPassword) }
                    } else {
                        Button("Forgot password?") { mode = .reset; error = nil }.font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                if let error { Label(error, systemImage: "exclamationmark.circle").font(.footnote).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
                AlphaButton(title: buttonTitle, busy: busy) { Task { await submit() } }
                    .disabled(!canSubmit)
                if verification != nil && verification != .newPassword && verification != .totp {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Button(context.date < resendAfter ? "Resend code in \(max(1, Int(resendAfter.timeIntervalSince(context.date))))s" : "Resend code") {
                            Task { await resend() }
                        }.disabled(busy || context.date < resendAfter).font(.subheadline).frame(maxWidth: .infinity)
                    }
                }
                if verification != nil || mode == .reset {
                    Button("Back to sign in") { verification = nil; mode = .signIn; error = nil; code = ""; password = ""; confirmation = "" }
                        .frame(maxWidth: .infinity).font(.subheadline)
                }
                if allowsLocal && verification == nil {
                    Button { onLocal() } label: {
                        HStack { Text("Continue on this device"); Image(systemName: "arrow.right") }
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                }
                Label("Private by design. Protected by you.", systemImage: "lock.shield")
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 14)
            }.padding(.horizontal, 28).padding(.bottom, 32).frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
        }.background(Color.alphaCanvas).tint(.alphaTeal)
            .interactiveDismissDisabled(busy)
            .onChange(of: clerk.user?.id) { _, id in if id != nil { dismiss() } }
    }
    private var buttonTitle: String {
        if verification == .newPassword { return "Save new password" }
        if verification != nil { return "Verify & continue" }
        return mode == .signIn ? "Sign in" : mode == .signUp ? "Create account" : "Send reset code"
    }
    private var canSubmit: Bool {
        if verification == .newPassword { return !password.isEmpty && !confirmation.isEmpty }
        if verification != nil { return !code.isEmpty }
        return email.contains("@") && (mode == .reset || !password.isEmpty) && (mode != .signUp || !confirmation.isEmpty)
    }
    private func authTab(_ label: String, mode target: Mode) -> some View {
        Button { mode = target; error = nil; password = ""; confirmation = "" } label: {
            Text(label).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 12)
                .foregroundStyle(mode == target ? Color.primary : .secondary)
                .background(mode == target ? Color.alphaCard : .clear, in: RoundedRectangle(cornerRadius: 11))
        }.buttonStyle(.plain).disabled(busy)
    }
    private func submit() async {
        busy = true; error = nil
        defer { busy = false }
        do {
            if (mode == .signUp && verification == nil) || verification == .newPassword {
                guard password == confirmation else { throw VaultError.message("Your passwords don’t match.") }
            }
            if let step = verification {
                switch step {
                case .signUp:
                    guard let signUp else { throw VaultError.message("Start sign-up again.") }
                    let result = try await signUp.verifyEmailCode(code)
                    self.signUp = result
                    guard result.status == .complete else { throw VaultError.message("Your account needs additional information. Check your application’s sign-up settings.") }
                case .firstFactor, .reset:
                    guard let signIn else { throw VaultError.message("Start sign-in again.") }
                    let result = try await signIn.verifyCode(code)
                    try await advance(result)
                case .emailMFA, .totp, .phoneMFA:
                    guard let signIn else { throw VaultError.message("Start sign-in again.") }
                    let result = try await signIn.verifyMfaCode(code, type: step == .totp ? .totp : step == .phoneMFA ? .phoneCode : .emailCode)
                    try await advance(result)
                case .newPassword:
                    guard let signIn else { throw VaultError.message("Start password reset again.") }
                    try await advance(signIn.resetPassword(newPassword: password, signOutOfOtherSessions: true))
                }
            } else {
                let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
                if mode == .signUp {
                    let result = try await clerk.auth.signUp(emailAddress: address, password: password)
                    signUp = result
                    if result.status != .complete {
                        signUp = try await result.sendEmailCode(); verification = .signUp; resendAfter = Date().addingTimeInterval(30)
                    }
                } else if mode == .reset {
                    let result = try await clerk.auth.signIn(address)
                    signIn = try await result.sendResetPasswordEmailCode(); verification = .reset; resendAfter = Date().addingTimeInterval(30)
                } else { try await advance(clerk.auth.signInWithPassword(identifier: address, password: password)) }
            }
        } catch { self.error = error.localizedDescription }
    }
    private func advance(_ result: SignIn) async throws {
        signIn = result; code = ""
        switch result.status {
        case .complete: break
        case .needsNewPassword: verification = .newPassword; password = ""; confirmation = ""
        case .needsSecondFactor, .needsClientTrust:
            if result.supportedSecondFactors?.contains(where: { $0.strategy == .totp }) == true {
                verification = .totp
            } else if result.supportedSecondFactors?.contains(where: { $0.strategy == .phoneCode }) == true {
                signIn = try await result.sendMfaPhoneCode(); verification = .phoneMFA
            } else { signIn = try await result.sendMfaEmailCode(); verification = .emailMFA }
            resendAfter = Date().addingTimeInterval(30)
        case .needsFirstFactor:
            signIn = try await result.sendEmailCode(); verification = .firstFactor; resendAfter = Date().addingTimeInterval(30)
        default: throw VaultError.message("This account needs a sign-in method that isn’t available here. Use email and password for this app.")
        }
    }
    private func resend() async {
        busy = true; error = nil
        defer { busy = false }
        do {
            switch verification {
            case .signUp: signUp = try await signUp?.sendEmailCode()
            case .reset: signIn = try await signIn?.sendResetPasswordEmailCode()
            case .emailMFA: signIn = try await signIn?.sendMfaEmailCode()
            case .phoneMFA: signIn = try await signIn?.sendMfaPhoneCode()
            case .firstFactor: signIn = try await signIn?.sendEmailCode()
            default: break
            }
            resendAfter = Date().addingTimeInterval(30)
        } catch { self.error = error.localizedDescription }
    }
}

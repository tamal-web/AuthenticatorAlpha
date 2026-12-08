import SwiftUI
import ClerkKit

@main
struct AuthenticatorAlphaApp: App {
    @AppStorage("appearance") private var appearance = "system"
    init() {
        Clerk.configure(publishableKey: Bundle.main.object(forInfoDictionaryKey: "ClerkPublishableKey") as? String ?? "")
    }
    var body: some Scene {
        WindowGroup {
            ContentView().environment(Clerk.shared)
                .preferredColorScheme(appearance == "system" ? nil : appearance == "dark" ? .dark : .light)
        }
    }
}

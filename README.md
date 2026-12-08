# Alpha Authenticator

A native SwiftUI authenticator for iOS 18.1+, with custom, unbranded Clerk authentication and an encrypted Neon backup service.

## What works

- Minimal teal interface with light/dark/system appearance and iPad-friendly widths.
- Account search, favorites, live countdowns, expiring local-only clipboard copies, rename, and confirmed removal.
- Camera QR scanning and manual setup; strict `otpauth://totp` parsing; SHA-1/256/512, 6/8 digits, 15–120-second intervals.
- Offline TOTP generation and Keychain storage, isolated by Clerk user ID or local mode.
- Custom sign-in, sign-up, email verification/resend, password reset, and email/SMS/TOTP second-factor screens using ClerkKit 1.8.0. No Clerk UI package or branding.
- Device authentication with Face ID, Touch ID, or passcode; app-switcher privacy shield, including open sheets.
- Explicit import of local accounts into a signed-in vault.
- Manual cloud sync with AES-256-GCM encryption on the device, a separate recovery key, deletion tombstones, and optimistic concurrency to prevent stale overwrites.

## Run the iOS app

Open `AuthenticatorAlpha.xcodeproj` in Xcode. Resolve Swift packages, choose a simulator or your signed device, and run. The existing app icon and signing team were preserved.

`Config/App.xcconfig` contains the supplied public Clerk development key. `Config/Info.plist` exposes only the publishable key and sync API URL to the client. The Clerk Native API and email/password methods were confirmed enabled on the supplied instance.

Local mode works without a backend. Local accounts stay separate when you sign in; use Settings → Import on-device accounts to copy them into your signed-in vault.

## Cloud service

The `server/` folder is a Node 22 service and a Vercel Functions project. Server secrets are in the ignored, mode-600 `server/.env`; templates contain no credentials. **Never add `DATABASE_URL` or `CLERK_SECRET_KEY` to the iOS target.**

```sh
cd server
npm ci
npm test
npm run migrate
npm start
```

The additive `alpha_vaults` table has been created in the supplied Neon database. No existing tables or data were changed. Neon stores a Clerk user ID, encrypted payload, revision, and modification time. Recovery keys and plaintext TOTP secrets never reach the service.

For Vercel:

1. Authenticate with `npx vercel login`, then deploy the `server/` directory.
2. Set `DATABASE_URL`, `CLERK_SECRET_KEY`, and `CLERK_ISSUER` as sensitive production environment variables using the values from the ignored local `.env`.
3. Deploy to production. The API must be reachable by the iOS app; Vercel preview protection cannot sit in front of the production API. Clerk bearer-token verification protects `/v1/vault`.
4. Put the resulting HTTPS origin into ignored `Config/Local.xcconfig`:

```xcconfig
SYNC_API_URL = https:/$()/YOUR-PROJECT.vercel.app
```

5. Rebuild the iOS app. Sign in, save the recovery key from Security → Manage recovery key, and tap Sync now.

On another device, sign in to the same Alpha account, restore that recovery key, then sync. A wrong key fails without uploading or replacing the local vault. Password resets cannot recover a lost vault encryption key.

API: `GET /health`, authenticated `GET /v1/vault`, authenticated `PUT /v1/vault` with `{ "payload": "base64 AES-GCM combined bytes", "revision": 0 }`. Ownership comes only from the verified Clerk session subject. Conflicts return HTTP 409; sync again to merge the latest snapshot. Native tokens are accepted; browser-origin tokens are rejected.

## Validation

- Swift unit tests cover RFC 6238 SHA-1/256/512 vectors, rollover, leading zeros, QR parsing/rejection, Base32 validation, deletion merges, and encrypted payload tampering.
- XCTest UI flow exercises custom auth navigation, manual account entry, copying, persistence after relaunch, deletion, and Security navigation.
- Node tests cover authentication rejection, user isolation, stale writes, ciphertext/revision validation, and malformed requests.

Validation on this machine: the simulator build succeeded; all 8 Swift core tests passed when executed in a temporary macOS Swift package using the same source files, and all 5 Node API tests passed. XCTest UI execution was blocked by simulator launch/display timeouts on both installed runtimes; UI behavior and screenshots have not been verified.

## Scope and release follow-up

This is a functional prototype. Camera capture and biometric prompts need real-device verification. Live email delivery, sign-up, and password reset must be exercised with an account you control before release. Physical camera scanning cannot be validated by the simulator.

Sync is explicit via Sync now. It is not a background sync daemon. Keep each service’s backup codes separately. HOTP, proprietary bulk-transfer QR codes, Microsoft/Google push approvals, and passkeys are not implemented.

Before a public release, replace the supplied development credentials with rotated production credentials, configure the Clerk native application and production domain, add account/backup deletion and required privacy disclosures, and apply shared API rate limiting at the hosting ingress. The included rate limiter is per process. App locking is an application-level gate over Keychain storage, not a hardware access-control policy on each individual secret.

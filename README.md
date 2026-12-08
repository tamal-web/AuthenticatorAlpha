# Alpha Authenticator

Alpha is an iPhone app that creates the short security codes you enter when signing in to other accounts. This adds a second layer of protection after your password.

You can keep your codes on one device, or set up an encrypted backup to use them on another device.

**Start here:** this repository contains the app’s project files. Downloading them does **not** install an iPhone app. You need a Mac and Xcode to build and run it. This guide does not provide an App Store or TestFlight download.

> Alpha is a working prototype, not a finished public release. Try it with a test account first, and keep the backup codes provided by every service you protect.

## Choose what you want to do

| Your goal | Start here |
| --- | --- |
| Try the app on your Mac | [Part 1: Open and run Alpha](#part-1-open-and-run-alpha) |
| Put the app on your iPhone | [Part 2: Run Alpha on your iPhone](#part-2-run-alpha-on-your-iphone) |
| Learn how to add and use codes | [Part 3: Use the app](#part-3-use-the-app) |
| Set up your own sign-in and cloud backup | [Part 4: Set up optional cloud backup](#part-4-set-up-optional-cloud-backup) |
| Move to another device | [Part 5: Restore on another device](#part-5-restore-on-another-device) |
| Fix a problem | [Troubleshooting](#troubleshooting) |

## A few words explained

- **Xcode:** Apple’s Mac app for turning project files into an iPhone app.
- **Simulator:** a pretend iPhone that runs on your Mac. It is useful for trying the interface.
- **Repository:** the project folder stored on GitHub.
- **Fork:** your own copy of a GitHub repository.
- **Cloud backup:** a copy of your accounts stored online in encrypted form.
- **Recovery key:** a separate key that unlocks that backup. It is not your password or a changing sign-in code.
- **Deploy:** put the small backup service online so your iPhone can reach it.
- **Environment variable:** a named setting, such as a password, entered into your hosting account.

You do not need to type Terminal commands for the main guide below.

## Part 1: Open and run Alpha

### Step 1 — Get the tools

You need:

- A Mac that can run a recent version of [Xcode](https://developer.apple.com/xcode/).
- Xcode with Swift 6.2 support or newer, required by the included sign-in library. Use a current compatible Xcode release.
- An internet connection for the first setup, so Xcode can download the libraries the app needs.

Install Xcode from the Mac App Store. Open it once and complete any installation prompts. If it asks which platform to install, choose **iOS**.

An iPhone is optional for this part. Windows and Android cannot run this native iOS project directly.

### Step 2 — Download the project

1. Open [the Alpha GitHub page](https://github.com/tamal-web/AuthenticatorAlpha).
2. Click the green **Code** button.
3. Click **Download ZIP**.
4. In Finder, open **Downloads** and double-click the ZIP to unpack it.
5. Move the unpacked folder somewhere easy to find, such as **Documents**.

Keep the whole folder together. The app needs the files inside it.

### Step 3 — Open it in Xcode

1. Open the unpacked folder.
2. Double-click **AuthenticatorAlpha.xcodeproj**.
3. Wait for Xcode to finish downloading its packages. These are libraries used by the app.
4. If prompted to install an iOS simulator, let the installation finish.

If the file opens in another app, right-click it and choose **Open With → Xcode**.

### Step 4 — Start the pretend iPhone

1. Near the top of Xcode, find the app name and the device selector beside it.
2. Make sure the app is **AuthenticatorAlpha**.
3. Choose an **iPhone simulator** from the device list, rather than “Any iOS Device.”
4. Click the **▶ Run** button, or press **Command + R**.
5. Wait for the first build. A simulator window should open with Alpha inside it.

Apple also provides a [guide to running apps in Simulator](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices).

### Step 5 — Try local mode

On Alpha’s welcome screen, tap **Continue on this device**. Scroll down if you cannot see the button.

You should see **Your accounts** and an **Add account** button. An empty account list is normal.

**You can stop the setup here to try local mode.** You do not need a Neon database or a Vercel account. Creating codes works offline after you add an account.

The project includes a public development key for the sign-in library. For your own sign-in and backup setup, replace it with your own key in Part 4. Do not depend on the example sign-in service for personal use.

## Part 2: Run Alpha on your iPhone

Your iPhone needs **iOS 18.1 or later**.

1. Connect your iPhone to your Mac with a cable. Unlock it and accept the **Trust This Computer** prompt if shown.
2. In Xcode, open **Settings → Accounts** and add your Apple Account if it is not already there.
3. Click the blue project icon in Xcode’s left sidebar. Under **TARGETS**, select **AuthenticatorAlpha**.
4. Open **Signing & Capabilities**. Turn on **Automatically manage signing**, then choose your own **Team**. Do not leave the original author’s team selected.
5. If Xcode says the **Bundle Identifier** is unavailable, change it to something unique, such as `com.yourname.alphaauthenticator`. This is an identifier, not a website you need to own.
6. Choose your connected iPhone in Xcode’s device selector and click **▶ Run**.

If asked, enable **Developer Mode** on the iPhone under **Settings → Privacy & Security**, then follow the restart and confirmation prompts. Apple’s [Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) explains this process.

If the iPhone asks you to trust your developer identity, follow the prompt in **Settings → General → VPN & Device Management**. Development installations may need to be installed again later; they are not the same as App Store installations.

**Success check:** Alpha opens on your iPhone. Use a real iPhone to check QR scanning and Face ID; the simulator cannot fully test these features.

## Part 3: Use the app

### Add your first account

Alpha does not turn on two-factor authentication for you. Start with the account you want to protect.

1. Open that service’s website or app, such as your email provider.
2. Find its **Security** settings and turn on **Two-factor authentication** or **Two-step verification**.
3. Choose **Authenticator app** if the service offers several methods.
4. Leave its setup QR code visible, ideally on your computer.
5. In Alpha, tap **Add account → Scan QR code**. Allow camera access when asked.
6. Point your iPhone at the QR code. Check the details Alpha shows, then tap **Add account**.
7. Return to the service and enter the current code from Alpha to finish its setup.
8. Save the service’s **backup codes** somewhere safe outside Alpha.

If you cannot scan the code, choose the service’s option to show a **setup key**. In Alpha, choose **Enter setup key**, fill in the service name, account name, and key, then tap **Add account**. Leave advanced settings unchanged unless the service gives you different values.

### Use a code when signing in

1. Sign in to your service as usual.
2. When it asks for an authenticator code, open Alpha.
3. Find the account and tap its code to copy it.
4. Paste the code into the service before the countdown ends.

The countdown shows when a fresh code will appear. Codes are generated on your device, so they work without internet access.

### Make Alpha your own

- Use **Search accounts** to find a service or email address.
- Tap an account’s **…** button to rename it, mark it as a favorite, or remove it.
- Open **Security → Lock my vault** to require Face ID, Touch ID, or your device passcode.
- Open **Settings → Appearance** to choose light, dark, or system appearance.

**Removing an account from Alpha does not turn off two-factor authentication on that service.** Make sure you have another way to sign in before removing it.

## Part 4: Set up optional cloud backup

Skip this part if you only want local mode.

For your own cloud setup, you need accounts with four services:

| Service | What it does |
| --- | --- |
| [GitHub](https://github.com/) | Stores your copy of the project |
| [Clerk](https://clerk.com/) | Handles Alpha account sign-in and sign-up |
| [Neon](https://neon.com/) | Stores the encrypted backup |
| [Vercel](https://vercel.com/) | Runs the small service connecting Alpha to Neon |

Check each provider’s current plan and limits before choosing it. You do not need to buy a custom domain for this setup.

**Use your own accounts and keys.** Downloading this repository does not create these services for you. Private configuration files from the original developer’s computer are intentionally not included.

### Step 1 — Make your own GitHub copy

1. Sign in to GitHub and open [this repository](https://github.com/tamal-web/AuthenticatorAlpha).
2. Click **Fork**, choose your account, then create the fork.
3. Download the ZIP from **your fork** and open its Xcode project, as in Part 1.

A fork lets Vercel connect to a repository you control. If you already own a copy, use that one.

### Step 2 — Set up sign-in with Clerk

1. Open the [Clerk Dashboard](https://dashboard.clerk.com/) and create an application called **Alpha Authenticator**.
2. Use its **Development** instance while trying the prototype.
3. Under **User & authentication**, enable email sign-up, email sign-in, and passwords. Use an emailed verification code for sign-up. Do not require extra fields such as a username or phone number for this guide.
4. Under **Native applications**, enable **Native API**. This allows the iPhone app to use Clerk.
5. Open **API Keys**. Copy the **Publishable key** and **Secret key** into a password manager. The publishable key starts with `pk_test_`; the secret key starts with `sk_test_`.
6. Copy the **Frontend API URL** for the same instance. It looks like `https://your-instance.clerk.accounts.dev`. You will use it as `CLERK_ISSUER` later; do not add a path such as `/v1`.

For release setup, Clerk also requires your native application’s details. Follow the [official iOS setup guide](https://clerk.com/docs/ios/getting-started/quickstart), using your own app identifiers.

### Step 3 — Tell the iPhone app which Clerk account to use

1. In Finder, open the project’s **Config** folder.
2. Duplicate **Local.xcconfig.example**. Rename the copy to **Local.xcconfig** exactly.
3. Open the new file in a plain-text editor, such as TextEdit in **Format → Make Plain Text** mode. Do not save it as `.txt` or `.rtf`.
4. Replace its contents with these two lines:

```xcconfig
CLERK_PUBLISHABLE_KEY = PASTE_YOUR_PUBLISHABLE_KEY_HERE
SYNC_API_URL =
```

5. Replace `PASTE_YOUR_PUBLISHABLE_KEY_HERE` with your `pk_test_...` value. Leave the second line blank for now, then save.

**Put only the publishable key here. Never put the Clerk secret key or Neon database password in the iPhone app.** This local file is excluded from GitHub automatically.

### Step 4 — Create your Neon database

1. Sign in to the [Neon Console](https://console.neon.tech/).
2. Create a project. You can name it **Alpha Authenticator**. Keep the suggested settings if you are unsure.
3. Open **Connect**. Choose the database you will use and copy its connection string, using the pooled connection option when available.
4. Save the whole string in your password manager. It starts with `postgresql://` and includes a password. If Neon displays a command beginning with `psql`, copy only the connection string inside it, without the command or surrounding quotes.

Neon’s [connection guide](https://neon.com/docs/connect/connect-from-any-app) shows where to find this value.

Now make the place where Alpha will store backups:

1. Open [server/schema.sql](server/schema.sql) in this repository and copy all its contents.
2. In Neon, open **SQL Editor**. Select the same database and branch used by your connection string.
3. Paste the copied text into the editor and click **Run**.
4. Wait for a success message. This creates a table called **alpha_vaults**; you do not need to edit the SQL.

See Neon’s [SQL Editor guide](https://neon.com/docs/get-started/query-with-neon-sql-editor) if the editor is hard to find.

### Step 5 — Put the backup service on Vercel

1. Sign in to [Vercel](https://vercel.com/) and choose **Add New → Project**.
2. Connect GitHub if asked, then import your fork of **AuthenticatorAlpha**.
3. Set **Root Directory** to **server**. This is important: Vercel hosts the backup service, not the iPhone app.
4. Choose **Other** if asked for a framework. The included `vercel.json` supplies the deployment settings. Do not add an Xcode build command.
5. Add these environment variables for **Production**:

| Name — type exactly | Value to paste |
| --- | --- |
| `DATABASE_URL` | Your complete Neon connection string |
| `CLERK_SECRET_KEY` | Your Clerk `sk_test_...` secret key |
| `CLERK_ISSUER` | Your Clerk Frontend API URL, starting with `https://` |

Mark the database URL and secret key as **Sensitive** where offered. Paste values without surrounding quotation marks. Never put them into a public file, screenshot, or GitHub issue.

6. Click **Deploy** and wait for **Ready**.
7. Copy the production address, such as `https://your-project.vercel.app`.

If you add or change variables after deployment, **redeploy** to use them. Official help: [importing a Git repository](https://vercel.com/docs/git) and [environment variables](https://vercel.com/docs/environment-variables).

**Success check:** open `https://your-project.vercel.app/health` in a browser, replacing the example hostname with yours. You should see:

```json
{"status":"ok"}
```

This checks that the service is online. The first successful sync below checks the full connection to Clerk and Neon. A Vercel login screen instead means this address is protected by Vercel; use the production address intended for the app. The API itself requires an Alpha sign-in before allowing access to backups.

### Step 6 — Connect Alpha to the online service

1. Open **Config/Local.xcconfig** again.
2. Keep your Clerk publishable key on the first line.
3. Set the second line to your Vercel address, using this exact format:

```xcconfig
CLERK_PUBLISHABLE_KEY = PASTE_YOUR_PUBLISHABLE_KEY_HERE
SYNC_API_URL = https:/$()/your-project.vercel.app
```

Replace the example hostname with yours. **Keep the unusual `https:/$()/` spelling in this file.** Xcode needs it to read the address correctly. Do not add `/health` or `/v1/vault`.

4. Save the file.
5. Return to Xcode and click **▶ Run** again. Configuration changes only reach the app after you rebuild it.

### Step 7 — Create your Alpha account and back up

1. Open Alpha. If you are in local mode, go to **Settings → Sign in or create an account**.
2. Choose **Create account**, enter your email and a password, and complete the emailed verification code.
3. If you previously added accounts in local mode, open **Settings → Import on-device accounts**. This copies them into your signed-in vault. An empty list after signing in does not mean the local accounts were deleted.
4. Open **Security → Manage recovery key → Reveal recovery key**. Complete the device unlock prompt.
5. Save the recovery key in your password manager, outside Alpha. Keep it private.
6. Return to **Security** and tap **Sync now**.

**Success check:** Alpha shows **Encrypted backup synced** and a last-sync time.

Your Alpha password signs you in. Your recovery key unlocks the backup. **You need both when moving to another device.** Resetting your password cannot replace a lost recovery key.

Sync is manual: tap **Sync now** after adding, editing, or removing accounts, and on other devices to receive those changes.

## Part 5: Restore on another device

Do this while you still have access to your original device if possible.

1. On the original device, tap **Sync now** and confirm it succeeded.
2. Make sure you saved its recovery key outside Alpha.
3. Install Alpha on the new device using the same Clerk and Vercel configuration.
4. Sign in to the **same Alpha account**.
5. Open **Security → Manage recovery key**.
6. Paste the original key under **Restore from another device**, then tap **Use this recovery key**.
7. Return to **Security** and tap **Sync now**.
8. Check that your accounts and codes appear before removing anything from the old device.

Do not generate a different key and expect it to unlock the old backup. If you lose both the original device and its recovery key, use each service’s own backup codes or account recovery process.

## Troubleshooting

| What you see | What to do |
| --- | --- |
| Xcode says a newer Swift version is needed | Update to an Xcode version with Swift 6.2 support or newer. |
| Xcode cannot download packages | Check your internet connection. In Xcode, try **File → Packages → Resolve Package Versions**, then run again. |
| A signing or provisioning error | Select your own Apple Team under **Signing & Capabilities**. If needed, use a unique Bundle Identifier. |
| The simulator will not open or stays black | Quit Simulator, reopen Xcode, and try another installed iPhone simulator. A real iPhone is another option. |
| Camera unavailable | Use a real iPhone. Check camera permission in iPhone Settings, or choose **Enter setup key**. |
| A QR code is rejected | Use the service’s individual authenticator setup QR code. Website links, push approval codes, and bulk transfer QR codes are not supported. |
| Codes are rejected by a service | On iPhone, enable **Settings → General → Date & Time → Set Automatically**. Confirm you chose the right account and try a fresh code. |
| Sign-in or sign-up fails | Check your Clerk key, Native API, and email/password settings. Use keys from the same Clerk instance. |
| The verification email does not arrive | Check the address and spam folder. Use **Resend code** after the countdown. |
| “Cloud sync isn’t configured yet” | Check the exact filename `Config/Local.xcconfig`, the URL spelling in Step 6, and rebuild the app. |
| Sync is unavailable | Check `/health`, Vercel’s production environment variables, and whether you ran `server/schema.sql` in the matching Neon database. Redeploy after changing hosted variables. |
| Alpha asks for the other device’s recovery key | Restore the original key before syncing. A new key cannot unlock an existing backup. |
| Another device updated the backup | Tap **Sync now** again to combine the latest changes. |
| Accounts disappear after signing in | Local mode and signed-in accounts have separate vaults. Use **Settings → Import on-device accounts**. |
| Local.xcconfig or .env is missing from GitHub | This is intentional. These local settings are not uploaded. Create your own configuration using this guide. |

If you need help, [open a GitHub issue](https://github.com/tamal-web/AuthenticatorAlpha/issues) with the step you reached and the error message. Do not include passwords, secret keys, recovery keys, setup QR codes, or database connection strings.

## What is included, and what still needs checking

Included: custom sign-in and sign-up screens, QR/manual account setup, changing codes, search, favorites, device locking, light/dark appearance, and encrypted manual backup.

Not included: Microsoft/Google push approvals, bulk authenticator transfers, counter-based codes, passkeys, or automatic background sync.

The app has built successfully. Eight Swift core tests and five backend tests passed during development. The Swift core tests were run on macOS using the same source files. Simulator UI tests could not finish because the simulator stalled during launch. Camera scanning, biometric prompts, real email sign-up, and full sync still need end-to-end testing on a real device.

Before distributing a public release, a developer should finish production authentication setup, privacy disclosures, account/backup deletion, and stronger shared API rate limits. Use new production credentials rather than the development setup in this guide.

## For developers — optional

You can skip this section if you followed the browser-based setup above.

Useful files:

| File or folder | Purpose |
| --- | --- |
| `AuthenticatorAlpha/` | SwiftUI app, authentication, code generation, and vault storage |
| `Config/App.xcconfig` | Default public app settings |
| `Config/Local.xcconfig` | Your local overrides; ignored by Git |
| `server/.env.example` | Template for running the backup service locally |
| `server/schema.sql` | Database table setup |
| `server/vercel.json` | Vercel deployment settings |
| `AuthenticatorAlphaTests/` | Swift core tests |
| `AuthenticatorAlphaUITests/` | iOS UI tests |
| `server/test/` | Backend tests |

To run the backend locally, install Node.js 22. Open Terminal in the project folder, then run:

```sh
cd server
cp .env.example .env
```

Edit `.env` with your own database URL, Clerk secret key, and Clerk issuer. Then run:

```sh
npm ci
npm test
npm run migrate
npm start
```

The local server listens at `http://127.0.0.1:8787`. This is for development; the iOS sync client requires an HTTPS endpoint. The browser-based Neon SQL setup and `npm run migrate` create the same table, so you do not need both.

The service exposes `GET /health` and authenticated `GET`/`PUT /v1/vault`. Vaults are encrypted on the device with AES-256-GCM and stored in Neon by the verified Clerk user ID. Setup keys stay in the iOS Keychain. Revision checks prevent stale uploads from silently replacing newer backups; deletion records are retained for merging between devices.

Device locking is an app-level gate over Keychain storage. The API rate limiter is per process. These are prototype limitations to account for before production use.

# Dera Nepal

**A mobile-first rental marketplace for Nepal.** Dera Nepal is packaged as native Android and iOS applications with Capacitor. The HTML, CSS and JavaScript in `www/` are bundled locally inside the apps; this repository does not deploy or require a public website.

## Product features

- Custom email/password account flow with Nepali mobile-number validation.
- Admin role bootstrap for `koirala57111@gmail.com`.
- Rental listings for rooms, flatmates, flats, houses and commercial spaces.
- Nepal-wide city and district discovery, budget and category filters, and GPS-based nearby search.
- ImgBB-backed listing galleries and profile photographs, including previews, cover selection, image optimisation and upload progress.
- Saved properties and favourites.
- Rental enquiries, host workflows, status updates and real-time conversation streams.
- Member and landlord profiles, listing reports and administration tools.
- In-app notification inbox and optional native Firebase Cloud Messaging delivery.
- Native camera/photo selection, location, sharing, haptics, keyboard handling, Android edge-to-edge SystemBars safe-area handling and Android back navigation.

## Mobile build

The app uses Capacitor 9 (Node 24 or newer is required). The app identifier and iOS bundle ID are both `np.com.deranepal.app`. The app version lives only in `package.json`; the Android version code and iOS build number are derived from it (1.3.0 becomes 10300).

GitHub Actions builds on pushes to `main` / `master` or when manually started from the Actions tab:

- **Android:** a debug APK. Every build refreshes the permanent "latest" release, so this link never expires and needs no GitHub login: `https://github.com/<owner>/<repo>/releases/latest/download/DeraNepal-Android.apk`. The same file is also kept as a workflow artifact for 21 days.
- **iOS:** an unsigned `DeraNepal-iOS-unsigned.ipa` workflow artifact. It cannot be installed directly. Sideloading tools such as AltStore or Sideloadly re-sign it with your own Apple ID, and Xcode can sign it for TestFlight.

The native Android/iOS projects are generated during CI. `native-scripts/` applies the required native configuration every time, so native changes are not lost when the projects are regenerated. Capacitor 9 creates the iOS project with Swift Package Manager (there is no Podfile and no `.xcworkspace`), so the iOS script edits `Info.plist` and `project.pbxproj` directly. App icons and splash screens are generated from `assets/` by `@capacitor/assets`. The Android workflow includes Gradle dependency caching and retries Maven Central HTTP 429 rate-limit failures.

For local development:

```bash
npm ci
npm run build
npx cap add android
npm run assets:android
python3 native-scripts/configure-android.py
npx cap sync android
# On macOS, for iOS:
npx cap add ios
npm run assets:ios
bash native-scripts/configure-ios.sh
npx cap sync ios
```

To change the icon or splash screen, replace the PNG files in `assets/` and rebuild.

## Firebase and push notifications

The existing Firebase project is `cloud-db-studio`. All Dera Nepal application records remain under the Realtime Database root `/dera-nepal`.

The push sender is in `functions/index.js`. It watches new records at:

```text
/dera-nepal/notifications/{userId}/{notificationId}
```

It looks up the recipient's registered devices under:

```text
/dera-nepal/deviceTokens/{userId}/{deviceKey}
```

Then it sends an FCM notification and records delivery results under:

```text
/dera-nepal/pushDeliveryStatus/{userId}/{notificationId}
```

### One-time native Firebase files (no GitHub Secrets)

To build with real FCM token registration, put the two platform client configuration files directly in the repository:

- Android: `native-config/android/google-services.json`
- iOS: `native-config/ios/GoogleService-Info.plist`

Both must be downloaded from the existing Firebase project after registering the matching Android/iOS apps with the exact identifier `np.com.deranepal.app`. These are Firebase client configuration files, not Admin SDK credentials. The mobile workflow copies them automatically; no GitHub Secrets entry is used.

**iOS remote push is not wired into the build yet.** Apple requires a paid Apple Developer account, the Push Notifications capability, an APNs authentication key uploaded to the Firebase iOS app, and a signed app with a matching provisioning profile, and an unsigned CI build cannot receive notifications on a real iPhone. With Capacitor 9's Swift Package Manager project, the Firebase iOS SDK also has to be added through SwiftPM, which is not automated. If `native-config/ios/GoogleService-Info.plist` is present, the build prints a warning and carries on without push. In-app notifications work on iOS regardless.

### Deploy the trusted FCM sender once

From the repository root, with the Firebase CLI account already authorised for `cloud-db-studio`:

```bash
npm run deploy:push
```

This installs the `functions/` dependencies and deploys `deliverDeraNepalPush`. Firebase Cloud Functions deployment requires the Firebase project to use the Blaze (pay-as-you-go) plan. Firebase Cloud Messaging itself has no-cost usage; other Google Cloud services and usage beyond free allowances can incur charges. Set a budget alert before enabling billing.

The app can still build without the native Firebase files, but native push registration remains disabled until the files are added and the sender is deployed. In-app notifications continue to work separately.

## ImgBB image handling

Property and profile photographs are uploaded to ImgBB. Image metadata and deletion links are stored under `/dera-nepal`; the public listing image objects omit ImgBB deletion URLs. The app shows upload progress and disables the relevant controls while uploads are running.

ImgBB's documented API is an upload endpoint. It returns a `delete_url` for manual removal; it does not provide a documented API endpoint to list, edit or directly delete an uploaded image. The app can replace a picture, change its cover, remove it from a Dera Nepal listing, and open ImgBB's returned deletion link for remote deletion.

**Important:** an ImgBB API key embedded in a mobile app can be extracted by app users. It is not a private secret. Restrict/monitor the key where possible and rotate it if it is exposed or abused. Never put Firebase service-account keys, Apple signing keys or other server credentials in the mobile app or repository.

## Realtime Database layout

All application records use this root:

```text
/dera-nepal
  users/
  credentials/
  userIndex/
  listings/
  requests/
  messages/
  favorites/
  notifications/
  deviceTokens/
  pushDeliveryStatus/
  imageDeleteLinks/
  reports/
  meta/
```

## Security note before a public launch

The requested custom login interface is retained and passwords are processed with PBKDF2 rather than stored as plaintext. However, the current client-side login does not create a Firebase-authenticated identity or a server-verifiable session. Consequently, browser/app role checks are not a substitute for Realtime Database security rules. If the database permits unauthenticated reads/writes, a technically capable user can bypass client-side checks, alter records or impersonate admin/member actions. The app should not be opened to the public with permissive database rules. Before launch, keep the same custom login UI but add trusted server-side authentication/authorization (or Firebase custom-token authentication) and enforce ownership/admin rules in RTDB.

## Repository layout

```text
www/                    Local app UI bundled into native apps (fonts are bundled, nothing loads from a CDN)
assets/                 Source icon and splash images for @capacitor/assets
native-scripts/         Repeatable Android/iOS native project configuration
native-config/          Optional platform Firebase client configuration files
functions/              Trusted FCM notification sender
.github/workflows/      Android and iOS build automation
```

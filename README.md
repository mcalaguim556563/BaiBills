# BaiBills

**Home Bills Reminder**: a Flutter Android app for one person managing their own
household bills in Philippine pesos.

- Sign in with Google or register with email (Firebase Authentication)
- Home: monthly totals, due this week, overdue counts, quick actions, status tips
- Bills: search, filters, add/edit, swipe-delete with Undo
- Record payment: actual amount, date, method (Cash, E-wallet, Bank,
  Payment Center), Undo; monthly bills roll to the next month automatically
- History grouped by month with category filters
- Reminders tab: notification settings, scheduled alerts, and offline reminders (Android)
- Account sheet: editable profile info, appearance theme, and account controls
- Per-account local SQLite storage on Android

Until Firebase is configured, the app offers an offline demo mode with sample
bills stored on the device.

## Quick start

```sh
flutter pub get
flutter test
flutter run
```

## Firebase setup

1. Create a Firebase project and enable **Email/Password** and **Google** in
   **Authentication → Sign-in method**.
2. Run FlutterFire in the project root (keep package `com.baibills.bai_bills`):
   ```sh
   flutterfire configure --platforms=android,web
   ```
3. Add your Android debug/release SHA-1 and SHA-256 fingerprints (`cd android && ./gradlew signingReport`) in Firebase Project Settings, then re-run `flutterfire configure`.

## Build release APK

```sh
flutter build apk --release
```

Plus Jakarta Sans is bundled under the SIL Open Font License (`assets/fonts/OFL-PlusJakartaSans.txt`).

# BaiBills

**Home Bills Reminder**: a Flutter Android app for one person managing their own
household bills in Philippine pesos.

- Sign in with Google or register with email (Firebase Authentication)
- Home: monthly totals, this week, overdue, quick actions, smart tip
- Bills: search, filters, add/edit, swipe-delete with Undo
- Record payment: actual amount, date, method (Cash, E-wallet, Bank,
  Payment Center), Undo; monthly bills roll to the next month automatically
- History grouped by month with category filters
- Reminders 1, 3, or 7 days before, at your chosen time, offline (Android)
- Bills saved on the phone in SQLite, per account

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

Chapter 2 documents and wireframes are in [docs](docs). Plus Jakarta Sans is
bundled under the SIL Open Font License (`assets/fonts/OFL-PlusJakartaSans.txt`).

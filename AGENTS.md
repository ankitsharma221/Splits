# AGENTS.md

This file provides guidance to agents when working with code in this repository.

SplitSnap helps people remember small UPI payments and split them later: pay in your own UPI app, snap what was bought, see each day as a story, then split the whole day at once.

## Commands (run from the repository root)
Needs Flutter 3.32.8 or newer.
- **Get dependencies**: `flutter pub get`
- **Analyze / Lint**: `flutter analyze lib test`
- **Run all tests**: `flutter test`
- **Run a single test file**: `flutter test test/app_test.dart`
- **Run a single test by name**: `flutter test test/app_test.dart --plain-name "<test name>"`
- **Run on a phone**: `flutter run` (uses the `standard` flavor)
- **Build a test APK**: `flutter build apk --release --flavor standard --target-platform android-arm,android-arm64`

## Flavors
- `standard`: the Play Store build. It must not contain any SMS permission.
- `sms`: adds `READ_SMS` for the optional SMS backup (`android/app/src/sms/AndroidManifest.xml`). Not for the Play Store. `SmsInbox.isSupported()` hides the setting in builds without it.

## Product rules
- Paying never takes two scans. Scan in SplitSnap if the UPI app takes the QR from us (`UpiApp.takesQr`), or else only inside the UPI app.
- Nothing pops up when a payment happens. The only notification is the night reminder, and it never shows amounts or names.
- The app never sends anything by itself. The user presses send in WhatsApp or the share sheet.
- Names are optional when splitting. A headcount is enough.
- No login, no server, no background service.

## Project-Specific Rules & Gotchas
- **Import naming collision**: Always use `import 'package:flutter/material.dart' hide Split;` in widgets/screens that import `lib/models/split.dart`.
- **Web guards**: Wrap all notification, SMS and permission calls in `if (!kIsWeb)` checks to prevent web runtime crashes.
- **Partial updates**: Location arrives after a payment is saved. Always use `AppDatabase.instance.updatePaymentFields()`, never a whole-row write, so it can't overwrite what the user typed.
- **Payments are saved before the UPI app opens**, as `started`. Android may close the app during the payment; `unconfirmedProvider` then asks the user what happened.
- **Never pay with a `upi://pay` link.** Paytm and PhonePe refuse links to personal UPI IDs ("UPI risk policy"). `UpiLauncher.sendQr` shares a picture of the QR instead, as if from the gallery, and `UpiLauncher.open` just opens the app. Pictures reportedly work only up to ₹2,000 (`UpiQr.pictureLimit`). Never add or change parameters to make a QR look like a business.
- **QR pictures get a new file name every time.** A UPI app may remember a picture by its address and show the previous shop.
- **Unknown amounts**: a payment made by just opening the UPI app is saved with amount 0 until the user is back. Check `Payment.amountUnknown` before showing the amount of a `started` payment.
- **Signed QRs** (`sign=` in the link) must reach the UPI app unchanged. Changing even the amount makes it reject them. See `UpiQr.payUri`.
- **Photos**: the database stores file names, never full paths. Read and write them through `PhotoStore`.
- **Backups** copy every table. After a schema change, raise the database version and check `exportAll`/`importAll`.
- **WhatsApp link formatting**: use `whatsappNumber()` in `lib/core/share/whatsapp.dart` (digits only, `91<10-digit-phone>`), and open via `LaunchMode.externalApplication`.
- **Privacy text** is in two places: `docs/PRIVACY.md` and `lib/screens/settings/privacy_screen.dart`. Change both together.

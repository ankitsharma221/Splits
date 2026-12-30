# Publishing SplitSnap on Google Play

Google changes these rules, so check each step in Play Console as you go.

## 1. Make your signing key (once)

This key proves an update comes from you. **Keep it, and its password, somewhere safe and never put it on GitHub.**

```bash
keytool -genkey -v -keystore ~/splitsnap-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties` (git ignores this file):

```properties
storeFile=/full/path/to/splitsnap-upload.jks
storePassword=your password
keyAlias=upload
keyPassword=your password
```

Without this file, builds are signed with a test key. Google Play refuses those.

## 2. Build the file to upload

```bash
flutter build appbundle --release --flavor standard
```

Upload `build/app/outputs/bundle/standardRelease/app-standard-release.aab`. Raise the number after `+` in `version:` in `pubspec.yaml` before every new upload.

Always upload `standard`. The `sms` version asks for SMS access, which Google allows only for a few kinds of app.

## 3. Put the privacy policy online

Google needs a public link to `docs/PRIVACY.md`. If this repository is public, its GitHub page works.

## 4. Fill in the store page

- **Name**: SplitSnap: Pay, Snap, Split
- **Short description**: Remember every small payment, then split the whole day with friends.
- **Full description**:

  > Paid at 12 shops and can't remember what for? SplitSnap keeps every small UPI payment with a photo, time and place, so your day reads like a story.
  >
  > • Scan any UPI QR and pay in your own UPI app
  > • See what each month cost, and what it went on
  > • Snap what you bought, or just skip
  > • Look back at any day, or search it a month later
  > • Split a whole day with friends in one go
  > • Send one card with a QR, so friends can pay you back
  > • See who still owes you
  >
  > No login. No ads. Everything stays on your phone.

- **Icon**: `docs/play/icon-512.png`
- **Screenshots**: at least 2 from your phone. My day, Split and the bill card show the idea best.
- **Feature picture**: 1024 × 500, needed before publishing.
- **Category**: Finance

## 5. Answer the questions

- **Data safety**: we collect nothing ourselves, but the QR scanner (Google ML Kit) sends Google technical details. Google lists what to declare at https://developers.google.com/ml-kit/android-data-disclosure.
- **Financial features**: SplitSnap does not lend, hold or move money. Payments happen in the user's own UPI app.
- **Location**: used only while the app is open.
- **Ads**: none.

## 6. Test with 12 people

New personal developer accounts must run a closed test before publishing: at least 12 testers who stay joined for 14 days in a row. Friends you split bills with are the best testers. Then ask for production access in Play Console.

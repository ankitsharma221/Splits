# Ask Mode Guidelines (SplitSnap)

- **Repository layout**: the Flutter project is at the repository root.
- **Database schema**: local SQLite database `splitsnap.db`, version 2 (`lib/core/database/app_database.dart`): `payments`, `shops` (nicknames), `day_notes`, `day_people`, `splits`, `split_members`. There is no server or login.
- **SMS**: read only when the app opens, only in the `sms` flavor, and only if the user turns it on. There is no background service.
- **Paying**: the app opens the user's own UPI app with the QR's link. It never handles money.

# Plan Mode Guidelines (SplitSnap)

- **One isolate**: there are no background services or overlays. Reminders are booked ahead with `ReminderService.book()` when the app is open or a payment changes.
- **State flow**: `paymentsProvider`, `dayNotesProvider` and `splitsProvider` hold everything from the database. Day stories, search, friends and totals are computed from them.
- **Native code** is limited to `MainActivity.kt`: listing and opening UPI apps (`splitsnap/upi`) and reading bank SMS (`splitsnap/sms`).

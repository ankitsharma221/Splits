# Ask Mode Guidelines (SplitSnap)

- **Repository Layout**: The root repository is a container containing the Flutter project nested in `split_snap/`.
- **Database Schema**: Local SQLite database `splitsnap.db` version 1 (`AppDatabase` in `lib/core/database/app_database.dart`) with tables `splits` and `split_members` (ON DELETE CASCADE). There is no remote cloud backend or auth layer.
- **SMS & Permissions Context**: SMS detection is automated via `flutter_background_service` polling `flutter_sms_inbox` on Android. iOS does not support background SMS interception.
- **Floating Bubble Mechanism**: Handled via `flutter_overlay_window`. If ignored for 3 minutes, an auto-hide timer triggers a low-priority notification via `NotificationService` and records the split as incomplete.

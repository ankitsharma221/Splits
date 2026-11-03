# Agent Mode Guidelines (SplitSnap)

- **Execution Directory**: All Flutter CLI commands (`flutter analyze`, `flutter test`, `flutter pub`) must be executed with working directory set to `split_snap/`.
- **Import Shadowing**: In any screen or widget using `Split` model (`lib/models/split.dart`), explicitly hide `Split` from Flutter Material (`import 'package:flutter/material.dart' hide Split;`).
- **Isolate Pragma**: Background task handlers (`onBackgroundServiceStart`, `overlayMain`, `startOverlayEntry`) require `@pragma('vm:entry-point')` for Dart ahead-of-time (AOT) compiler retention.
- **Database Partial Updates**: Never call `updateSplit()` from `ContextCaptureService` or background isolates; call `AppDatabase.instance.updateSplitContext(id, latitude, longitude, locationName, wifiName)` to prevent race conditions with UI forms.
- **UPI Parsing Rules**: `UpiParser.parse()` ignores credit messages (`credited|received|added`). Ensure debit regex includes `debited|paid|sent|transferred|deducted|withdrawn` and currency symbols (`rs`, `inr`, `₹`).
- **Overlay & Background Service IPC**: Inter-isolate communication uses `FlutterOverlayWindow.shareData()` and `service.invoke('show_bubble', data)` / `service.on('show_bubble')` with JSON-compatible map payloads.

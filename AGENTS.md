# AGENTS.md

This file provides guidance to agents when working with code in this repository.

## Commands (Run from `split_snap/` directory)
- **Get dependencies**: `flutter pub get`
- **Analyze / Lint**: `flutter analyze lib test`
- **Run all tests**: `flutter test`
- **Run a single test file**: `flutter test test/widget_test.dart`
- **Run a single test by name**: `flutter test test/widget_test.dart --plain-name "<test name>"`
- **Build Android debug APK**: `flutter build apk --debug --target-platform android-arm,android-arm64 --android-skip-build-dependency-validation`

## Project-Specific Rules & Gotchas
- **Import naming collision**: Always use `import 'package:flutter/material.dart' hide Split;` in widgets/screens that import `lib/models/split.dart`.
- **Isolate entry points**: Background service (`onBackgroundServiceStart` in `lib/core/services/background_sms_service.dart`) and overlay (`overlayMain` in `lib/main.dart`) MUST keep the `@pragma('vm:entry-point')` annotation.
- **Web guards**: Wrap all background service, notification, and overlay calls in `if (!kIsWeb)` checks to prevent web runtime crashes.
- **Context updates**: When updating GPS/WiFi coordinates from background isolates, always use `AppDatabase.instance.updateSplitContext()` instead of `updateSplit()` to avoid overwriting user edits.
- **WhatsApp link formatting**: In `SplitDetailScreen`, strip non-digits from member phone numbers, ensure `91` country code prefix (`91<10-digit-phone>`), and open via `LaunchMode.externalApplication`.

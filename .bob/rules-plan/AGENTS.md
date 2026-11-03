# Plan Mode Guidelines (SplitSnap)

- **Multi-Isolate Architecture**: The application operates across 3 Dart isolates on Android:
  1. Main UI Isolate (`main()`)
  2. Background SMS Service Isolate (`onBackgroundServiceStart()`)
  3. Overlay Window Isolate (`BubbleOverlay.startOverlayEntry()`)
  Do not introduce shared in-memory state across these isolates; persist state to SQLite or pass serializable payloads through service events and overlay shareData.
- **Background GPS Retry Loop**: Location capture (`ContextCaptureService`) performs up to 3 retries with 30s delays before giving up; plans modifying capture must account for async lifecycle and background battery optimizations.
- **State Flow**: `splitsProvider` (`AsyncNotifierProvider`) is the single source of truth for split state in the UI. `incompleteSplitsProvider` and `totalOwedProvider` watch `splitsProvider` for automatic reactive recomputation.

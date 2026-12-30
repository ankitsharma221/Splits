# Agent Mode Guidelines (SplitSnap)

Commands, flavors and project rules are in the root `AGENTS.md`. Also:

- **Fakes for tests**: the camera, scanner, UPI app, location and clock are Riverpod providers (`qrScannerProvider`, `snapCameraProvider`, `upiLauncherProvider`, `contextCaptureProvider`, `nowProvider`). `test/support/harness.dart` replaces them and runs the whole app on a real database.
- **Bank SMS parsing**: `UpiParser.parse()` must skip credits, refunds, OTPs, failed payments and upcoming AutoPay notices. Add a real message (with changed account and reference numbers) to `test/upi_parser_test.dart` for every fix.

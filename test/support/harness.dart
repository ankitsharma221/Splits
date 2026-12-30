import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:split_snap/core/database/app_database.dart';
import 'package:split_snap/core/photos/photo_store.dart';
import 'package:split_snap/core/services/context_capture_service.dart';
import 'package:split_snap/core/upi/upi_launcher.dart';
import 'package:split_snap/main.dart';
import 'package:split_snap/providers/payments_provider.dart';
import 'package:split_snap/providers/settings_provider.dart';
import 'package:split_snap/screens/pay/qr_scanner.dart';
import 'package:split_snap/screens/snap/snap_camera.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A real 1×1 image, standing in for camera photos.
final onePixel = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

class FakeUpi implements UpiLauncher {
  /// Whether the apps accept a picture of a QR.
  bool takesQr = true;
  /// Whether handing over the picture fails.
  bool refusesQr = false;
  bool missing = false;

  /// "gpay" when just opened, "gpay qr" when sent a picture.
  final opened = <String>[];
  Uint8List? picture;

  @override
  Future<List<UpiApp>> installedApps() async => [
        UpiApp(package: 'gpay', name: 'GPay', takesQr: takesQr),
        UpiApp(package: 'phonepe', name: 'PhonePe', takesQr: takesQr),
      ];

  @override
  Future<void> sendQr(Uint8List picture, String package) async {
    if (missing || refusesQr) throw PlatformException(code: 'no_app');
    this.picture = picture;
    opened.add('$package qr');
  }

  @override
  Future<void> open(String package) async {
    if (missing) throw PlatformException(code: 'no_app');
    opened.add(package);
  }
}

/// Runs the whole app on a real database, with a pretend camera, UPI app,
/// location and clock.
class Harness {
  final WidgetTester tester;
  final upi = FakeUpi();
  DateTime now = DateTime(2026, 11, 28, 12, 10); // A Saturday.
  String nextQr = 'upi://pay?pa=ramesh@paytm&pn=Ramesh%20Kumar';
  String? place = 'Sarojini Nagar';
  Uint8List scanPhoto = onePixel;
  Uint8List snapPhoto = onePixel;

  Harness(this.tester);

  static Future<void> useTempStorage(Directory dir) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => dir.path);
    sqfliteFfiInit();
    databaseFactoryOrNull = databaseFactoryFfiNoIsolate;
    await databaseFactory.setDatabasesPath(dir.path);
    await AppDatabase.instance.reset();
    await PhotoStore.init();
  }

  Future<void> open({
    bool onboarded = true,
    Map<String, Object> prefs = const {},
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final dir = Directory.systemTemp.createTempSync('splitsnap');
    await tester.runAsync(() => useTempStorage(dir));
    addTearDown(() async {
      await AppDatabase.instance.reset();
      dir.deleteSync(recursive: true);
    });
    SharedPreferences.setMockInitialValues(
        {if (onboarded) 'memory_onboarded': true, ...prefs});
    await start();
  }

  /// Starts the app, or restarts it as if Android had closed it.
  Future<void> start() async {
    await tester.pumpWidget(const SizedBox());
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        nowProvider.overrideWithValue(() => now),
        upiLauncherProvider.overrideWithValue(upi),
        contextCaptureProvider.overrideWithValue(
            () async => CapturedContext(
                latitude: place == null ? null : 28.57,
                longitude: place == null ? null : 77.19,
                locationName: place)),
        qrScannerProvider.overrideWithValue((onScan) => Align(
              alignment: Alignment.center,
              child: ElevatedButton(
                onPressed: () => onScan(nextQr, scanPhoto),
                child: const Text('fake scan'),
              ),
            )),
        snapCameraProvider.overrideWithValue((onPhoto) => Center(
              child: ElevatedButton(
                onPressed: () => onPhoto(snapPhoto),
                child: const Text('fake shutter'),
              ),
            )),
      ],
      child: const SplitSnapApp(),
    ));
    await settle();
  }

  /// Lets real file and database work finish, then the animations.
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  Future<void> tap(Finder finder) async {
    // Lists only build what's near the screen, so look below, then above.
    final list = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
      await tester.drag(list.first, Offset(0, i < 20 ? -150 : 150));
      await tester.pump();
    }
    await tester.ensureVisible(finder.first);
    await tester.pump();
    await tester.tap(finder.first);
    await settle();
  }

  Future<void> tapText(String text) => tap(find.text(text));

  Future<void> type(Finder field, String text) async {
    await tester.enterText(field, text);
    await settle();
  }

  /// Scans [nextQr] with SplitSnap's own scanner.
  Future<void> scan() async {
    if (find.text('fake scan').evaluate().isEmpty) {
      await tap(find.bySemanticsLabel('Pay'));
    }
    await tapText('fake scan');
  }

  /// Scans, pays and tags one payment, ending on My Day.
  Future<void> payFor(String amount,
      {String? tag, DateTime? at, String? qr}) async {
    if (at != null) now = at;
    if (qr != null) nextQr = qr;
    await scan();
    await type(find.byType(TextField), amount);
    // Big amounts are paid inside the UPI app instead.
    await tap(find.textContaining(RegExp('with GPay|Open GPay to pay')));
    await tapText('Yes, paid');
    if (tag != null) await tapText(tag);
    await tapText('fake shutter');
  }
}

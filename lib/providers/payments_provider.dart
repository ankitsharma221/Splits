import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/database/app_database.dart';
import '../core/photos/photo_store.dart';
import '../core/services/context_capture_service.dart';
import '../core/services/sms_backup.dart';
import '../core/upi/upi_launcher.dart';
import '../core/upi/upi_qr.dart';
import '../models/day_story.dart';
import '../models/payment.dart';
import 'settings_provider.dart';

final upiLauncherProvider = Provider<UpiLauncher>((_) => AndroidUpiLauncher());

final upiAppsProvider = FutureProvider<List<UpiApp>>(
    (ref) => ref.watch(upiLauncherProvider).installedApps());

/// Where the phone is right now. Overridden in tests.
final contextCaptureProvider = Provider<Future<CapturedContext> Function()>(
    (_) => () => ContextCaptureService.instance.capture(maxRetries: 1));

/// The clock. Overridden in tests.
final nowProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Every payment, oldest first.
final paymentsProvider =
    AsyncNotifierProvider<PaymentsNotifier, List<Payment>>(PaymentsNotifier.new);

/// One day's payments as a story. The key must come from [dayOf].
final dayStoryProvider = Provider.family<AsyncValue<DayStory>, DateTime>(
    (ref, day) => ref
        .watch(paymentsProvider)
        .whenData((all) => DayStory.from(day, all)));

/// The tag the user last gave this shop, as a guess for next time.
PaymentTag? usualTag(List<Payment> payments, String? vpa) {
  if (vpa == null) return null;
  for (final p in payments.reversed) {
    if (p.payeeVpa == vpa && p.tag != null) return p.tag;
  }
  return null;
}

/// Payments handed to a UPI app that we never heard back about, e.g. because
/// Android closed SplitSnap while the UPI app was open.
final unconfirmedProvider = Provider<List<Payment>>((ref) => [
      for (final p in ref.watch(paymentsProvider).valueOrNull ?? const [])
        if (p.status == PaymentStatus.started) p,
    ]);

class PaymentsNotifier extends AsyncNotifier<List<Payment>> {
  static final _db = AppDatabase.instance;

  @override
  Future<List<Payment>> build() => _db.getAllPayments();

  // Keeps the old list on screen while reloading, so nothing flickers.
  Future<void> _reload() async =>
      state = await AsyncValue.guard(_db.getAllPayments);

  /// Saves a scanned payment *before* the UPI app opens, so it survives even
  /// if Android closes SplitSnap in the meantime. [here] is where the QR was
  /// scanned; pass it if the lookup already started.
  Future<Payment> startScanned(UpiQr qr, double amount,
      {Uint8List? shopPhoto, Future<CapturedContext>? here}) async {
    final photo = shopPhoto == null ? null : await PhotoStore.save(shopPhoto);
    final id = await _db.insertPayment(Payment(
      amount: amount,
      payeeName: qr.payeeName,
      payeeVpa: qr.payeeVpa,
      shopPhoto: photo,
      status: PaymentStatus.started,
      source: PaymentSource.scan,
      paidAt: ref.read(nowProvider)(),
    ));
    await _reload();
    unawaited(_attachPlace(id, here ?? ref.read(contextCaptureProvider)()));
    return state.requireValue.firstWhere((p) => p.id == id);
  }

  /// Notes that the user is leaving for their UPI app without scanning here.
  /// The amount follows once they're back.
  Future<Payment> startUnscanned() async {
    final payment = await addManual(Payment(
      amount: 0,
      status: PaymentStatus.started,
      source: PaymentSource.manual,
      paidAt: ref.read(nowProvider)(),
    ));
    unawaited(_attachPlace(payment.id!, ref.read(contextCaptureProvider)()));
    return payment;
  }

  /// Pass [amount] if it wasn't known when the payment started.
  Future<void> confirm(int id, {double? amount}) => _update(id, {
        'status': PaymentStatus.paid.name,
        if (amount != null) 'amount': amount,
      });

  /// Tries again for a payment whose place wasn't found. Call only while the
  /// user is still at the shop.
  Future<void> retryPlace(int id) async {
    final payment = find(id);
    if (payment == null || payment.latitude != null) return;
    await _attachPlace(id, ref.read(contextCaptureProvider)());
  }

  Payment? find(int id) =>
      state.valueOrNull?.where((p) => p.id == id).firstOrNull;

  Future<Payment> addManual(Payment payment) async {
    final id = await _db.insertPayment(payment);
    await _reload();
    return state.requireValue.firstWhere((p) => p.id == id);
  }

  Future<void> saveItemPhoto(Payment payment, Uint8List bytes) async {
    final photo = await PhotoStore.save(bytes);
    await _update(payment.id!, {'item_photo': photo});
    await PhotoStore.delete(payment.itemPhoto);
  }

  Future<void> setTag(int id, PaymentTag? tag) => _update(id, {'tag': tag?.name});

  Future<void> nameShop(String vpa, String nickname) async {
    await _db.nameShop(vpa, nickname);
    await _reload();
  }

  Future<void> editDetails(
    int id, {
    required double amount,
    required String? item,
    required PaymentTag? tag,
    required String? payeeName,
    required String? place,
    required DateTime paidAt,
  }) =>
      _update(id, {
        'amount': amount,
        'item': item,
        'tag': tag?.name,
        'payee_name': payeeName,
        'location_name': place,
        'paid_at': paidAt.toIso8601String(),
      });

  Future<void> remove(Payment payment) async {
    await _db.deletePayment(payment.id!);
    await _reload();
    await PhotoStore.delete(payment.shopPhoto);
    await PhotoStore.delete(payment.itemPhoto);
  }

  /// Picks up payments the user forgot to scan. Does nothing unless they
  /// turned SMS backup on.
  Future<void> syncSms() async {
    final settings = ref.read(settingsProvider);
    if (!settings.smsBackup) return;
    final now = ref.read(nowProvider)();
    final fresh = [
      for (final sms in await SmsInbox.since(now.subtract(const Duration(days: 7))))
        if (sms.id > settings.lastSmsId) sms,
    ];
    if (fresh.isEmpty) return;

    final plan = planSmsBackup(fresh, await _db.getAllPayments());
    for (final p in plan.toAdd) {
      await _db.insertPayment(p);
    }
    for (final e in plan.matched.entries) {
      final fromBank = plan.filled[e.key];
      await _db.updatePaymentFields(e.key, {
        'sms_id': e.value,
        // The bank saying so also settles any "did it go through?" doubt.
        'status': PaymentStatus.paid.name,
        if (fromBank != null) ...{
          'amount': fromBank.amount,
          'payee_name': fromBank.payeeName,
          'payee_vpa': fromBank.payeeVpa,
        },
      });
    }
    await ref.read(settingsProvider.notifier).setLastSmsId(
        fresh.map((s) => s.id).reduce((a, b) => a > b ? a : b));
    await _reload();
  }

  Future<void> _update(int id, Map<String, Object?> fields) async {
    await _db.updatePaymentFields(id, fields);
    await _reload();
  }

  Future<void> _attachPlace(int id, Future<CapturedContext> lookup) async {
    try {
      final here = await lookup;
      final fields = {
        if (here.latitude != null) 'latitude': here.latitude,
        if (here.longitude != null) 'longitude': here.longitude,
        // Never over a place the user typed in the meantime.
        if (here.locationName != null && find(id)?.locationName == null)
          'location_name': here.locationName,
      };
      if (fields.isNotEmpty) await _update(id, fields);
    } catch (_) {
      // The place is a bonus; the payment is already saved without it.
    }
  }
}

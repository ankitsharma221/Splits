import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../models/payment.dart';
import '../utils/upi_parser.dart';

class BankSms {
  final int id;
  final String sender;
  final String body;
  final DateTime receivedAt;
  const BankSms({
    required this.id,
    required this.sender,
    required this.body,
    required this.receivedAt,
  });
}

/// Reads the SMS inbox through `MainActivity.kt`.
class SmsInbox {
  static const _channel = MethodChannel('splitsnap/sms');

  /// False in the Play Store build, which doesn't ask for SMS access at all.
  static Future<bool> isSupported() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('supported') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<List<BankSms>> since(DateTime time) async {
    final rows = await _channel.invokeListMethod<Map>(
            'since', {'millis': time.millisecondsSinceEpoch}) ??
        const [];
    return [
      for (final r in rows)
        BankSms(
          id: (r['id'] as num).toInt(),
          sender: r['sender'] as String? ?? '',
          body: r['body'] as String? ?? '',
          receivedAt:
              DateTime.fromMillisecondsSinceEpoch((r['date'] as num).toInt()),
        ),
    ];
  }
}

/// What to do with the payments found in new SMS.
class SmsPlan {
  /// Payments the user forgot to scan.
  final List<Payment> toAdd;

  /// Payment id → SMS id, for payments we already had.
  final Map<int, int> matched;

  /// Payment id → what the bank said, for matched payments whose amount the
  /// user hadn't typed yet.
  final Map<int, Payment> filled;
  const SmsPlan(this.toAdd, this.matched, this.filled);
}

/// The bank's SMS can lag behind the scan by a few minutes.
const _matchWindow = Duration(minutes: 10);

/// Pairs new bank SMS with payments already saved, one to one, so that two
/// ₹20 chais stay two payments and a scanned one is never counted twice.
SmsPlan planSmsBackup(List<BankSms> messages, List<Payment> existing) {
  final usedSms = {for (final p in existing) p.smsId};
  final open = [for (final p in existing) if (p.smsId == null) p];
  final toAdd = <Payment>[];
  final matched = <int, int>{};
  final filled = <int, Payment>{};

  final inOrder = [...messages]
    ..sort((a, b) => a.receivedAt.compareTo(b.receivedAt));
  for (final sms in inOrder) {
    if (usedSms.contains(sms.id)) continue;
    final found =
        UpiParser.parse(sms.body, sms.sender, receivedAt: sms.receivedAt);
    if (found == null) continue;

    Duration gap(Payment p) => p.paidAt.difference(found.detectedAt).abs();
    Payment? closest(bool Function(Payment) test) =>
        (open.where((p) => test(p) && gap(p) <= _matchWindow).toList()
              ..sort((a, b) => gap(a).compareTo(gap(b))))
            .firstOrNull;

    final fromBank = Payment(
      amount: found.amount,
      payeeName: found.merchant,
      payeeVpa: found.vpa,
      source: PaymentSource.sms,
      smsId: sms.id,
      paidAt: found.detectedAt,
    );
    final same = closest((p) => (p.amount - found.amount).abs() < 0.005) ??
        closest((p) => p.amountUnknown);
    if (same == null) {
      toAdd.add(fromBank);
      continue;
    }
    open.remove(same);
    matched[same.id!] = sms.id;
    if (same.amountUnknown) filled[same.id!] = fromBank;
  }
  return SmsPlan(toAdd, matched, filled);
}

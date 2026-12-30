import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_launcher.dart';
import '../../core/upi/upi_qr.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common.dart';
import '../day/payment_sheet.dart';
import '../day/unconfirmed_card.dart';
import 'amount_screen.dart';
import 'pay_details_screen.dart';
import 'qr_scanner.dart';

/// The app opens here: point at a shop's QR and pay.
class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({super.key});

  @override
  ConsumerState<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends ConsumerState<PayScreen> {
  /// While paying, the scanner is taken down so the snap camera can start.
  bool _paying = false;
  String? _rejected;

  /// The QR whose page was just closed, and since when. The phone is usually
  /// still pointing at it, and opening it again would trap the user.
  String? _closed;
  final _sinceClosed = Stopwatch();

  Future<void> _onScan(String text, Uint8List? frame) async {
    if (_paying) return;
    if (text == _closed && _sinceClosed.elapsed < const Duration(seconds: 4)) {
      return;
    }
    final qr = UpiQr.tryParse(text);
    if (qr == null) {
      // The camera sees the same QR many times a second; say it once.
      if (_rejected != text) toast(context, "That's not a UPI payment QR.");
      _rejected = text;
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _paying = true;
      _rejected = null;
    });
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => PayDetailsScreen(qr: qr, frame: frame)),
    );
    if (!mounted) return;
    _closed = text;
    _sinceClosed
      ..reset()
      ..start();
    setState(() => _paying = false);
  }

  /// Opens the user's UPI app and asks for the amount afterwards. Works for
  /// every shop, because the whole payment happens inside that app.
  Future<void> _payInside(UpiApp app) async {
    if (_paying) return;
    setState(() => _paying = true); // The UPI app needs the camera.
    try {
      final payments = ref.read(paymentsProvider.notifier);
      await ref.read(settingsProvider.notifier).setLastUpiApp(app.package);
      final payment = await payments.startUnscanned();
      try {
        await ref.read(upiLauncherProvider).open(app.package);
      } on PlatformException {
        await payments.remove(payment);
        if (mounted) toast(context, "Couldn't open ${app.name}. Try another app.");
        return;
      }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => AmountScreen(payment: payment)),
      );
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  Future<void> _chooseApp(List<UpiApp> apps) async {
    final app = await showSheet<UpiApp>(
      context,
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pay with', style: display(26)),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final a in apps)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: a.icon == null
                          ? const Icon(Icons.account_balance_wallet_outlined)
                          : Image.memory(a.icon!, width: 32, height: 32),
                      title: Text(a.name),
                      onTap: () => Navigator.pop(context, a),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (app != null && mounted) await _payInside(app);
  }

  @override
  Widget build(BuildContext context) {
    final apps = ref.watch(upiAppsProvider).valueOrNull ?? const [];
    final usual = apps.length == 1
        ? apps.first
        : apps
            .where((a) => a.package == ref.watch(settingsProvider).lastUpiApp)
            .firstOrNull;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_paying) ref.watch(qrScannerProvider)(_onScan),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 60),
                    child: Text('Scan to pay',
                        style: display(32, color: Colors.white)),
                  ),
                  const SizedBox(height: 16),
                  const UnconfirmedCards(),
                  const Spacer(),
                  if (apps.isNotEmpty) ...[
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () => usual == null
                                ? _chooseApp(apps)
                                : _payInside(usual),
                            child: Text(
                                'Skip scan, open ${usual?.name ?? 'UPI app'}',
                                textAlign: TextAlign.center),
                          ),
                        ),
                        if (usual != null && apps.length > 1) ...[
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Use another UPI app',
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.white24,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(58, 58),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18)),
                            ),
                            onPressed: () => _chooseApp(apps),
                            icon: const Icon(Icons.swap_horiz),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Center(
                    child: Pill(
                      label: 'Paid already? Add it',
                      leading: const Icon(Icons.edit_outlined,
                          size: 18, color: Colors.white),
                      selected: false,
                      onDark: true,
                      onTap: () => showPaymentSheet(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

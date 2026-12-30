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

/// The app opens here. Either way the user scans only once: here, if their UPI
/// app takes the QR from us, or else inside that app.
class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({super.key});

  @override
  ConsumerState<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends ConsumerState<PayScreen> {
  /// While paying, the scanner is taken down so other cameras can start.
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

  /// Opens [app] for the user to scan there. The amount follows afterwards.
  Future<void> _payIn(UpiApp app) async {
    if (_paying) return;
    setState(() => _paying = true);
    try {
      final payments = ref.read(paymentsProvider.notifier);
      await ref.read(settingsProvider.notifier).setLastUpiApp(app.package);
      final payment = await payments.startUnscanned();
      try {
        await ref.read(upiLauncherProvider).open(app.package);
      } on PlatformException {
        await payments.remove(payment);
        if (mounted) {
          toast(context, "Couldn't open ${app.name}. Try another app.");
        }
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

  @override
  Widget build(BuildContext context) {
    final apps = ref.watch(upiAppsProvider).valueOrNull;
    if (apps == null) return const ColoredBox(color: AppColors.ink);
    final settings = ref.watch(settingsProvider);
    final usual = apps.length == 1
        ? apps.first
        : apps.where((a) => a.package == settings.lastUpiApp).firstOrNull;
    final scanHere =
        settings.sendQr && (usual?.takesQr ?? apps.any((a) => a.takesQr));
    return scanHere ? _scanner(usual) : _launcher(apps, usual);
  }

  Widget _title(String text) =>
      Text(text, style: display(32, color: Colors.white));

  Widget _addPill() => Pill(
        label: 'Paid already? Add it',
        leading:
            const Icon(Icons.edit_outlined, size: 18, color: Colors.white),
        selected: false,
        onDark: true,
        onTap: () => showPaymentSheet(context),
      );

  Widget _appPill(UpiApp app, String label) => Pill(
        label: label,
        leading: app.icon == null
            ? null
            : Image.memory(app.icon!, width: 24, height: 24),
        selected: false,
        onDark: true,
        onTap: () => _payIn(app),
      );

  Widget _scanner(UpiApp? usual) => ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!_paying) ref.watch(qrScannerProvider)(_onScan),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 60), // The torch.
                      child: _title('Scan to pay'),
                    ),
                    const SizedBox(height: 16),
                    const UnconfirmedCards(),
                    const Spacer(),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _addPill(),
                        if (usual != null)
                          _appPill(usual, 'Open ${usual.name}'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _launcher(List<UpiApp> apps, UpiApp? usual) => ColoredBox(
        color: AppColors.ink,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight - 34),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _title('Pay, then snap'),
                        const SizedBox(height: 16),
                        const UnconfirmedCards(),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        spacing: 12,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (apps.isEmpty)
                            const Text(
                              'No UPI app found on this phone. Pay your usual '
                              'way, then add it here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: AppColors.onInk,
                                  fontSize: 17,
                                  height: 1.4),
                            )
                          else if (usual != null) ...[
                            _AppTile(usual,
                                big: true, onTap: () => _payIn(usual)),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final a in apps)
                                  if (a != usual) _appPill(a, a.name),
                              ],
                            ),
                          ] else
                            for (final a in apps)
                              _AppTile(a, onTap: () => _payIn(a)),
                        ],
                      ),
                    ),
                    Center(child: _addPill()),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Opens one UPI app. [big] for the one the user always pays with.
class _AppTile extends StatelessWidget {
  final UpiApp app;
  final bool big;
  final VoidCallback onTap;
  const _AppTile(this.app, {required this.onTap, this.big = false});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: Theme.of(context).colorScheme.secondary,
          borderRadius: BorderRadius.circular(big ? 36 : 24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: big
                  ? const EdgeInsets.fromLTRB(24, 32, 24, 30)
                  : const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: big
                  ? Column(
                      children: [
                        _icon(64),
                        const SizedBox(height: 14),
                        Text('Open ${app.name}',
                            textAlign: TextAlign.center, style: display(30)),
                        const SizedBox(height: 6),
                        const Text(
                          'Scan there once, then come back.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, height: 1.35),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        _icon(36),
                        const SizedBox(width: 14),
                        Expanded(
                            child:
                                Text('Open ${app.name}', style: display(20))),
                        const Icon(Icons.arrow_forward, color: AppColors.ink),
                      ],
                    ),
            ),
          ),
        ),
      );

  Widget _icon(double size) => app.icon == null
      ? Icon(Icons.account_balance_wallet_outlined,
          size: size, color: AppColors.ink)
      : ClipRRect(
          borderRadius: BorderRadius.circular(size / 4),
          child: Image.memory(app.icon!, width: size, height: size));
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_launcher.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common.dart';
import '../day/payment_sheet.dart';
import '../day/unconfirmed_card.dart';
import 'amount_screen.dart';
import 'scan_screen.dart';

/// The app opens here: one tap to the user's own UPI app, where they scan and
/// pay as always. The amount and photo follow when they come back.
class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({super.key});

  @override
  ConsumerState<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends ConsumerState<PayScreen> {
  bool _paying = false;

  Future<void> _payIn(UpiApp app) async {
    if (_paying) return;
    _paying = true;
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
      _paying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final apps = ref.watch(upiAppsProvider).valueOrNull;
    final last = ref.watch(settingsProvider).lastUpiApp;
    final usual = apps == null
        ? null
        : apps.length == 1
            ? apps.first
            : apps.where((a) => a.package == last).firstOrNull;
    return ColoredBox(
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
                      Text('Pay, then snap',
                          style: display(32, color: Colors.white)),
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
                        if (apps != null && apps.isEmpty)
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
                              for (final a in apps!)
                                if (a != usual)
                                  Pill(
                                    label: a.name,
                                    leading: a.icon == null
                                        ? null
                                        : Image.memory(a.icon!,
                                            width: 24, height: 24),
                                    selected: false,
                                    onDark: true,
                                    onTap: () => _payIn(a),
                                  ),
                            ],
                          ),
                        ] else
                          for (final a in apps ?? const <UpiApp>[])
                            _AppTile(a, onTap: () => _payIn(a)),
                      ],
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Pill(
                        label: 'Paid already? Add it',
                        leading: const Icon(Icons.edit_outlined,
                            size: 18, color: Colors.white),
                        selected: false,
                        onDark: true,
                        onTap: () => showPaymentSheet(context),
                      ),
                      Pill(
                        label: 'Big shop? Scan here',
                        leading: const Icon(Icons.qr_code_scanner,
                            size: 18, color: Colors.white),
                        selected: false,
                        onDark: true,
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                                builder: (_) => const ScanScreen())),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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

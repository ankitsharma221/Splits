import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/services/context_capture_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/qr_picture.dart';
import '../../core/upi/upi_launcher.dart';
import '../../core/upi/upi_qr.dart';
import '../../models/payment.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common.dart';
import '../snap/snap_screen.dart';
import 'amount_field.dart';

enum _Answer { paid, notPaid, didNotOpen }

/// Amount and UPI app for the shop that was just scanned.
class PayDetailsScreen extends ConsumerStatefulWidget {
  final UpiQr qr;
  final Uint8List? frame;
  const PayDetailsScreen({super.key, required this.qr, this.frame});

  @override
  ConsumerState<PayDetailsScreen> createState() => _PayDetailsScreenState();
}

class _PayDetailsScreenState extends ConsumerState<PayDetailsScreen> {
  late final _amount = TextEditingController(
      text: widget.qr.amount?.toStringAsFixed(2).replaceFirst('.00', ''));
  String? _package;
  bool _busy = false;

  /// Looked up while the user types the amount. Once the UPI app is in front,
  /// Android may refuse to say where we are.
  late final Future<CapturedContext> _here;

  @override
  void initState() {
    super.initState();
    _here = ref.read(contextCaptureProvider)()..ignore();
  }

  double get _value => double.tryParse(_amount.text) ?? 0;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<Payment> _start() => ref
      .read(paymentsProvider.notifier)
      .startScanned(widget.qr, _value, shopPhoto: widget.frame, here: _here);

  /// Sends the QR to [app] if [sendQr], or else opens it to scan there.
  Future<void> _pay(UpiApp app, {required bool sendQr}) async {
    setState(() => _busy = true);
    try {
      final payment = await _start();
      await ref.read(settingsProvider.notifier).setLastUpiApp(app.package);
      final launcher = ref.read(upiLauncherProvider);
      _Answer? answer;
      try {
        if (sendQr) {
          answer = await _sendQr(app);
          if (answer == _Answer.didNotOpen) {
            await ref.read(settingsProvider.notifier).setSendQr(false);
          }
        }
        if (!sendQr || answer == _Answer.didNotOpen) {
          await launcher.open(app.package);
          answer = await _askIfPaid(app, sentQr: false);
        }
      } on PlatformException {
        answer = _Answer.notPaid;
        if (mounted) toast(context, "Couldn't open ${app.name}. Try another app.");
      }
      if (answer == _Answer.paid) await _finish(payment);
      if (answer == _Answer.notPaid) {
        await ref.read(paymentsProvider.notifier).remove(payment);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<_Answer?> _sendQr(UpiApp app) async {
    final picture = await qrPicture(widget.qr.payUri(_value));
    try {
      await ref.read(upiLauncherProvider).sendQr(picture, app.package);
    } on PlatformException {
      return _Answer.didNotOpen;
    }
    return _askIfPaid(app, sentQr: true);
  }

  Future<void> _saveOnly() async {
    setState(() => _busy = true);
    await _finish(await _start());
  }

  Future<void> _finish(Payment payment) async {
    final payments = ref.read(paymentsProvider.notifier);
    await payments.confirm(payment.id!);
    unawaited(payments.retryPlace(payment.id!));
    if (!mounted) return;
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => SnapScreen(payment: payment)),
    );
  }

  /// Null if this page is gone, so nobody can answer.
  Future<_Answer?> _askIfPaid(UpiApp app, {required bool sentQr}) async {
    if (!mounted) return null;
    return showModalBottomSheet<_Answer>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      showDragHandle: false,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Did ${money(_value)} go through?', style: display(26)),
              const SizedBox(height: 8),
              Text("SplitSnap can't see inside ${app.name}, so just checking.",
                  style: const TextStyle(color: AppColors.muted, fontSize: 16)),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(context, _Answer.paid),
                child: const Text('Yes, paid'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context, _Answer.notPaid),
                child: const Text("No, it didn't"),
              ),
              if (sentQr)
                TextButton(
                  onPressed: () => Navigator.pop(context, _Answer.didNotOpen),
                  child: Text("${app.name} didn't open the QR"),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apps = ref.watch(upiAppsProvider).valueOrNull;
    final preferred = _package ?? ref.watch(settingsProvider).lastUpiApp;
    final app = apps == null || apps.isEmpty
        ? null
        : apps.firstWhere((a) => a.package == preferred,
            orElse: () =>
                apps.where((a) => a.takesQr).firstOrNull ?? apps.first);
    final past = [
      for (final p in ref.watch(paymentsProvider).valueOrNull ?? const <Payment>[])
        if (p.payeeVpa == widget.qr.payeeVpa && p.status == PaymentStatus.paid) p,
    ];
    final nickname = past.lastOrNull?.nickname;
    final locked = widget.qr.amount != null;
    final canSendQr =
        (app?.takesQr ?? false) && ref.watch(settingsProvider).sendQr;
    final sendQr = canSendQr && _value <= UpiQr.pictureLimit;
    final ready = _value > 0 && !_busy;

    return Scaffold(
      appBar: AppBar(leading: const CloseButton()),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  Row(
                    children: [
                      if (widget.frame != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.memory(widget.frame!,
                              width: 84, height: 84, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink()),
                        ),
                        const SizedBox(width: 16),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(nickname ?? widget.qr.shopName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: display(26)),
                            const SizedBox(height: 4),
                            Text(
                              past.isEmpty
                                  ? widget.qr.payeeVpa
                                  : past.length == 1
                                      ? "You've paid here once before"
                                      : "You've paid here ${past.length} times",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: AppColors.muted, fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  AmountField(
                    controller: _amount,
                    readOnly: locked,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (locked) const _Hint('The shop set this amount.'),
                  if (app != null && !sendQr)
                    _Hint(canSendQr
                        ? 'Over ${money(UpiQr.pictureLimit)}, UPI apps want a '
                            "live scan. You'll scan this QR again in "
                            '${app.name}.'
                        : "You'll scan this QR again in ${app.name}, because "
                            "it can't take it from here.")
                  else if (app != null && !widget.qr.opensWithAmount)
                    _Hint("This shop's QR is locked, so you'll type the amount "
                        'again in ${app.name}.'),
                  const SizedBox(height: 28),
                  if (apps != null && apps.isEmpty)
                    const _Hint(
                        'No UPI app found on this phone. Pay your usual way, then save it here.')
                  else if (apps != null)
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        spacing: 8,
                        children: [
                          for (final a in apps)
                            Pill(
                              label: a.name,
                              leading: a.icon == null
                                  ? null
                                  : Image.memory(a.icon!, width: 24, height: 24),
                              selected: a == app,
                              onTap: () => setState(() => _package = a.package),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (app != null)
                    FilledButton(
                      onPressed:
                          ready ? () => _pay(app, sendQr: sendQr) : null,
                      child: Text(!sendQr
                          ? 'Open ${app.name} to pay'
                          : _value > 0
                              ? 'Pay ${money(_value)} with ${app.name}'
                              : 'Pay with ${app.name}'),
                    ),
                  if (apps != null)
                    app == null
                        ? FilledButton(
                            onPressed: ready ? _saveOnly : null,
                            child: const Text('Save it'))
                        : TextButton(
                            onPressed: ready ? _saveOnly : null,
                            child: const Text('Already paid? Just save it')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(color: AppColors.muted, fontSize: 15, height: 1.4));
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/services/context_capture_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_launcher.dart';
import '../../core/upi/upi_qr.dart';
import '../../models/payment.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common.dart';
import '../snap/snap_screen.dart';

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

  Future<void> _pay(UpiApp app) async {
    setState(() => _busy = true);
    try {
      final payment = await _start();
      await ref.read(settingsProvider.notifier).setLastUpiApp(app.package);
      UpiOutcome outcome;
      try {
        outcome = await ref
            .read(upiLauncherProvider)
            .pay(widget.qr.payUri(_value), app.package);
      } on PlatformException {
        await ref.read(paymentsProvider.notifier).remove(payment);
        if (mounted) toast(context, "Couldn't open ${app.name}. Try another app.");
        return;
      }
      if (!mounted) return;
      final paid = outcome == UpiOutcome.success ||
          await _askIfPaid(app, failed: outcome == UpiOutcome.failed);
      if (paid) {
        await _finish(payment);
      } else {
        await ref.read(paymentsProvider.notifier).remove(payment);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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

  Future<bool> _askIfPaid(UpiApp app, {required bool failed}) async =>
      await showModalBottomSheet<bool>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        showDragHandle: false,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    failed
                        ? "${app.name} says it didn't go through"
                        : 'Did ${money(_value)} go through?',
                    style: display(26)),
                const SizedBox(height: 8),
                Text(
                  failed
                      ? 'If you paid some other way, SplitSnap can still save it.'
                      : "${app.name} didn't tell us, so just checking.",
                  style: const TextStyle(color: AppColors.muted, fontSize: 16),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(failed ? 'I paid another way' : 'Yes, paid'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(failed ? 'Go back' : "No, it didn't"),
                ),
              ],
            ),
          ),
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final apps = ref.watch(upiAppsProvider).valueOrNull;
    final preferred = _package ?? ref.watch(settingsProvider).lastUpiApp;
    final app = apps == null || apps.isEmpty
        ? null
        : apps.firstWhere((a) => a.package == preferred,
            orElse: () => apps.first);
    final past = [
      for (final p in ref.watch(paymentsProvider).valueOrNull ?? const <Payment>[])
        if (p.payeeVpa == widget.qr.payeeVpa && p.status == PaymentStatus.paid) p,
    ];
    final nickname = past.lastOrNull?.nickname;
    final locked = widget.qr.amount != null;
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text('₹', style: display(44, color: AppColors.muted)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _amount,
                          readOnly: locked,
                          autofocus: !locked,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                                RegExp(r'^\d{0,6}\.?\d{0,2}')),
                          ],
                          onChanged: (_) => setState(() {}),
                          style: display(64),
                          cursorColor: AppColors.ink,
                          decoration: InputDecoration(
                            hintText: '0',
                            hintStyle: display(64, color: AppColors.line),
                            filled: false,
                            contentPadding: EdgeInsets.zero,
                            border: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (locked)
                    const _Hint('The shop set this amount.')
                  else if (!widget.qr.opensWithAmount && app != null)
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
                      onPressed: ready ? () => _pay(app) : null,
                      child: Text(_value > 0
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

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../models/payment.dart';
import '../../providers/payments_provider.dart';
import '../snap/snap_screen.dart';
import 'amount_field.dart';

/// After paying inside the UPI app without scanning here: how much was it?
class AmountScreen extends ConsumerStatefulWidget {
  final Payment payment;
  const AmountScreen({super.key, required this.payment});

  @override
  ConsumerState<AmountScreen> createState() => _AmountScreenState();
}

class _AmountScreenState extends ConsumerState<AmountScreen> {
  final _amount = TextEditingController();
  bool _leaving = false;

  int get _id => widget.payment.id!;
  double get _value => double.tryParse(_amount.text) ?? 0;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(paymentsProvider.notifier).retryPlace(_id));
    // The bank's SMS may already have told us.
    WidgetsBinding.instance.addPostFrameCallback((_) => _snapIfPaid());
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _snapIfPaid() {
    if (_leaving || !mounted) return;
    final payment = ref.read(paymentsProvider.notifier).find(_id);
    if (payment?.status != PaymentStatus.paid) return;
    _leaving = true;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => SnapScreen(payment: payment!)),
    );
  }

  Future<void> _notPaid() async {
    _leaving = true;
    await ref.read(paymentsProvider.notifier).remove(widget.payment);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(paymentsProvider, (_, __) => _snapIfPaid());
    return Scaffold(
      appBar: AppBar(leading: const CloseButton()),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  Text('How much was it?', style: display(32)),
                  const SizedBox(height: 28),
                  AmountField(
                      controller: _amount, onChanged: (_) => setState(() {})),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: _value > 0
                        ? () => ref
                            .read(paymentsProvider.notifier)
                            .confirm(_id, amount: _value)
                        : null,
                    child: const Text('Save'),
                  ),
                  TextButton(
                      onPressed: _notPaid, child: const Text("I didn't pay")),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

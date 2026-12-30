import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/payments_provider.dart';
import '../pay/amount_screen.dart';

/// Asks about payments that were cut off halfway, e.g. because Android closed
/// SplitSnap while the UPI app was open.
class UnconfirmedCards extends ConsumerWidget {
  const UnconfirmedCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = ref.watch(unconfirmedProvider);
    if (waiting.isEmpty) return const SizedBox.shrink();
    final payment = waiting.last;
    final notifier = ref.read(paymentsProvider.notifier);
    return Material(
      color: AppColors.paper,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
                payment.amountUnknown
                    ? 'Did you pay for something?'
                    : 'Did this one go through?',
                style: display(20)),
            const SizedBox(height: 4),
            Text(
                payment.amountUnknown
                    ? 'You opened your UPI app at ${clock(payment.paidAt)}'
                    : '${money(payment.amount)} · ${payment.shopName} · ${clock(payment.paidAt)}',
                style: const TextStyle(color: AppColors.muted, fontSize: 15)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                  onPressed: () => payment.amountUnknown
                      ? Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) => AmountScreen(payment: payment)))
                      : notifier.confirm(payment.id!),
                  child: const Text('Yes, paid'),
                ),
                TextButton(
                  onPressed: () => notifier.remove(payment),
                  child: Text(payment.amountUnknown ? 'No' : "No, it didn't"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/payments_provider.dart';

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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Did this one go through?', style: display(20)),
            const SizedBox(height: 4),
            Text(
                '${money(payment.amount)} · ${payment.shopName} · ${clock(payment.paidAt)}',
                style: const TextStyle(color: AppColors.muted, fontSize: 15)),
            const SizedBox(height: 8),
            Row(
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                  onPressed: () => notifier.confirm(payment.id!),
                  child: const Text('Yes, paid'),
                ),
                const SizedBox(width: 4),
                TextButton(
                  onPressed: () => notifier.remove(payment),
                  child: const Text("No, it didn't"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

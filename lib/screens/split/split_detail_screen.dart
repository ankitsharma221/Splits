import 'package:flutter/material.dart' hide Split;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/share/whatsapp.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_note.dart';
import '../../models/day_story.dart';
import '../../models/payment.dart';
import '../../models/split_member.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/splits_provider.dart';
import '../../widgets/common.dart';
import 'bill_card_screen.dart';
import 'split_screen.dart';

/// Who owes what for one split, and who has paid.
class SplitDetailScreen extends ConsumerWidget {
  final int splitId;
  const SplitDetailScreen({super.key, required this.splitId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final split = (ref.watch(splitsProvider).valueOrNull ?? const [])
        .where((s) => s.id == splitId)
        .firstOrNull;
    if (split == null) return Scaffold(appBar: AppBar());
    final members = ref.watch(splitMembersProvider(splitId));
    final payments = [
      for (final p in ref.watch(paymentsProvider).valueOrNull ?? const <Payment>[])
        if (p.splitId == splitId) p,
    ];
    final left = members
        .where((m) => !m.isSettled)
        .fold(0.0, (sum, m) => sum + m.amountOwed);

    void push(Widget screen) => Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => screen));

    Future<void> delete() async {
      final sure = await confirmDelete(context,
          title: 'Delete this split?',
          body: 'Your payments and photos stay. Only who owes you is removed.');
      if (!sure) return;
      await ref.read(splitsProvider.notifier).remove(splitId);
      if (context.mounted) Navigator.pop(context);
    }

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
              tooltip: 'Edit',
              onPressed: () =>
                  push(SplitScreen(day: dayOf(split.createdAt), split: split)),
              icon: const Icon(Icons.edit_outlined)),
          IconButton(
              tooltip: 'Delete',
              onPressed: delete,
              icon: const Icon(Icons.delete_outline)),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                  color: dayColor(split.createdAt),
                  borderRadius: BorderRadius.circular(28)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(split.merchant,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(left > 0 ? '${money(left)} to come' : 'All paid back 🎉',
                      style: display(38)),
                  const SizedBox(height: 6),
                  Text('Bill was ${money(split.amount)}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final m in members)
              MemberRow(member: m, about: split.merchant),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => push(BillCardScreen(splitId: splitId)),
              icon: const Icon(Icons.send),
              label: const Text('Send the card again'),
            ),
            if (payments.isNotEmpty) ...[
              const SizedBox(height: 26),
              Text("What's in it", style: display(20)),
              const SizedBox(height: 6),
              for (final p in payments)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: 48,
                        child: p.photo != null
                            ? Photo(p.photo!, radius: 14)
                            : Center(
                                child: Text(p.tag?.emoji ?? '💸',
                                    style: const TextStyle(fontSize: 24))),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(p.title,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                      Text(money(p.amount),
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
            ] else if (split.note?.isNotEmpty ?? false) ...[
              const SizedBox(height: 20),
              Text(split.note!, style: const TextStyle(fontSize: 16)),
            ],
          ],
        ),
      ),
    );
  }
}

/// One person's share, with a paid switch and a WhatsApp nudge.
class MemberRow extends ConsumerWidget {
  final SplitMember member;

  /// What the money is for, used in the reminder.
  final String about;

  /// Shown instead of the name, for lists where the person is already known.
  final String? title;
  const MemberRow(
      {super.key, required this.member, required this.about, this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = whatsappNumber(member.phone);
    final paid = member.isSettled;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          if (title == null) ...[
            Avatar(Person(name: member.name, phone: member.phone)),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title ?? member.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w600)),
                Text(money(member.amountOwed),
                    style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 15,
                      decoration: paid ? TextDecoration.lineThrough : null,
                    )),
              ],
            ),
          ),
          if (!paid && number != null)
            IconButton(
              tooltip: 'Remind on WhatsApp',
              onPressed: () async {
                final vpa = ref.read(settingsProvider).myVpa;
                final sent = await openWhatsApp(
                  number,
                  [
                    'Hey ${member.name}! ${money(member.amountOwed)} for $about.',
                    if (vpa.isNotEmpty) 'My UPI: $vpa',
                  ].join(' '),
                );
                if (!sent && context.mounted) {
                  toast(context, "Couldn't open WhatsApp.");
                }
              },
              icon: const Icon(Icons.chat_outlined),
            ),
          const SizedBox(width: 4),
          Pill(
            label: paid ? 'Paid' : 'Mark paid',
            leading: paid ? const Icon(Icons.check, size: 18) : null,
            selected: paid,
            onTap: () => ref
                .read(splitsProvider.notifier)
                .setSettled([member], !paid),
          ),
        ],
      ),
    );
  }
}

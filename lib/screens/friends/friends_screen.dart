import 'package:flutter/material.dart' hide Split;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/split.dart';
import '../../providers/splits_provider.dart';
import '../../widgets/common.dart';
import '../shell/app_shell.dart';
import '../split/split_detail_screen.dart';

/// Who owes the user, added up across every split.
class FriendsScreen extends ConsumerWidget {
  const FriendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsProvider);
    final splits = ref.watch(splitsProvider).valueOrNull ?? const <Split>[];
    final total = ref.watch(totalOwedProvider);
    final accent = Theme.of(context).colorScheme.secondary;

    if (splits.isEmpty) {
      return EmptyNote(
        emoji: '🤝',
        title: 'No splits yet',
        body: 'Open a day you spent with friends and tap "Split this day". '
            'Who owes you shows up here.',
        action: FilledButton(
          onPressed: () =>
              ref.read(shellTabProvider.notifier).state = ShellTab.day,
          child: const Text('Open my day'),
        ),
      );
    }
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.dark,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: accent, borderRadius: BorderRadius.circular(32)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(total > 0 ? money(total) : "You're all square",
                      style: display(total > 0 ? 52 : 36)),
                  const SizedBox(height: 6),
                  Text(total > 0 ? 'is coming back to you' : 'Nobody owes you anything',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            for (final f in friends) _FriendRow(f),
            const SizedBox(height: 22),
            Text('Splits', style: display(22)),
            const SizedBox(height: 6),
            for (final s in splits) _SplitRow(s),
          ],
        ),
      ),
    );
  }
}

class _FriendRow extends StatelessWidget {
  final Friend friend;
  const _FriendRow(this.friend);

  @override
  Widget build(BuildContext context) {
    final owes = friend.owes;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      onTap: () => showSheet<void>(context, _FriendSheet(friend.person.key)),
      leading: Avatar(friend.person, size: 50),
      title: Text(friend.person.name,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      trailing: owes > 0
          ? Text(money(owes), style: display(22))
          : const Text('All paid',
              style: TextStyle(color: AppColors.muted, fontSize: 15)),
    );
  }
}

class _FriendSheet extends ConsumerWidget {
  final String personKey;
  const _FriendSheet(this.personKey);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friend = ref
        .watch(friendsProvider)
        .where((f) => f.person.key == personKey)
        .firstOrNull;
    if (friend == null) return const SizedBox.shrink();
    final titles = {
      for (final s in ref.watch(splitsProvider).valueOrNull ?? const <Split>[])
        s.id: s.merchant,
    };
    final open = friend.shares.where((s) => !s.isSettled).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(friend.person, size: 56),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(friend.person.name, style: display(26)),
                    Text(
                        friend.owes > 0
                            ? 'owes you ${money(friend.owes)}'
                            : 'has paid you back',
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 16)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          for (final share in friend.shares.reversed)
            MemberRow(
              member: share,
              about: titles[share.splitId] ?? 'our split',
              title: titles[share.splitId] ?? 'Split',
            ),
          if (open.length > 1) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () =>
                  ref.read(splitsProvider.notifier).setSettled(open, true),
              child: Text('Got all ${money(friend.owes)}'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SplitRow extends StatelessWidget {
  final Split split;
  const _SplitRow(this.split);

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 2),
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => SplitDetailScreen(splitId: split.id!))),
        leading: Container(
          width: 14,
          height: 44,
          decoration: BoxDecoration(
              color: dayColor(split.createdAt),
              borderRadius: BorderRadius.circular(7)),
        ),
        title: Text(split.merchant,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        subtitle: Text(split.isSettled ? 'All paid back' : 'Waiting'),
        trailing: Text(money(split.amount),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );
}

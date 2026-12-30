import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/month_story.dart';
import '../../models/payment.dart';
import '../../providers/days_provider.dart';
import '../../providers/payments_provider.dart';
import '../../widgets/common.dart';
import '../shell/app_shell.dart';

/// How much a month cost, and what it went on.
class MonthScreen extends ConsumerStatefulWidget {
  /// Any day in the month to start on.
  final DateTime day;
  const MonthScreen({super.key, required this.day});

  @override
  ConsumerState<MonthScreen> createState() => _MonthScreenState();
}

class _MonthScreenState extends ConsumerState<MonthScreen> {
  late DateTime _month = monthOf(widget.day);

  void _move(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  void _openDay(DateTime day) {
    ref.read(selectedDayProvider.notifier).state = day;
    ref.read(shellTabProvider.notifier).state = ShellTab.day;
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.read(nowProvider)();
    final all = ref.watch(paymentsProvider).valueOrNull ?? const <Payment>[];
    final story = ref.watch(monthStoryProvider(_month));
    final hasEarlier = all.any((p) => p.paidAt.isBefore(_month));
    final hasLater = _month.isBefore(monthOf(now));
    final accent = Theme.of(context).colorScheme.secondary;

    return AnnotatedRegion(
      value: darkBarIcons,
      child: Scaffold(
        body: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: accent,
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const BackButton(color: AppColors.ink),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Month before',
                            color: AppColors.ink,
                            onPressed: hasEarlier ? () => _move(-1) : null,
                            icon: const Icon(Icons.chevron_left),
                          ),
                          IconButton(
                            tooltip: 'Month after',
                            color: AppColors.ink,
                            onPressed: hasLater ? () => _move(1) : null,
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(monthName(_month, now: now),
                                style: display(24)),
                            const SizedBox(height: 6),
                            FittedBox(
                              child: Text(money(story.total),
                                  style: display(56)),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              [
                                '${story.payments.length} payment'
                                    '${story.payments.length == 1 ? '' : 's'}',
                                if (!hasLater) 'so far',
                              ].join(' '),
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: story.isEmpty
                  ? const EmptyNote(
                      emoji: '🍃',
                      title: 'Nothing spent',
                      body: 'Payments you save in this month add up here.',
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                      children: [
                        if (story.friendsPart > 0) ...[
                          _Line('Your part', money(story.myPart), strong: true),
                          _Line("Friends' part", money(story.friendsPart)),
                          const SizedBox(height: 28),
                        ],
                        Text('What it went on', style: display(22)),
                        const SizedBox(height: 16),
                        for (final (tag, sum) in story.byTag)
                          _TagBar(
                            tag: tag,
                            sum: sum,
                            share: sum / story.byTag.first.$2,
                            color: accent,
                          ),
                        const SizedBox(height: 20),
                        Text('Biggest days', style: display(22)),
                        const SizedBox(height: 4),
                        for (final (day, sum) in story.byDay.take(3))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            onTap: () => _openDay(day),
                            leading: Container(
                              width: 14,
                              height: 40,
                              decoration: BoxDecoration(
                                color: dayColor(day),
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                            minLeadingWidth: 14,
                            title: Text(
                                '${weekday(day)}, ${shortDate(day, now: now)}',
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600)),
                            trailing: Text(money(sum),
                                style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String amount;
  final bool strong;
  const _Line(this.label, this.amount, {this.strong = false});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 17,
      fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
      color: strong ? AppColors.ink : AppColors.muted,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(amount, style: style),
        ],
      ),
    );
  }
}

/// One tag's money. The longest bar is the tag that cost most.
class _TagBar extends StatelessWidget {
  final PaymentTag? tag;
  final double sum;
  final double share;
  final Color color;
  const _TagBar({
    required this.tag,
    required this.sum,
    required this.share,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ExcludeSemantics(
                    child: Text(tag?.emoji ?? '💸',
                        style: const TextStyle(fontSize: 20)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(tag?.label ?? 'No tag',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w600)),
                  ),
                  Text(money(sum),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 8),
              FractionallySizedBox(
                widthFactor: share.clamp(0.02, 1),
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius:
                        const BorderRadius.horizontal(right: Radius.circular(4)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

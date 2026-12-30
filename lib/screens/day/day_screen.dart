import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_note.dart';
import '../../models/day_story.dart';
import '../../models/payment.dart';
import '../../providers/days_provider.dart';
import '../../providers/payments_provider.dart';
import '../../widgets/common.dart';
import '../month/month_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import '../shell/app_shell.dart';
import '../split/split_detail_screen.dart';
import '../split/split_screen.dart';
import 'payment_sheet.dart';
import 'recap_sheet.dart';
import 'unconfirmed_card.dart';

/// One page per day, told in the order it happened. Swipe right for the past.
class DayScreen extends ConsumerStatefulWidget {
  const DayScreen({super.key});

  @override
  ConsumerState<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends ConsumerState<DayScreen> {
  late final DateTime _today = dayOf(ref.read(nowProvider)());
  late final _pages =
      PageController(initialPage: _pageOf(ref.read(selectedDayProvider)));

  // Counted in UTC, where every day is 24 hours long.
  int _pageOf(DateTime day) =>
      DateTime.utc(_today.year, _today.month, _today.day)
          .difference(DateTime.utc(day.year, day.month, day.day))
          .inDays
          .clamp(0, 36500);

  DateTime _dayAt(int page) =>
      DateTime(_today.year, _today.month, _today.day - page);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(selectedDayProvider, (_, day) {
      final page = _pageOf(day);
      if (_pages.hasClients && _pages.page?.round() != page) {
        _pages.jumpToPage(page);
      }
    });
    return PageView.builder(
      controller: _pages,
      reverse: true,
      onPageChanged: (page) =>
          ref.read(selectedDayProvider.notifier).state = _dayAt(page),
      itemBuilder: (_, page) => _DayPage(day: _dayAt(page), today: _today),
    );
  }
}

class _DayPage extends ConsumerWidget {
  final DateTime day;
  final DateTime today;
  const _DayPage({required this.day, required this.today});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final story = ref.watch(dayStoryProvider(day));
    final note = ref.watch(dayNoteProvider(day));
    return story.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => EmptyNote(
        emoji: '😵',
        title: "Couldn't open this day",
        body:
            'Your data is still on the phone. Close the app and open it again.',
        action: OutlinedButton(
            onPressed: () => ref.invalidate(paymentsProvider),
            child: const Text('Try again')),
      ),
      data: (story) {
        final unsplit = story.payments.any((p) => p.splitId == null);
        final asking =
            day == today && ref.watch(unconfirmedProvider).isNotEmpty;
        return Column(
          children: [
            _Header(story: story, note: note, today: today),
            Expanded(
              child: story.isEmpty && note.isEmpty && !asking
                  ? _EmptyDay(day: day, today: today)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                      children: [
                        if (asking)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 16),
                            child: UnconfirmedCards(),
                          ),
                        _DayLine(note: note, isToday: day == today),
                        const SizedBox(height: 20),
                        for (final (i, p) in story.payments.indexed)
                          _Moment(p,
                              color: dayColor(day),
                              isLast: i == story.payments.length - 1),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () =>
                                showPaymentSheet(context, day: day),
                            icon: const Icon(Icons.add),
                            label: const Text('Add something you missed'),
                          ),
                        ),
                      ],
                    ),
            ),
            if (unsplit)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style:
                        FilledButton.styleFrom(backgroundColor: dayColor(day)),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => SplitScreen(day: day)),
                    ),
                    child: const Text('Split this day'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Header extends ConsumerWidget {
  final DayStory story;
  final DayNote note;
  final DateTime today;
  const _Header({required this.story, required this.note, required this.today});

  Future<void> _pickDay(BuildContext context, WidgetRef ref) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: story.day,
      firstDate: DateTime(2020),
      lastDate: today,
    );
    if (picked != null) {
      ref.read(selectedDayProvider.notifier).state = dayOf(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = story.mainPlace;
    final count = story.payments.length;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dayColor(story.day),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 12, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () => _pickDay(context, ref),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.expand_more),
                        label: Text(shortDate(story.day, now: today)),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Your month',
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => MonthScreen(day: story.day))),
                    icon: const Icon(Icons.bar_chart, color: AppColors.ink),
                  ),
                  IconButton(
                    tooltip: 'Search your days',
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => const SearchScreen())),
                    icon: const Icon(Icons.search, color: AppColors.ink),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen())),
                    icon: const Icon(Icons.settings_outlined,
                        color: AppColors.ink),
                  ),
                ],
              ),
              Text(dayName(story.day, now: today), style: display(46)),
              const SizedBox(height: 8),
              Text(
                [
                  if (count > 0) money(story.total),
                  if (count > 0) '$count payment${count == 1 ? '' : 's'}',
                  if (place != null) place,
                ].join(' · ').ifEmpty('Nothing saved'),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// The user's own line about the day, which is what brings it back later.
class _DayLine extends StatelessWidget {
  final DayNote note;
  final bool isToday;
  const _DayLine({required this.note, required this.isToday});

  @override
  Widget build(BuildContext context) {
    void open() => showRecapSheet(context, note.day);
    if (note.isEmpty) {
      return OutlinedButton.icon(
        onPressed: open,
        icon: const Icon(Icons.mic_none),
        label: Text(isToday ? "How's today going?" : 'What was this day?'),
      );
    }
    return InkWell(
      onTap: open,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (note.note.isNotEmpty) Text(note.note, style: display(24)),
          if (note.people.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  for (final p in note.people.take(5))
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Avatar(p, size: 30),
                    ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('with ${_names(note.people)}',
                        style: const TextStyle(
                            fontSize: 16, color: AppColors.muted)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _names(List<Person> people) {
    final names = [for (final p in people) p.name];
    if (names.length == 1) return names.single;
    return '${names.take(names.length - 1).join(', ')} and ${names.last}';
  }
}

/// One payment on the day's thread.
class _Moment extends StatelessWidget {
  final Payment payment;
  final Color color;
  final bool isLast;
  const _Moment(this.payment, {required this.color, required this.isLast});

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          if (!isLast)
            Positioned(
              left: 6,
              top: 14,
              bottom: 0,
              child: Container(width: 3, color: color),
            ),
          Positioned(
            left: 0,
            top: 3,
            child: Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.ink, width: 2.5),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 30, bottom: 22),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => showPaymentSheet(context, payment: payment),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(clock(payment.paidAt),
                      style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  // The user's own photo is the memory, so it gets the space.
                  // The automatic counter shot is only a clue.
                  if (payment.itemPhoto != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: Photo(payment.itemPhoto!,
                            radius: 24, label: payment.title),
                      ),
                    ),
                  Row(
                    children: [
                      if (payment.itemPhoto == null) ...[
                        SizedBox.square(
                          dimension: 58,
                          child: payment.shopPhoto != null
                              ? Photo(payment.shopPhoto!, radius: 16)
                              : DecoratedBox(
                                  decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.35),
                                      borderRadius: BorderRadius.circular(16)),
                                  child: Center(
                                    child: Text(payment.tag?.emoji ?? '💸',
                                        style: const TextStyle(fontSize: 26)),
                                  ),
                                ),
                        ),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: display(20)),
                            if (_subtitle.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(_subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: AppColors.muted, fontSize: 14)),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(money(payment.amount), style: display(20)),
                    ],
                  ),
                  if (payment.needsMemory)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('What was this? Tap to add it.',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.underline)),
                    ),
                  if (payment.splitId != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                            padding: const EdgeInsets.only(right: 12)),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) =>
                                  SplitDetailScreen(splitId: payment.splitId!)),
                        ),
                        icon: const Icon(Icons.call_split, size: 18),
                        label: const Text('Split'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );

  String get _title => payment.tag != null && payment.itemPhoto != null
      ? '${payment.tag!.emoji} ${payment.title}'
      : payment.title;

  String get _subtitle => [
        if (payment.title != payment.shopName && payment.hasShop)
          payment.shopName,
        if (payment.source == PaymentSource.sms) 'from SMS',
      ].join(' · ');
}

class _EmptyDay extends ConsumerWidget {
  final DateTime day;
  final DateTime today;
  const _EmptyDay({required this.day, required this.today});

  @override
  Widget build(BuildContext context, WidgetRef ref) => day == today
      ? EmptyNote(
          emoji: '🌱',
          title: 'Nothing yet today',
          body: 'Pay from here next time. '
              'Your day builds itself.',
          action: FilledButton(
            onPressed: () =>
                ref.read(shellTabProvider.notifier).state = ShellTab.pay,
            child: const Text('Pay now'),
          ),
        )
      : EmptyNote(
          emoji: '🫥',
          title: 'No payments this day',
          body: 'Remember something? Add it now.',
          action: OutlinedButton(
            onPressed: () => showPaymentSheet(context, day: day),
            child: const Text('Add a payment'),
          ),
        );
}

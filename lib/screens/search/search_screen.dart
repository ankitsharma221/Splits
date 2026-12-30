import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_story.dart';
import '../../providers/days_provider.dart';
import '../../providers/payments_provider.dart';
import '../../widgets/common.dart';
import '../shell/app_shell.dart';

/// Find a day by whatever you still remember about it.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String _query = '';

  void _open(DateTime day) {
    ref.read(selectedDayProvider.notifier).state = day;
    ref.read(shellTabProvider.notifier).state = ShellTab.day;
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final payments = ref.watch(paymentsProvider).valueOrNull ?? const [];
    final notes = ref.watch(dayNotesProvider).valueOrNull ?? const {};
    final results = searchDays(_query, payments, notes);
    final now = ref.read(nowProvider)();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            autofocus: true,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 17),
            onChanged: (q) => setState(() => _query = q),
            decoration: const InputDecoration(
              hintText: 'momos, Aman, Sarojini…',
              isDense: true,
            ),
          ),
        ),
      ),
      body: _query.trim().isEmpty
          ? const EmptyNote(
              emoji: '🔎',
              title: 'What do you remember?',
              body: 'A thing, a shop, a place, a friend or an amount. '
                  'Try two together, like "Aman momos".',
            )
          : results.isEmpty
              ? EmptyNote(
                  emoji: '🤷',
                  title: 'No day matches "${_query.trim()}"',
                  body: 'Try one word, or something else from that day.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: results.length,
                  itemBuilder: (_, i) =>
                      _DayResult(results[i], now: now, onOpen: _open),
                ),
    );
  }
}

class _DayResult extends ConsumerWidget {
  final DayMatch match;
  final DateTime now;
  final ValueChanged<DateTime> onOpen;
  const _DayResult(this.match, {required this.now, required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final story = ref.watch(dayStoryProvider(match.day)).valueOrNull ??
        DayStory.from(match.day, const []);
    final note = ref.watch(dayNoteProvider(match.day));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.mist,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onOpen(match.day),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: dayColor(match.day),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Text(
                    '${weekday(match.day)}, ${shortDate(match.day, now: now)}',
                    style: display(20)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (note.note.isNotEmpty)
                      Text(note.note,
                          style: const TextStyle(fontSize: 16, height: 1.35)),
                    if (note.people.isNotEmpty)
                      Text('with ${note.people.map((p) => p.name).join(', ')}',
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 15)),
                    if (story.mainPlace != null)
                      Text(story.mainPlace!,
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 15)),
                    for (final p in match.payments.take(4))
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            SizedBox.square(
                              dimension: 44,
                              child: p.photo != null
                                  ? Photo(p.photo!, radius: 12)
                                  : Center(
                                      child: Text(p.tag?.emoji ?? '💸',
                                          style:
                                              const TextStyle(fontSize: 24))),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(p.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                            ),
                            Text(money(p.amount),
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

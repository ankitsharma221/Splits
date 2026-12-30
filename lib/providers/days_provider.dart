import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/database/app_database.dart';
import '../models/day_note.dart';
import '../models/day_story.dart';
import '../models/month_story.dart';
import '../models/payment.dart';
import 'payments_provider.dart';
import 'splits_provider.dart';

/// The day on screen in My Day.
final selectedDayProvider =
    StateProvider<DateTime>((ref) => dayOf(ref.read(nowProvider)()));

final dayNotesProvider =
    AsyncNotifierProvider<DayNotesNotifier, Map<DateTime, DayNote>>(
        DayNotesNotifier.new);

class DayNotesNotifier extends AsyncNotifier<Map<DateTime, DayNote>> {
  @override
  Future<Map<DateTime, DayNote>> build() async => {
        for (final n in await AppDatabase.instance.getAllDayNotes()) n.day: n,
      };

  Future<void> save(DayNote note) async {
    await AppDatabase.instance.saveDayNote(note);
    state = AsyncData(await build());
  }
}

final dayNoteProvider = Provider.family<DayNote, DateTime>((ref, day) =>
    ref.watch(dayNotesProvider).valueOrNull?[day] ?? DayNote(day: day));

/// One month's money. The key must come from [monthOf].
final monthStoryProvider = Provider.family<MonthStory, DateTime>(
    (ref, month) => MonthStory.from(
          month,
          ref.watch(paymentsProvider).valueOrNull ?? const [],
          ref.watch(membersProvider).valueOrNull ?? const [],
        ));

/// People to offer when asking "who were you with?", likeliest first: those
/// from earlier days at the same place, then whoever comes up most often.
final suggestedPeopleProvider =
    Provider.family<List<Person>, DateTime>((ref, day) {
  final payments = ref.watch(paymentsProvider).valueOrNull ?? const <Payment>[];
  final notes = ref.watch(dayNotesProvider).valueOrNull ?? const {};
  final members = ref.watch(membersProvider).valueOrNull ?? const [];
  return suggestPeople(
    place: DayStory.from(day, payments).mainPlace,
    notes: notes.values.where((n) => n.day != day),
    placeOf: (d) => DayStory.from(d, payments).mainPlace,
    others: [
      for (final m in members)
        if (!m.isGroup) Person(name: m.name, phone: m.phone),
    ],
  );
});

List<Person> suggestPeople({
  required String? place,
  required Iterable<DayNote> notes,
  required String? Function(DateTime day) placeOf,
  required Iterable<Person> others,
}) {
  final scores = <Person, int>{};
  void add(Person p, int points) => scores[p] = (scores[p] ?? 0) + points;
  for (final note in notes) {
    final samePlace = place != null && placeOf(note.day) == place;
    for (final p in note.people) {
      add(p, samePlace ? 100 : 1);
    }
  }
  for (final p in others) {
    add(p, 1);
  }
  final people = scores.keys.toList()
    ..sort((a, b) {
      final byScore = scores[b]!.compareTo(scores[a]!);
      return byScore != 0 ? byScore : a.name.compareTo(b.name);
    });
  return people;
}

/// A day that matched a search, and the payments that made it match. No
/// payments means the day's own line or people matched.
class DayMatch {
  final DateTime day;
  final List<Payment> payments;
  const DayMatch(this.day, this.payments);
}

/// Finds days the way people remember them: by thing, shop, place or person.
/// Every word has to match somewhere in the same day.
List<DayMatch> searchDays(
    String query, List<Payment> payments, Map<DateTime, DayNote> notes) {
  final words =
      query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return const [];

  final byDay = <DateTime, List<Payment>>{};
  for (final p in payments) {
    if (p.status == PaymentStatus.paid) (byDay[dayOf(p.paidAt)] ??= []).add(p);
  }
  String textOf(Payment p) => [
        p.item, p.nickname, p.payeeName, p.tag?.label, p.locationName,
        p.amount.toStringAsFixed(0),
      ].nonNulls.join(' ').toLowerCase();

  final results = <DayMatch>[];
  final days = {...byDay.keys, ...notes.keys}.toList()
    ..sort((a, b) => b.compareTo(a));
  for (final day in days) {
    final note = notes[day];
    final dayText =
        [note?.note, ...?note?.people.map((p) => p.name)].nonNulls.join(' ').toLowerCase();
    final mine = byDay[day] ?? const <Payment>[];
    final matches = words.every((w) =>
        dayText.contains(w) || mine.any((p) => textOf(p).contains(w)));
    if (!matches) continue;
    results.add(DayMatch(day, [
      for (final p in mine)
        if (words.any((w) => textOf(p).contains(w))) p,
    ]));
  }
  return results;
}

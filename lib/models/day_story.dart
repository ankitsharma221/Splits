import 'payment.dart';

/// Midnight of [d]'s calendar day; used as the key for a day.
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Everything the user paid for on one day, in the order it happened.
class DayStory {
  final DateTime day;
  final List<Payment> payments;

  const DayStory._(this.day, this.payments);

  factory DayStory.from(DateTime day, Iterable<Payment> all) {
    final key = dayOf(day);
    final mine = all
        .where((p) =>
            p.status == PaymentStatus.paid && dayOf(p.paidAt) == key)
        .toList()
      ..sort((a, b) => a.paidAt.compareTo(b.paidAt));
    return DayStory._(key, mine);
  }

  bool get isEmpty => payments.isEmpty;

  double get total => payments.fold(0, (sum, p) => sum + p.amount);

  /// The place most of the day's payments happened at, if any is known.
  /// Ties go to whichever place was visited first.
  String? get mainPlace {
    final counts = <String, int>{};
    for (final p in payments) {
      final place = p.locationName;
      if (place == null || place.isEmpty) continue;
      counts[place] = (counts[place] ?? 0) + 1;
    }
    String? best;
    for (final e in counts.entries) {
      if (best == null || e.value > counts[best]!) best = e.key;
    }
    return best;
  }
}

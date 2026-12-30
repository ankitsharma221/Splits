import 'dart:math';
import 'day_story.dart';
import 'payment.dart';
import 'split_member.dart';

/// The first day of [d]'s month; used as the key for a month.
DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

/// Where one month's money went.
class MonthStory {
  final DateTime month;
  final List<Payment> payments;

  /// What friends pay back for splits from this month, settled or not.
  final double friendsPart;

  const MonthStory._(this.month, this.payments, this.friendsPart);

  factory MonthStory.from(
      DateTime month, Iterable<Payment> all, Iterable<SplitMember> members) {
    final key = monthOf(month);
    final mine = [
      for (final p in all)
        if (p.status == PaymentStatus.paid && monthOf(p.paidAt) == key) p,
    ];
    final splits = {for (final p in mine) p.splitId}..remove(null);
    final owed = members
        .where((m) => splits.contains(m.splitId))
        .fold(0.0, (sum, m) => sum + m.amountOwed);
    // A payment may have been made smaller after it was split.
    return MonthStory._(key, mine, min(owed, _sum(mine)));
  }

  bool get isEmpty => payments.isEmpty;

  double get total => _sum(payments);

  double get myPart => total - friendsPart;

  /// Money per tag, most first. Null stands for payments without a tag.
  List<(PaymentTag?, double)> get byTag => _ranked((p) => p.tag);

  /// Money per day, most first.
  List<(DateTime, double)> get byDay => _ranked((p) => dayOf(p.paidAt));

  List<(K, double)> _ranked<K>(K Function(Payment) keyOf) {
    final sums = <K, double>{};
    for (final p in payments) {
      sums.update(keyOf(p), (sum) => sum + p.amount, ifAbsent: () => p.amount);
    }
    return [for (final e in sums.entries) (e.key, e.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }

  static double _sum(List<Payment> payments) =>
      payments.fold(0, (sum, p) => sum + p.amount);
}

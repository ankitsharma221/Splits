import '../models/day_note.dart';
import '../models/split_member.dart';

/// How a total is shared between the user and the people they were with.
class SplitPlan {
  final double total;

  /// Everyone, including the user.
  final int people;
  final List<Person> named;

  /// Shares the user typed in, for people who don't owe an equal part.
  final Map<Person, double> custom;

  const SplitPlan({
    required this.total,
    required this.people,
    this.named = const [],
    this.custom = const {},
  });

  /// People who were counted but not named.
  int get unnamed => people - 1 - named.length;

  /// What each person without a custom share pays. Whole rupees, so it's easy
  /// to pay back.
  double get equalShare {
    final fixed = named.fold(0.0, (sum, p) => sum + (custom[p] ?? 0));
    final sharing = people - named.where(custom.containsKey).length;
    final rest = total - fixed;
    if (rest <= 0) return 0;
    return sharing <= 1 ? rest : (rest / sharing).roundToDouble();
  }

  double shareOf(Person p) => custom[p] ?? equalShare;

  double get owedToMe =>
      named.fold(0.0, (sum, p) => sum + shareOf(p)) + unnamed * equalShare;

  /// The user covers whatever is left, including odd rupees from rounding.
  double get myShare => total - owedToMe;

  bool get isValid => total > 0 && people > 1 && unnamed >= 0 && myShare > -0.5;

  List<SplitMember> get members => [
        for (final p in named)
          SplitMember(
              splitId: 0, name: p.name, phone: p.phone, amountOwed: shareOf(p)),
        if (unnamed > 0)
          SplitMember(
              splitId: 0,
              name: SplitMember.groupName(unnamed),
              amountOwed: unnamed * equalShare),
      ];
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/database/app_database.dart';
import '../models/day_note.dart';
import '../models/split.dart';
import '../models/split_member.dart';
import 'payments_provider.dart';

/// Every split, newest first.
final splitsProvider =
    AsyncNotifierProvider<SplitsNotifier, List<Split>>(SplitsNotifier.new);

/// Everyone's share in every split.
final membersProvider = FutureProvider<List<SplitMember>>((ref) {
  ref.watch(splitsProvider);
  return AppDatabase.instance.getAllMembers();
});

final splitMembersProvider = Provider.family<List<SplitMember>, int>(
    (ref, splitId) => [
          for (final m in ref.watch(membersProvider).valueOrNull ?? const [])
            if (m.splitId == splitId) m,
        ]);

/// Money between the user and one friend, across all their splits.
class Friend {
  final Person person;
  final List<SplitMember> shares;
  const Friend(this.person, this.shares);

  double get owes =>
      shares.where((s) => !s.isSettled).fold(0, (sum, s) => sum + s.amountOwed);
}

/// Friends who owe the most come first. Unnamed groups ("3 friends") can't be
/// tracked as people, so they only show up inside their split.
final friendsProvider = Provider<List<Friend>>((ref) =>
    groupFriends(ref.watch(membersProvider).valueOrNull ?? const []));

List<Friend> groupFriends(List<SplitMember> members) {
  final shares = <Person, List<SplitMember>>{};
  for (final m in members) {
    if (m.isGroup) continue;
    (shares[Person(name: m.name, phone: m.phone)] ??= []).add(m);
  }
  return [for (final e in shares.entries) Friend(e.key, e.value)]
    ..sort((a, b) => b.owes.compareTo(a.owes));
}

final totalOwedProvider = Provider<double>((ref) => [
      for (final m in ref.watch(membersProvider).valueOrNull ?? const [])
        if (!m.isSettled) m.amountOwed,
    ].fold(0, (sum, v) => sum + v));

class SplitsNotifier extends AsyncNotifier<List<Split>> {
  static final _db = AppDatabase.instance;

  @override
  Future<List<Split>> build() => _db.getAllSplits();

  Future<void> refresh() async =>
      state = await AsyncValue.guard(_db.getAllSplits);

  Future<int> save(
      Split split, List<SplitMember> members, List<int> paymentIds) async {
    final id = await _db.saveSplit(split, members, paymentIds);
    await refresh();
    ref.invalidate(paymentsProvider);
    return id;
  }

  Future<void> setSettled(Iterable<SplitMember> members, bool settled) async {
    await _db.setMembersSettled([for (final m in members) m.id!], settled);
    await refresh();
  }

  Future<void> remove(int id) async {
    await _db.deleteSplit(id);
    await refresh();
    ref.invalidate(paymentsProvider);
  }
}

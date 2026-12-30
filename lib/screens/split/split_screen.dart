import 'package:flutter/material.dart' hide Split;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/format.dart';
import '../../core/split_math.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_note.dart';
import '../../models/day_story.dart';
import '../../models/payment.dart';
import '../../models/split.dart';
import '../../providers/days_provider.dart';
import '../../providers/payments_provider.dart';
import '../../providers/splits_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/people_picker.dart';
import 'bill_card_screen.dart';

/// Splits a whole day at once, or edits an earlier split.
class SplitScreen extends ConsumerStatefulWidget {
  final DateTime day;
  final Split? split;
  const SplitScreen({super.key, required this.day, this.split});

  @override
  ConsumerState<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends ConsumerState<SplitScreen> {
  late final DayStory _story = DayStory.from(
      widget.day, ref.read(paymentsProvider).valueOrNull ?? const []);

  /// Payments that can be in this split: not already part of another one.
  late final List<Payment> _choices = [
    for (final p in _story.payments)
      if (p.splitId == null || p.splitId == widget.split?.id) p,
  ];
  late final Set<int> _shared = {
    for (final p in _choices)
      if (widget.split == null || p.splitId == widget.split!.id) p.id!,
  };

  late List<Person> _named;
  late int _people;
  final _custom = <Person, double>{};
  bool _saving = false;

  /// Splits made before payments were tracked only have a total.
  bool get _hasOnlyTotal => widget.split != null && _shared.isEmpty;

  double get _total => _hasOnlyTotal
      ? widget.split!.amount
      : _choices
          .where((p) => _shared.contains(p.id))
          .fold(0, (sum, p) => sum + p.amount);

  SplitPlan get _plan => SplitPlan(
      total: _total, people: _people, named: _named, custom: _custom);

  @override
  void initState() {
    super.initState();
    if (widget.split case final split?) {
      final members = ref.read(splitMembersProvider(split.id!));
      _named = [
        for (final m in members)
          if (!m.isGroup) Person(name: m.name, phone: m.phone),
      ];
      _people = 1 + members.fold(0, (sum, m) => sum + m.headCount);
      final equal = SplitPlan(total: _total, people: _people).equalShare;
      for (final m in members) {
        if (!m.isGroup && m.amountOwed != equal) {
          _custom[Person(name: m.name, phone: m.phone)] = m.amountOwed;
        }
      }
    } else {
      _named = ref.read(dayNoteProvider(widget.day)).people;
      _people = _named.length + 1;
    }
    if (_people < 2) _people = 2;
  }

  void _setNamed(List<Person> named) => setState(() {
        // Naming someone who was already counted doesn't add a person.
        final unnamed = _plan.unnamed;
        final added = named.length - _named.length;
        _named = named;
        _custom.removeWhere((p, _) => !named.contains(p));
        if (added > unnamed) _people += added - (unnamed > 0 ? unnamed : 0);
        if (added < 0) _people += added;
        if (_people < 2) _people = 2;
      });

  Future<void> _editShare(Person person) async {
    final controller = TextEditingController(
        text: _plan.shareOf(person).toStringAsFixed(0));
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        title: Text("${person.name}'s share", style: display(22)),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d{0,6}\.?\d{0,2}')),
          ],
          decoration: const InputDecoration(prefixText: '₹ '),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, -1.0),
              child: const Text('Make equal')),
          TextButton(
              onPressed: () =>
                  Navigator.pop(context, double.tryParse(controller.text)),
              child: const Text('Set')),
        ],
      ),
    );
    if (value == null) return;
    setState(() => value < 0 ? _custom.remove(person) : _custom[person] = value);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final shared = [
      for (final p in _choices)
        if (_shared.contains(p.id)) p,
    ];
    final old = widget.split;
    final place = _story.mainPlace;
    final title = old?.merchant ??
        '${place ?? weekday(widget.day)}, ${shortDate(widget.day, now: ref.read(nowProvider)())}';
    final note = _hasOnlyTotal
        ? old!.note
        : [for (final p in shared) p.title].join(', ');

    // Someone who already paid their share stays paid if it didn't change.
    final before = old == null
        ? const <Person, dynamic>{}
        : {
            for (final m in ref.read(splitMembersProvider(old.id!)))
              Person(name: m.name, phone: m.phone): m,
          };
    final members = [
      for (final m in _plan.members)
        m.copyWith(
          isSettled: switch (before[Person(name: m.name, phone: m.phone)]) {
            null => false,
            final b => b.isSettled as bool && b.amountOwed == m.amountOwed,
          },
        ),
    ];
    final id = await ref.read(splitsProvider.notifier).save(
          Split(
            id: old?.id,
            amount: _total,
            merchant: title,
            note: note,
            locationName: old?.locationName ?? place,
            isComplete: true,
            isSettled: members.every((m) => m.isSettled),
            createdAt: old?.createdAt ??
                (shared.isEmpty ? widget.day : shared.last.paidAt),
          ),
          members,
          [for (final p in shared) p.id!],
        );
    if (!mounted) return;
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => BillCardScreen(splitId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = dayColor(widget.day);
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(title: Text(widget.split == null ? 'Split' : 'Edit split')),
      body: Column(
        children: [
          // Outside the list, so the result stays in view while ticking items.
          _Result(plan: plan, color: color),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                _Stepper(
                  label: 'People, including you',
                  value: _people,
                  min: _named.length + 1 < 2 ? 2 : _named.length + 1,
                  onChanged: (v) => setState(() => _people = v),
                ),
                const SizedBox(height: 22),
                const _Heading('Who were they?',
                    'Optional. With names, SplitSnap can track who paid you back.'),
                PeoplePicker(
                  suggestions: ref.watch(suggestedPeopleProvider(widget.day)),
                  selected: _named,
                  onChanged: _setNamed,
                ),
                if (_named.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final p in _named)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => _editShare(p),
                      leading: Avatar(p),
                      title: Text(p.name,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600)),
                      subtitle: _custom.containsKey(p)
                          ? const Text('Custom share')
                          : null,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(money(plan.shareOf(p)), style: display(20)),
                          const SizedBox(width: 6),
                          const Icon(Icons.edit_outlined,
                              size: 18, color: AppColors.muted),
                        ],
                      ),
                    ),
                ],
                if (!_hasOnlyTotal) ...[
                  const SizedBox(height: 24),
                  const _Heading("What's shared?", 'Untick anything only you used.'),
                  for (final p in _choices)
                    _Choice(
                      payment: p,
                      color: color,
                      checked: _shared.contains(p.id),
                      onChanged: (on) => setState(() =>
                          on ? _shared.add(p.id!) : _shared.remove(p.id)),
                    ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: color),
                  onPressed: plan.isValid && !_saving ? _save : null,
                  child: const Text('Save and make the card'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  final SplitPlan plan;
  final Color color;
  const _Result({required this.plan, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(28)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              child: Text(
                  plan.isValid
                      ? '${money(plan.equalShare)} each'
                      : money(plan.total),
                  style: display(44)),
            ),
            const SizedBox(height: 4),
            Text(
              !plan.isValid && plan.total > 0
                  ? 'Those shares add up to more than the bill.'
                  : '${money(plan.total)} between ${plan.people} people. '
                      'Your part is ${money(plan.myShare)}.',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
}

class _Heading extends StatelessWidget {
  final String title;
  final String body;
  const _Heading(this.title, this.body);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: display(20)),
            const SizedBox(height: 4),
            Text(body,
                style: const TextStyle(color: AppColors.muted, fontSize: 15)),
          ],
        ),
      );
}

class _Stepper extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(label, style: display(18))),
          const SizedBox(width: 12),
          IconButton.filledTonal(
            tooltip: 'One fewer',
            style: IconButton.styleFrom(
                backgroundColor: AppColors.mist, minimumSize: const Size(50, 50)),
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
              width: 52,
              child: Text('$value',
                  textAlign: TextAlign.center, style: display(28))),
          IconButton.filledTonal(
            tooltip: 'One more',
            style: IconButton.styleFrom(
                backgroundColor: AppColors.mist, minimumSize: const Size(50, 50)),
            onPressed: value < 30 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      );
}

class _Choice extends StatelessWidget {
  final Payment payment;
  final Color color;
  final bool checked;
  final ValueChanged<bool> onChanged;
  const _Choice({
    required this.payment,
    required this.color,
    required this.checked,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: checked,
        onChanged: (v) => onChanged(v ?? false),
        activeColor: AppColors.ink,
        checkboxShape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        secondary: SizedBox.square(
          dimension: 48,
          child: payment.photo != null
              ? Photo(payment.photo!, radius: 14)
              : DecoratedBox(
                  decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14)),
                  child: Center(
                      child: Text(payment.tag?.emoji ?? '💸',
                          style: const TextStyle(fontSize: 22))),
                ),
        ),
        title: Text(payment.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        subtitle: Text('${money(payment.amount)} · ${clock(payment.paidAt)}'),
      );
}

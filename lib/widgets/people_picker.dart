import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import '../core/theme/app_theme.dart';
import '../models/day_note.dart';
import 'common.dart';

/// Tap the people who were there. Known friends are offered first; anyone else
/// can be typed or picked from contacts.
class PeoplePicker extends StatefulWidget {
  final List<Person> suggestions;
  final List<Person> selected;
  final ValueChanged<List<Person>> onChanged;

  const PeoplePicker({
    super.key,
    required this.suggestions,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<PeoplePicker> {
  final _name = TextEditingController();
  bool _typing = false;

  /// Keeps pills where they are: tapping one must not move it under the
  /// user's finger.
  late final List<Person> _shown = [
    ...{...widget.selected, ...widget.suggestions.take(8)},
  ];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _toggle(Person p) => widget.onChanged(widget.selected.contains(p)
      ? [for (final s in widget.selected) if (s != p) s]
      : [...widget.selected, p]);

  void _add(Person p) {
    setState(() {
      if (!_shown.contains(p)) _shown.add(p);
      _typing = false;
      _name.clear();
    });
    if (!widget.selected.contains(p)) widget.onChanged([...widget.selected, p]);
  }

  void _addTyped() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _typing = false);
    } else {
      _add(Person(name: name));
    }
  }

  Future<void> _fromContacts() async {
    if (!await FlutterContacts.requestPermission(readonly: true)) {
      if (mounted) {
        toast(context, 'Allow contacts in phone settings, or type the name.');
      }
      return;
    }
    final contact = await FlutterContacts.openExternalPick();
    if (contact == null || !mounted) return;
    _add(Person(
      name: contact.displayName.isEmpty ? 'Friend' : contact.displayName,
      phone: contact.phones.firstOrNull?.number,
    ));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in _shown)
                Pill(
                  label: p.name,
                  selected: widget.selected.contains(p),
                  onTap: () => _toggle(p),
                ),
              if (!_typing)
                Pill(
                  label: 'Add name',
                  leading: const Icon(Icons.add, size: 18),
                  selected: false,
                  onTap: () => setState(() => _typing = true),
                ),
              if (!kIsWeb)
                Pill(
                  label: 'Contacts',
                  leading: const Icon(Icons.contacts_outlined, size: 18),
                  selected: false,
                  onTap: _fromContacts,
                ),
            ],
          ),
          if (_typing)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addTyped(),
                decoration: InputDecoration(
                  hintText: "Friend's name",
                  suffixIcon: IconButton(
                    tooltip: 'Add',
                    icon: const Icon(Icons.check, color: AppColors.ink),
                    onPressed: _addTyped,
                  ),
                ),
              ),
            ),
        ],
      );
}

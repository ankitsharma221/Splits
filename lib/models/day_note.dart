import 'package:intl/intl.dart';

/// Someone the user spends time or money with.
class Person {
  final String name;
  final String? phone;
  const Person({required this.name, this.phone});

  /// The last ten digits of the phone, or the name when there's no number.
  /// Two entries with the same key are the same person.
  String get key {
    final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    return digits.length >= 10
        ? digits.substring(digits.length - 10)
        : name.trim().toLowerCase();
  }

  @override
  bool operator ==(Object other) => other is Person && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// The user's own line about a day, and who they spent it with.
class DayNote {
  final DateTime day;
  final String note;
  final List<Person> people;

  const DayNote({required this.day, this.note = '', this.people = const []});

  String get key => DateFormat('yyyy-MM-dd').format(day);

  bool get isEmpty => note.isEmpty && people.isEmpty;
}

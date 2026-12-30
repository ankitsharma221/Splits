import 'package:intl/intl.dart';

final _whole = NumberFormat.decimalPattern('en_IN');
final _paise = NumberFormat('#,##,##0.00', 'en_IN');

/// "₹1,340", or "₹12.50" when there are paise.
String money(double amount) =>
    '₹${amount == amount.roundToDouble() ? _whole.format(amount) : _paise.format(amount)}';

String clock(DateTime t) => DateFormat('h:mm a').format(t).toLowerCase();

String weekday(DateTime d) => DateFormat('EEEE').format(d);

/// "28 Nov", with the year only when it isn't this year.
String shortDate(DateTime d, {required DateTime now}) =>
    DateFormat(d.year == now.year ? 'd MMM' : 'd MMM y').format(d);

/// "November", with the year only when it isn't this year.
String monthName(DateTime d, {required DateTime now}) =>
    DateFormat(d.year == now.year ? 'MMMM' : 'MMMM y').format(d);

/// "Today", "Yesterday", or the weekday.
String dayName(DateTime day, {required DateTime now}) {
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(day.year, day.month, day.day))
      .inHours;
  if (days == 0) return 'Today';
  if ((days / 24).round() == 1) return 'Yesterday';
  return weekday(day);
}

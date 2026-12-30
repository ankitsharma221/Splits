import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../models/day_story.dart';

/// The nights to remind on, from [now] onwards.
///
/// Tonight only counts if there's something to look back on. With SMS backup
/// on, payments may turn up that we haven't seen yet, so later nights are
/// booked as well.
List<DateTime> nightsToRemind({
  required DateTime now,
  required TimeOfDay time,
  required bool paidToday,
  required bool toldToday,
  required bool smsBackup,
}) {
  final today = dayOf(now);
  DateTime at(int daysAhead) => DateTime(
      today.year, today.month, today.day + daysAhead, time.hour, time.minute);
  return [
    if (!toldToday && (paidToday || smsBackup) && at(0).isAfter(now)) at(0),
    if (smsBackup)
      for (var i = 1; i < ReminderService.slots; i++) at(i),
  ];
}

/// One quiet notification a night. It never names an amount, a shop or a
/// person, because other people can see a phone's screen.
class ReminderService {
  ReminderService._();
  static final instance = ReminderService._();

  /// How many nights can be booked at once.
  static const slots = 7;
  static const _firstId = 100;

  final _plugin = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
  bool _ready = false;
  Future<void> _booking = Future.value();

  /// [onOpenDay] runs when the user taps a reminder while the app is alive.
  /// Returns the day to open if a reminder is what launched the app.
  Future<DateTime?> init(void Function(DateTime day) onOpenDay) async {
    if (kIsWeb) return null;
    await _plugin.initialize(
      const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification')),
      onDidReceiveNotificationResponse: (r) {
        final day = DateTime.tryParse(r.payload ?? '');
        if (day != null) onOpenDay(day);
      },
    );
    _ready = true;
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp != true) return null;
    return DateTime.tryParse(launch!.notificationResponse?.payload ?? '');
  }

  Future<bool> askPermission() async {
    if (!_ready) return false;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  /// Replaces every booked reminder with [nights]. Calls run one after the
  /// other, so an older one can't undo a newer one.
  Future<void> book(List<DateTime> nights) =>
      _booking = _booking.then((_) => _book(nights)).catchError((Object e) {
        debugPrint('Could not book the reminder: $e');
      });

  Future<void> _book(List<DateTime> nights) async {
    if (!_ready) return;
    for (var i = 0; i < slots; i++) {
      await _plugin.cancel(_firstId + i);
    }
    if (nights.isEmpty) return;
    // Android 11 and older may deliver an inexact alarm hours late, but allow
    // exact ones freely. Newer versions stay within about an hour, and we
    // don't ask for their special exact-alarm permission.
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    for (final (i, night) in nights.take(slots).indexed) {
      await _plugin.zonedSchedule(
        _firstId + i,
        'Your day is ready',
        'Add one line while you still remember it.',
        // A single moment is the same instant in any zone.
        tz.TZDateTime.from(night, tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'night',
            'Night reminder',
            channelDescription: 'One quiet reminder a day to save your memory',
            importance: Importance.low,
            priority: Priority.low,
          ),
        ),
        payload: DateFormat('yyyy-MM-dd').format(night),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }
}

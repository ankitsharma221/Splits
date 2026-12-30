import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loaded in `main` before the app starts.
final prefsProvider = Provider<SharedPreferences>(
    (_) => throw UnimplementedError('Override with the loaded preferences'));

final settingsProvider =
    NotifierProvider<SettingsNotifier, Settings>(SettingsNotifier.new);

class Settings {
  final bool onboarded;

  /// Printed on bill cards.
  final String myName;

  /// Where friends pay the user back.
  final String myVpa;
  final String? lastUpiApp;

  /// Start payments to registered businesses from a scan. Turned off once a
  /// UPI app blocks one, so the user isn't refused twice.
  final bool directPay;
  final bool reminderOn;
  final TimeOfDay reminderTime;
  final bool smsBackup;

  /// The newest SMS already looked at.
  final int lastSmsId;
  final DateTime? lastBackup;

  const Settings({
    required this.onboarded,
    required this.myName,
    required this.myVpa,
    required this.lastUpiApp,
    required this.directPay,
    required this.reminderOn,
    required this.reminderTime,
    required this.smsBackup,
    required this.lastSmsId,
    required this.lastBackup,
  });
}

class SettingsNotifier extends Notifier<Settings> {
  SharedPreferences get _prefs => ref.read(prefsProvider);

  @override
  Settings build() {
    final p = ref.watch(prefsProvider);
    final minutes = p.getInt('reminder_minutes') ?? 21 * 60 + 30;
    return Settings(
      onboarded: p.getBool('memory_onboarded') ?? false,
      myName: p.getString('my_name') ?? '',
      myVpa: p.getString('my_vpa') ?? '',
      lastUpiApp: p.getString('last_upi_app'),
      directPay: p.getBool('direct_pay') ?? true,
      reminderOn: p.getBool('reminder_on') ?? true,
      reminderTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      smsBackup: p.getBool('sms_backup') ?? false,
      lastSmsId: p.getInt('last_sms_id') ?? 0,
      lastBackup: DateTime.tryParse(p.getString('last_backup') ?? ''),
    );
  }

  Future<void> _save(Future<bool> write) async {
    await write;
    ref.invalidateSelf();
  }

  Future<void> finishOnboarding() =>
      _save(_prefs.setBool('memory_onboarded', true));
  Future<void> setMyName(String v) => _save(_prefs.setString('my_name', v));
  Future<void> setMyVpa(String v) => _save(_prefs.setString('my_vpa', v));
  Future<void> setLastUpiApp(String v) =>
      _save(_prefs.setString('last_upi_app', v));
  Future<void> setDirectPay(bool v) => _save(_prefs.setBool('direct_pay', v));
  Future<void> setReminderOn(bool v) => _save(_prefs.setBool('reminder_on', v));
  Future<void> setReminderTime(TimeOfDay t) =>
      _save(_prefs.setInt('reminder_minutes', t.hour * 60 + t.minute));
  Future<void> setSmsBackup(bool v) => _save(_prefs.setBool('sms_backup', v));
  Future<void> setLastSmsId(int v) => _save(_prefs.setInt('last_sms_id', v));
  Future<void> setLastBackup(DateTime v) =>
      _save(_prefs.setString('last_backup', v.toIso8601String()));
}

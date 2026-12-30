import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/photos/photo_store.dart';
import 'core/services/reminder_service.dart';
import 'core/theme/app_theme.dart';
import 'providers/payments_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  await PhotoStore.init();

  final container =
      ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  void openDay(DateTime day) =>
      container.read(openDayProvider.notifier).state = day;
  try {
    final launchedFor = await ReminderService.instance.init(openDay);
    if (launchedFor != null) openDay(launchedFor);
  } catch (_) {
    // Reminders are optional; never let them stop the app from opening.
  }

  runApp(UncontrolledProviderScope(
      container: container, child: const SplitSnapApp()));
}

class SplitSnapApp extends ConsumerWidget {
  const SplitSnapApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
        title: 'SplitSnap',
        debugShowCheckedModeBanner: false,
        // The app wears today's colour.
        theme: buildTheme(dayColor(ref.read(nowProvider)())),
        home: ref.watch(settingsProvider.select((s) => s.onboarded))
            ? const AppShell()
            : const OnboardingScreen(),
      );
}

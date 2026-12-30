import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/day_story.dart';
import '../../providers/days_provider.dart';
import '../../providers/payments_provider.dart';
import '../../providers/settings_provider.dart';
import '../day/day_screen.dart';
import '../day/recap_sheet.dart';
import '../friends/friends_screen.dart';
import '../pay/pay_screen.dart';

enum ShellTab { day, pay, friends }

/// The app opens on Pay, because that's what has to be quick.
final shellTabProvider = StateProvider<ShellTab>((_) => ShellTab.pay);

/// Set when the user taps the night reminder, so the day opens with its line
/// ready to fill in.
final openDayProvider = StateProvider<DateTime?>((_) => null);

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  late DateTime _today = dayOf(ref.read(nowProvider)());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_catchUp());
    WidgetsBinding.instance.addPostFrameCallback((_) => _openRequestedDay());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final today = dayOf(ref.read(nowProvider)());
    if (today != _today) {
      // Left open overnight: follow along to the new day.
      setState(() => _today = today);
      ref.read(selectedDayProvider.notifier).state = today;
    }
    unawaited(_catchUp());
  }

  /// Picks up payments from SMS, then re-books the reminders to match.
  Future<void> _catchUp() async {
    try {
      await ref.read(paymentsProvider.notifier).syncSms();
    } catch (_) {
      // SMS is only a backup; the app works without it.
    }
    await _bookReminders();
  }

  Future<void> _bookReminders() async {
    final settings = ref.read(settingsProvider);
    final now = ref.read(nowProvider)();
    final payments = await ref.read(paymentsProvider.future);
    final notes = await ref.read(dayNotesProvider.future);
    await ReminderService.instance.book(settings.reminderOn
        ? nightsToRemind(
            now: now,
            time: settings.reminderTime,
            paidToday: !DayStory.from(now, payments).isEmpty,
            toldToday: notes[dayOf(now)]?.note.isNotEmpty ?? false,
            smsBackup: settings.smsBackup,
          )
        : const []);
  }

  void _openRequestedDay() {
    final day = ref.read(openDayProvider);
    if (day == null || !mounted) return;
    ref.read(openDayProvider.notifier).state = null;
    Navigator.popUntil(context, (route) => route.isFirst);
    ref.read(selectedDayProvider.notifier).state = day;
    ref.read(shellTabProvider.notifier).state = ShellTab.day;
    showRecapSheet(context, day);
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(paymentsProvider, (_, __) => unawaited(_bookReminders()))
      ..listen(dayNotesProvider, (_, __) => unawaited(_bookReminders()))
      ..listen(settingsProvider, (_, __) => unawaited(_bookReminders()))
      ..listen(openDayProvider, (_, __) => _openRequestedDay());

    final tab = ref.watch(shellTabProvider);
    return PopScope(
      canPop: tab == ShellTab.pay,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(shellTabProvider.notifier).state = ShellTab.pay;
      },
      child: AnnotatedRegion(
        value: tab == ShellTab.pay ? lightBarIcons : darkBarIcons,
        child: Scaffold(
          // Only the visible tab exists, so the camera is off elsewhere.
          body: switch (tab) {
            ShellTab.day => const DayScreen(),
            ShellTab.pay => const PayScreen(),
            ShellTab.friends => const FriendsScreen(),
          },
          bottomNavigationBar: _NavBar(
            tab: tab,
            onTap: (t) => ref.read(shellTabProvider.notifier).state = t,
          ),
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  final ShellTab tab;
  final ValueChanged<ShellTab> onTap;
  const _NavBar({required this.tab, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = tab == ShellTab.pay;
    final accent = Theme.of(context).colorScheme.secondary;
    final ink = dark ? Colors.white : AppColors.ink;

    Widget side(ShellTab t, IconData icon, IconData activeIcon, String label) {
      final active = tab == t;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          child: InkResponse(
            onTap: () => onTap(t),
            radius: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(active ? activeIcon : icon, color: ink, size: 26),
                const SizedBox(height: 4),
                Text(label,
                    style: TextStyle(
                        color: ink,
                        fontSize: 13,
                        fontWeight:
                            active ? FontWeight.w700 : FontWeight.w400)),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: dark ? AppColors.ink : AppColors.paper,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 78,
          child: Row(
            children: [
              side(ShellTab.day, Icons.photo_library_outlined,
                  Icons.photo_library, 'My day'),
              Semantics(
                button: true,
                label: 'Pay',
                child: Material(
                  color: accent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onTap(ShellTab.pay),
                    child: const SizedBox(
                      width: 76,
                      height: 56,
                      child: Icon(Icons.qr_code_scanner,
                          color: AppColors.ink, size: 28),
                    ),
                  ),
                ),
              ),
              side(ShellTab.friends, Icons.people_outline, Icons.people,
                  'Friends'),
            ],
          ),
        ),
      ),
    );
  }
}

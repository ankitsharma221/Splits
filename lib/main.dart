import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/services/bubble_service.dart';
import 'core/services/background_sms_service.dart';
import 'core/services/notification_service.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/split_popup/split_popup.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

// Overlay entry point (Android only)
@pragma('vm:entry-point')
void overlayMain() {
  if (!kIsWeb) {
    BubbleOverlay.startOverlayEntry();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Android-only services — skip on web
  if (!kIsWeb) {
    try {
      await NotificationService.instance.init();
    } catch (_) {}
  }

  runApp(const ProviderScope(child: SplitSnapApp()));
}

class SplitSnapApp extends StatelessWidget {
  const SplitSnapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SplitSnap',
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF059669),
          primary: const Color(0xFF059669),
          secondary: const Color(0xFFD4AF37),
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0B132B),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
          iconTheme: IconThemeData(color: Colors.white),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
          ),
          color: Colors.white,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF059669),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF0B132B),
            side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      home: const _AppEntryPoint(),
    );
  }
}

class _AppEntryPoint extends ConsumerStatefulWidget {
  const _AppEntryPoint();

  @override
  ConsumerState<_AppEntryPoint> createState() => _AppEntryPointState();
}

class _AppEntryPointState extends ConsumerState<_AppEntryPoint> {
  bool _onboardingDone = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    final done = prefs.getBool('onboarding_done') ?? false;

    // Android-only background services and listeners
    if (!kIsWeb) {
      await _startAndroidListeners();
    }

    if (mounted) {
      setState(() {
        _onboardingDone = done;
        _loading = false;
      });
    }
  }

  Future<void> _startAndroidListeners() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bubbleEnabled = prefs.getBool('bubble_enabled') ?? true;
      if (bubbleEnabled) {
        await BackgroundSmsService.initialize();
      }

      BubbleService.onBubbleTapped.listen((data) {
        final splitId = data['split_id'];
        final amount = (data['amount'] as num?)?.toDouble() ?? 0;
        final merchant = data['merchant'] as String? ?? 'Payment';

        if (splitId is int && rootNavigatorKey.currentContext != null) {
          SplitPopup.show(
            rootNavigatorKey.currentContext!,
            splitId: splitId,
            amount: amount,
            merchant: merchant,
          );
        }
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0B132B),
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFFD4AF37),
          ),
        ),
      );
    }
    return _onboardingDone ? const HomeScreen() : const OnboardingScreen();
  }
}

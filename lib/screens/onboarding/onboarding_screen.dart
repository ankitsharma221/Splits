import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../home/home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;

  final _steps = const [
    _OnboardStep(
      emoji: '👑',
      badgeText: 'SMART UPI SPLITTER',
      title: 'Effortless UPI Expense Splitting',
      description:
          'SplitSnap automatically detects your UPI payments as you make them — zero manual typing, 100% private.',
      permission: null,
    ),
    _OnboardStep(
      emoji: '💬',
      badgeText: 'INSTANT DETECTION',
      title: 'SMS Transaction Reader',
      description:
          'We scan incoming bank UPI SMS locally on your device to extract amounts, merchants, and references in milliseconds.',
      permission: Permission.sms,
    ),
    _OnboardStep(
      emoji: '🟢',
      badgeText: 'DISCREET OVERLAY',
      title: 'Royal Floating Bubble',
      description:
          'A sleek, subtle green bubble appears after payment. Tap to split immediately or ignore to auto-save.',
      permission: null,
      isOverlay: true,
    ),
    _OnboardStep(
      emoji: '📍',
      badgeText: 'SMART CONTEXT',
      title: 'Location & Wi-Fi Memory',
      description:
          'Never wonder "where did I spend this?". We capture the venue and Wi-Fi silently in the background.',
      permission: Permission.location,
    ),
    _OnboardStep(
      emoji: '👥',
      badgeText: 'SEAMLESS SHARING',
      title: 'Contacts & WhatsApp Reminders',
      description:
          'Quickly pick friends from your address book and send 1-tap WhatsApp payment reminders.',
      permission: Permission.contacts,
    ),
    _OnboardStep(
      emoji: '🔔',
      badgeText: 'STAY ORGANIZED',
      title: 'Silent Reminders',
      description:
          'Get non-intrusive notifications when an unorganized payment is safely archived for later review.',
      permission: Permission.notification,
    ),
  ];

  Future<void> _handleStep() async {
    final step = _steps[_step];
    if (!kIsWeb) {
      if (step.isOverlay) {
        await FlutterOverlayWindow.requestPermission();
      } else if (step.permission != null) {
        await step.permission!.request();
      }
    }
    await _nextStep();
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  Future<void> _nextStep() async {
    if (_step < _steps.length - 1) {
      setState(() => _step++);
    } else {
      await _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];
    final isLast = _step == _steps.length - 1;
    final isIntro = step.permission == null && !step.isOverlay;

    return Scaffold(
      backgroundColor: const Color(0xFF0B132B),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            children: [
              // Header progress bar & step counter
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: List.generate(
                      _steps.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _step ? 28 : 8,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _step
                              ? const Color(0xFFD4AF37)
                              : (i < _step
                                  ? const Color(0xFF059669)
                                  : Colors.white24),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    '${_step + 1}/${_steps.length}',
                    style: const TextStyle(
                      color: Color(0xFF94A3B8),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),

              const Spacer(flex: 2),

              // Royal glowing icon badge
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  gradient: const RadialGradient(
                    center: Alignment(-0.2, -0.3),
                    radius: 0.85,
                    colors: [
                      Color(0xFF1E293B),
                      Color(0xFF0F172A),
                    ],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.6),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.18),
                      blurRadius: 30,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    step.emoji,
                    style: const TextStyle(fontSize: 54),
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // Badge Pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Text(
                  step.badgeText,
                  style: const TextStyle(
                    color: Color(0xFFFDE68A),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // Step Title
              Text(
                step.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  height: 1.25,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 14),

              // Step Description
              Text(
                step.description,
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 15,
                  height: 1.55,
                ),
                textAlign: TextAlign.center,
              ),

              const Spacer(flex: 3),

              // Primary CTA Button
              Container(
                width: double.infinity,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF10B981), Color(0xFF059669)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF059669).withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: isIntro ? _nextStep : _handleStep,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isIntro
                            ? 'Get Started'
                            : isLast
                                ? 'Enter SplitSnap 👑'
                                : 'Grant & Continue',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 20, color: Colors.white),
                    ],
                  ),
                ),
              ),

              // Skip button
              if (!isLast) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _finishOnboarding,
                  child: const Text(
                    'Skip setup for now',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: 36),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardStep {
  final String emoji;
  final String badgeText;
  final String title;
  final String description;
  final Permission? permission;
  final bool isOverlay;

  const _OnboardStep({
    required this.emoji,
    required this.badgeText,
    required this.title,
    required this.description,
    this.permission,
    this.isOverlay = false,
  });
}

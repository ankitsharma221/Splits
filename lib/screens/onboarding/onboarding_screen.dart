import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/settings_provider.dart';

/// One screen: what the app does, then the permissions it can't work well
/// without. Everything else is asked for when it's first used.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  bool _busy = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    if (!kIsWeb) {
      await [
        Permission.camera,
        Permission.locationWhenInUse,
        Permission.notification,
      ].request();
    }
    await ref.read(settingsProvider.notifier).finishOnboarding();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        value: darkBarIcons,
        child: Scaffold(
          backgroundColor: Theme.of(context).colorScheme.secondary,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 32, 28, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 52),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Where did my money go last Saturday?',
                          style: display(46)),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            _Step('Pay',
                                'in your own UPI app, opened from here.'),
                            _Step('Snap', 'what you bought, or just skip.'),
                            _Step('Remember',
                                'the whole day later, and split it with friends in one go.'),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Next: camera to scan and snap, location to remember where you '
                            'were, and one quiet reminder at night. Everything '
                            'stays on this phone.',
                            style: TextStyle(fontSize: 15, height: 1.4),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.ink,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _busy ? null : _start,
                            child: const Text("Let's go"),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Step extends StatelessWidget {
  final String title;
  final String body;
  const _Step(this.title, this.body);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 118, child: Text(title, style: display(22))),
            Expanded(
              child: Text(body,
                  style: const TextStyle(fontSize: 17, height: 1.35)),
            ),
          ],
        ),
      );
}

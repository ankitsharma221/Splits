import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// The same promises as docs/PRIVACY.md. Change both together.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _points = [
    (
      'Your days stay on your phone',
      'Payments, photos, notes and splits are saved only on this phone. There '
          'is no account and no server, and nobody else can see them.',
    ),
    (
      'We never touch your money',
      "Your own UPI app makes every payment. SplitSnap only hands it the shop's "
          'QR and the amount. It never sees your PIN, your balance or your '
          'bank login.',
    ),
    (
      'Location, only while paying',
      'When you pay from here, SplitSnap saves where you are. To turn that into '
          "a place name, your phone asks Google's map service. It never "
          'follows you in the background.',
    ),
    (
      'Voice',
      "When you speak your day's line, your phone's own speech service turns "
          'it into text. That may be done by Google. SplitSnap keeps only the '
          'text.',
    ),
    (
      'QR scanning',
      "Google's scanner reads QRs on this phone. Pictures never leave it, but "
          'the scanner sends Google technical details like your phone model.',
    ),
    (
      'SMS, only if you turn it on',
      'Some versions can read bank SMS to find payments you forgot to add, '
          'and to fill in amounts. They are read on the phone, and only the '
          'payment is kept.',
    ),
    (
      'You decide what leaves',
      'Bill cards, reminders and backups go only where you send them. '
          'Uninstalling the app deletes everything.',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Privacy')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          children: [
            for (final (title, body) in _points) ...[
              Text(title, style: display(20)),
              const SizedBox(height: 6),
              Text(body,
                  style: const TextStyle(fontSize: 16, height: 1.45)),
              const SizedBox(height: 24),
            ],
          ],
        ),
      );
}

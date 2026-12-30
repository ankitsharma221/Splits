import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_qr.dart';
import '../../widgets/common.dart';
import '../day/payment_sheet.dart';
import '../day/unconfirmed_card.dart';
import 'pay_details_screen.dart';
import 'qr_scanner.dart';

/// The app opens here: point at a shop's QR and pay.
class PayScreen extends ConsumerStatefulWidget {
  const PayScreen({super.key});

  @override
  ConsumerState<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends ConsumerState<PayScreen> {
  /// While paying, the scanner is taken down so the snap camera can start.
  bool _paying = false;
  String? _rejected;

  /// The QR whose page was just closed, and since when. The phone is usually
  /// still pointing at it, and opening it again would trap the user.
  String? _closed;
  final _sinceClosed = Stopwatch();

  Future<void> _onScan(String text, Uint8List? frame) async {
    if (_paying) return;
    if (text == _closed && _sinceClosed.elapsed < const Duration(seconds: 4)) {
      return;
    }
    final qr = UpiQr.tryParse(text);
    if (qr == null) {
      // The camera sees the same QR many times a second; say it once.
      if (_rejected != text) toast(context, "That's not a UPI payment QR.");
      _rejected = text;
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _paying = true;
      _rejected = null;
    });
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => PayDetailsScreen(qr: qr, frame: frame)),
    );
    if (!mounted) return;
    _closed = text;
    _sinceClosed
      ..reset()
      ..start();
    setState(() => _paying = false);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_paying) ref.watch(qrScannerProvider)(_onScan),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 60),
                    child: Text('Scan to pay',
                        style: display(32, color: Colors.white)),
                  ),
                  const SizedBox(height: 16),
                  const UnconfirmedCards(),
                  const Spacer(),
                  Center(
                    child: Pill(
                      label: 'Paid already? Add it',
                      leading: const Icon(Icons.edit_outlined,
                          size: 18, color: Colors.white),
                      selected: false,
                      onDark: true,
                      onTap: () => showPaymentSheet(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_qr.dart';
import '../../widgets/common.dart';
import 'pay_details_screen.dart';
import 'qr_scanner.dart';

/// SplitSnap's own scanner, for registered shops that can be paid straight
/// from it. Everyone else is quicker with one scan inside the UPI app.
class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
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
  Widget build(BuildContext context) => AnnotatedRegion(
        value: lightBarIcons,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (!_paying) ref.watch(qrScannerProvider)(_onScan),
              SafeArea(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 72, 0),
                    child: Row(
                      children: [
                        const BackButton(color: Colors.white),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text("Scan the shop's QR",
                              style: display(26, color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

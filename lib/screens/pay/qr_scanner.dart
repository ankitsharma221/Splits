import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/common.dart';

/// Called with the QR's text and the camera frame it was found in.
typedef OnScan = void Function(String text, Uint8List? frame);

/// Builds the live scanner. Overridden in tests, which have no camera.
final qrScannerProvider = Provider<Widget Function(OnScan onScan)>(
    (_) => (onScan) => QrScanner(onScan: onScan));

class QrScanner extends StatefulWidget {
  final OnScan onScan;
  const QrScanner({super.key, required this.onScan});

  @override
  State<QrScanner> createState() => _QrScannerState();
}

class _QrScannerState extends State<QrScanner> {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    // The frame doubles as an automatic photo of the shop's counter.
    returnImage: true,
    cameraResolution: const Size(1280, 720),
    detectionTimeoutMs: 700,
  );

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _camera,
            tapToFocus: true,
            onDetect: (capture) {
              for (final code in capture.barcodes) {
                if (code.rawValue case final text?) {
                  widget.onScan(text, capture.image);
                  return;
                }
              }
            },
            overlayBuilder: (context, _) => IgnorePointer(
              child: Center(
                child: CustomPaint(
                    size: const Size.square(250),
                    painter:
                        _Corners(Theme.of(context).colorScheme.secondary)),
              ),
            ),
            errorBuilder: (context, error) => _CameraProblem(
              denied: error.errorCode ==
                  MobileScannerErrorCode.permissionDenied,
              onRetry: () => _camera.start(),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 12,
            right: 16,
            child: ValueListenableBuilder(
              valueListenable: _camera,
              builder: (context, state, _) =>
                  state.torchState == TorchState.unavailable
                      ? const SizedBox.shrink()
                      : IconButton.filled(
                          tooltip: 'Torch',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black45,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: _camera.toggleTorch,
                          icon: Icon(state.torchState == TorchState.on
                              ? Icons.flash_on
                              : Icons.flash_off),
                        ),
            ),
          ),
        ],
      );
}

class _CameraProblem extends StatelessWidget {
  final bool denied;
  final VoidCallback onRetry;
  const _CameraProblem({required this.denied, required this.onRetry});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.ink,
        child: EmptyNote(
          onDark: true,
          emoji: '📷',
          title: denied ? 'Camera is off' : "Camera didn't start",
          body: denied
              ? 'SplitSnap needs it to read shop QRs. Turn it on in phone settings.'
              : 'Another app may be using it. Close that app and try again.',
          action: FilledButton(
            onPressed: denied ? openAppSettings : onRetry,
            child: Text(denied ? 'Open settings' : 'Try again'),
          ),
        ),
      );
}

/// Four rounded corners marking where to hold the QR.
class _Corners extends CustomPainter {
  final Color color;
  const _Corners(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    const arm = 44.0, r = 26.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final corner = Path()
      ..moveTo(0, arm)
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..lineTo(arm, 0);
    for (final (sx, sy) in const [
      (1.0, 1.0),
      (-1.0, 1.0),
      (1.0, -1.0),
      (-1.0, -1.0)
    ]) {
      canvas
        ..save()
        ..translate(sx < 0 ? size.width : 0, sy < 0 ? size.height : 0)
        ..scale(sx, sy)
        ..drawPath(corner, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Corners old) => old.color != color;
}

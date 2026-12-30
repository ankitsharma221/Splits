import 'dart:typed_data';
import 'dart:ui';
import 'package:qr_flutter/qr_flutter.dart';

/// A PNG of a QR holding [data], with the white border scanners need.
Future<Uint8List> qrPicture(String data) async {
  const side = 1024.0, border = 128.0;
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(const Rect.fromLTWH(0, 0, side, side),
        Paint()..color = const Color(0xFFFFFFFF))
    ..translate(border, border);
  QrPainter(data: data, version: QrVersions.auto)
      .paint(canvas, const Size.square(side - 2 * border));
  final image =
      await recorder.endRecording().toImage(side.toInt(), side.toInt());
  final png = await image.toByteData(format: ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

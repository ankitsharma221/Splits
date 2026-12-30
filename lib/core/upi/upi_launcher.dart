import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A UPI app installed on this phone.
class UpiApp {
  final String package;
  final String name;
  final Uint8List? icon;

  /// Whether it accepts a picture of a QR from another app.
  final bool takesQr;
  const UpiApp({
    required this.package,
    required this.name,
    this.icon,
    this.takesQr = false,
  });
}

/// Opens the user's UPI app. Both ways complete when the user comes back, and
/// neither can tell whether the money moved, so ask the user.
abstract class UpiLauncher {
  Future<List<UpiApp>> installedApps();

  /// Shares a [picture] of a shop's QR with [package], as if from the gallery.
  Future<void> sendQr(Uint8List picture, String package);

  /// Opens [package] the way its own icon does, for the user to scan there.
  Future<void> open(String package);
}

/// Talks to `MainActivity.kt`. Android only; elsewhere no apps are reported.
class AndroidUpiLauncher implements UpiLauncher {
  static const _channel = MethodChannel('splitsnap/upi');

  @override
  Future<List<UpiApp>> installedApps() async {
    if (kIsWeb) return const [];
    try {
      final apps = await _channel.invokeListMethod<Map>('apps') ?? const [];
      return [
        for (final a in apps)
          UpiApp(
            package: a['package'] as String,
            name: a['name'] as String,
            icon: a['icon'] as Uint8List?,
            takesQr: a['takesQr'] as bool,
          ),
      ];
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Future<void> sendQr(Uint8List picture, String package) => _channel
      .invokeMethod<void>('sendQr', {'picture': picture, 'package': package});

  @override
  Future<void> open(String package) =>
      _channel.invokeMethod<void>('open', {'package': package});
}

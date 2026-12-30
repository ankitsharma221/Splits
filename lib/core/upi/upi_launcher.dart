import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A UPI app installed on this phone.
class UpiApp {
  final String package;
  final String name;
  final Uint8List? icon;
  const UpiApp({required this.package, required this.name, this.icon});
}

/// What the UPI app told us after the user came back.
enum UpiOutcome {
  success,
  failed,

  /// Many apps return nothing for shop QRs, so this is common: ask the user.
  unknown,
}

/// Reads the `key=value&…` reply defined by NPCI's UPI linking spec.
UpiOutcome parseUpiResponse(String? response) {
  if (response == null) return UpiOutcome.unknown;
  for (final part in response.split('&')) {
    final eq = part.indexOf('=');
    if (eq <= 0 || part.substring(0, eq).toLowerCase() != 'status') continue;
    final status = part.substring(eq + 1).trim().toUpperCase();
    if (status == 'SUCCESS') return UpiOutcome.success;
    if (status.startsWith('FAIL')) return UpiOutcome.failed;
  }
  return UpiOutcome.unknown;
}

abstract class UpiLauncher {
  Future<List<UpiApp>> installedApps();

  /// Opens [package] on [uri] and completes when the user comes back.
  Future<UpiOutcome> pay(String uri, String package);

  /// Opens [package] the way its own icon does, so the user can scan inside
  /// it, and completes when the user comes back.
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
          ),
      ];
    } on PlatformException {
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Future<UpiOutcome> pay(String uri, String package) async {
    final response = await _channel
        .invokeMethod<String>('pay', {'uri': uri, 'package': package});
    return parseUpiResponse(response);
  }

  @override
  Future<void> open(String package) =>
      _channel.invokeMethod<void>('open', {'package': package});
}

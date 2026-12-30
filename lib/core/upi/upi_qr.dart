/// A shop's UPI QR code (`upi://pay?pa=…&pn=…`).
class UpiQr {
  final String _query;
  final String payeeVpa;
  final String? payeeName;

  /// Amount baked into the QR. When set, the shop decided it, not the user.
  final double? amount;

  /// Signed QRs carry a signature over their exact contents, so changing
  /// anything in them (even adding an amount) would make them invalid.
  final bool isSigned;

  const UpiQr._({
    required String query,
    required this.payeeVpa,
    this.payeeName,
    this.amount,
    required this.isSigned,
  }) : _query = query;

  static final _scheme = RegExp(r'^upi://pay/?\?', caseSensitive: false);

  /// Returns null if [raw] is not a UPI payment QR.
  static UpiQr? tryParse(String? raw) {
    final text = raw?.trim() ?? '';
    final scheme = _scheme.firstMatch(text);
    if (scheme == null) return null;

    final query = text.substring(scheme.end);
    final params = <String, String>{};
    for (final part in query.split('&')) {
      final eq = part.indexOf('=');
      if (eq <= 0) continue;
      params[part.substring(0, eq).toLowerCase()] =
          _decode(part.substring(eq + 1)).trim();
    }

    final vpa = params['pa'] ?? '';
    if (!vpa.contains('@')) return null;

    final amount = double.tryParse(params['am'] ?? '');
    final name = params['pn'] ?? '';
    return UpiQr._(
      query: query,
      payeeVpa: vpa,
      payeeName: name.isEmpty ? null : name,
      amount: amount != null && amount > 0 ? amount : null,
      isSigned: (params['sign'] ?? '').isNotEmpty,
    );
  }

  String get shopName => payeeName ?? payeeVpa.split('@').first;

  /// Whether the UPI app will open with the amount already filled in. If not,
  /// the user has to type it there as well.
  bool get opensWithAmount => amount != null || !isSigned;

  /// UPI apps reportedly pay a personal or unregistered shop's QR picture only
  /// up to this amount. Above it, the QR has to be scanned live.
  static const pictureLimit = 2000.0;

  /// What the QR we send to the UPI app says: this shop, [typedAmount].
  String payUri(double typedAmount) {
    // Signed, or the shop fixed the amount: hand over exactly what we scanned.
    if (isSigned || amount != null) return 'upi://pay?$_query';

    final kept = _query.split('&').where((part) {
      final key = part.split('=').first.toLowerCase();
      return part.isNotEmpty && key != 'am' && key != 'cu';
    }).map((part) => part.replaceAll(' ', '%20'));
    return 'upi://pay?${[
      ...kept,
      'am=${typedAmount.toStringAsFixed(2)}',
      'cu=INR',
    ].join('&')}';
  }

  static String _decode(String value) {
    try {
      return Uri.decodeQueryComponent(value);
    } catch (_) {
      return value; // Malformed escapes: show as printed rather than fail.
    }
  }
}

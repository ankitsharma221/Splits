/// Whether [vpa] looks like a UPI ID, e.g. `name@okaxis`.
bool isUpiId(String vpa) =>
    RegExp(r'^[\w.\-]{2,}@[a-zA-Z][a-zA-Z0-9]{1,}$').hasMatch(vpa.trim());

/// The QR contents that let a friend pay the user back. Leave [amount] out
/// when friends owe different amounts.
String payMeUri({
  required String vpa,
  required String name,
  double? amount,
  String? note,
}) =>
    'upi://pay?${[
      'pa=${vpa.trim()}',
      if (name.trim().isNotEmpty) 'pn=${Uri.encodeComponent(name.trim())}',
      if (amount != null) 'am=${amount.toStringAsFixed(2)}',
      'cu=INR',
      if (note != null && note.isNotEmpty) 'tn=${Uri.encodeComponent(note)}',
    ].join('&')}';

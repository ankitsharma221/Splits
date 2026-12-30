import '../../models/detected_payment.dart';

/// Reads bank SMS and finds money the user sent over UPI.
///
/// Everything else (money received, refunds, OTPs, upcoming AutoPay debits,
/// failed payments) gives null.
class UpiParser {
  static final _currencyAmount = RegExp(
    r'(?:rs\.?|inr|₹)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  // SBI writes "debited by 450.0" with no currency at all.
  static final _bareAmount = RegExp(
    r'\bdebited\s+(?:by|for|with)\s+([\d,]+(?:\.\d{1,2})?)\b',
    caseSensitive: false,
  );

  static final _moneyOut = RegExp(
    r'\b(debited|debit|paid|sent|transferred|deducted|withdrawn|spent)\b',
    caseSensitive: false,
  );

  static final _moneyIn = RegExp(
    r'\b(credited|received|added|deposited|refund(?:ed)?|revers(?:al|ed))\b',
    caseSensitive: false,
  );

  static final _notAPayment = RegExp(
    r'\b(otp|will be|scheduled|is due|requested|has requested|declined|failed|unsuccessful)\b',
    caseSensitive: false,
  );

  static final _upiRef = RegExp(
    r'(?:\bupi\s*ref(?:\.?\s*no\.?)?|\bref(?:erence)?\s*(?:no\.?)?|\bupi)\s*[:/]?\s*(?:P2[AM]/)?(\d{9,20})\b',
    caseSensitive: false,
  );

  // Most specific first; the first that yields a usable name wins.
  static final _payee = [
    // ICICI: "…; SWIGGY credited."
    RegExp(r';\s*([^;\n]+?)\s+credited\b', caseSensitive: false),
    // Axis: "UPI/P2M/530912345678/SWIGGY"
    RegExp(r'\bUPI/P2[AM]/\d+/([^\n/]+)', caseSensitive: false),
    // Everyone else: "to SWIGGY on…", "trf to SWIGGY Refno…", "towards …"
    RegExp(
      r'\b(?:to|towards|at)\s+(?:vpa\s+)?(.+?)(?=\s+(?:via|on|ref\w*|upi|for|from|rs\.?|inr)\b|\s*\(|\.\s|[;,\n]|\.?\s*$)',
      caseSensitive: false,
    ),
  ];

  static final _vpa = RegExp(r'^[\w.\-]{2,}@[a-z][a-z0-9]+$', caseSensitive: false);

  static const _banks = {
    'SBI': 'SBI',
    'HDFC': 'HDFC',
    'ICICI': 'ICICI',
    'AXIS': 'Axis',
    'KOTAK': 'Kotak',
    'INDBNK': 'Indian Bank',
    'INDUS': 'IndusInd Bank',
    'PNB': 'PNB',
    'BOI': 'Bank of India',
    'BOB': 'Bank of Baroda',
    'CANBNK': 'Canara Bank',
    'UNION': 'Union Bank',
    'YESB': 'Yes Bank',
    'IDBI': 'IDBI Bank',
    'IDFC': 'IDFC First',
    'PAYTM': 'Paytm Bank',
    'AIRTEL': 'Airtel Payments Bank',
  };

  /// Says "UPI", or has the 12-digit reference every UPI payment gets.
  static final _isUpi = RegExp(r'upi|\bsent\b.*\bref\b\D{0,6}\d{12}\b',
      caseSensitive: false, dotAll: true);

  static DetectedPayment? parse(
    String body,
    String sender, {
    DateTime? receivedAt,
  }) {
    // Banks send from names like "VM-HDFCBK-S". A phone number is a person,
    // and scammers do fake these messages.
    if (RegExp(r'^\+?[\d\s\-]{8,}$').hasMatch(sender)) return null;
    if (!_isUpi.hasMatch(body)) return null;
    if (_notAPayment.hasMatch(body)) return null;

    // Payment SMS can mention both ("debited… SWIGGY credited"), so whichever
    // comes first describes the user's own account.
    final out = _moneyOut.firstMatch(body);
    if (out == null) return null;
    final incoming = _moneyIn.firstMatch(body);
    if (incoming != null && incoming.start < out.start) return null;

    final amountText = (_currencyAmount.firstMatch(body) ??
            _bareAmount.firstMatch(body))
        ?.group(1)
        ?.replaceAll(',', '');
    final amount = double.tryParse(amountText ?? '');
    if (amount == null || amount <= 0) return null;

    final payee = _findPayee(body);
    final isVpa = payee != null && _vpa.hasMatch(payee);
    return DetectedPayment(
      amount: amount,
      merchant: payee == null || isVpa ? null : _titleCase(payee),
      vpa: isVpa ? payee.toLowerCase() : null,
      bankName: _bankOf(sender),
      upiRef: _upiRef.firstMatch(body)?.group(1),
      detectedAt: receivedAt ?? DateTime.now(),
    );
  }

  static String? _findPayee(String body) {
    for (final pattern in _payee) {
      for (final match in pattern.allMatches(body)) {
        final name = match.group(1)!.trim();
        // "SMS BLOCK UPI to 7308080808" is a helpline, not a shop.
        final isHelpline = RegExp(r'^\+?\d{4,}$').hasMatch(name);
        if (name.length > 1 && !isHelpline) return name;
      }
    }
    return null;
  }

  static String? _bankOf(String sender) {
    final upper = sender.toUpperCase();
    for (final e in _banks.entries) {
      if (upper.contains(e.key)) return e.value;
    }
    return null;
  }

  static String _titleCase(String name) => name
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');
}

/// A UPI payment found in a bank SMS.
class DetectedPayment {
  final double amount;

  /// Null when the SMS doesn't say who was paid.
  final String? merchant;

  /// UPI ID, for banks that print it instead of a name.
  final String? vpa;
  final String? bankName;
  final String? upiRef;

  /// When the bank sent the SMS, not when we read it.
  final DateTime detectedAt;

  const DetectedPayment({
    required this.amount,
    this.merchant,
    this.vpa,
    this.bankName,
    this.upiRef,
    required this.detectedAt,
  });
}

/// How far a payment got.
enum PaymentStatus {
  /// Handed to a UPI app, but we don't know yet whether the money moved.
  started,

  /// The user (or the UPI app) confirmed it went through.
  paid,
}

/// Where the payment came from.
enum PaymentSource { scan, manual, sms }

/// A one-tap answer to "what was this for?".
enum PaymentTag {
  food('🍜', 'Food'),
  chai('☕', 'Chai'),
  ride('🛵', 'Ride'),
  clothes('👕', 'Clothes'),
  grocery('🛒', 'Grocery'),
  fun('🎟️', 'Fun'),
  other('✨', 'Other');

  const PaymentTag(this.emoji, this.label);
  final String emoji;
  final String label;
}

/// One thing the user paid for: a single moment in their day.
class Payment {
  final int? id;

  /// Zero only while [amountUnknown].
  final double amount;

  /// Name printed in the shop's QR. Often the owner's name, not the shop's.
  final String? payeeName;

  /// UPI ID from the QR. Differs per shop even when shops share a location,
  /// so this is what tells neighbouring shops apart.
  final String? payeeVpa;

  /// The user's own name for this shop ("Momo stall"), remembered per UPI ID.
  final String? nickname;

  /// What was bought, in the user's own words.
  final String? item;
  final PaymentTag? tag;
  final double? latitude;
  final double? longitude;
  final String? locationName;

  /// Photo grabbed automatically from the scanner (the counter / QR stand).
  final String? shopPhoto;

  /// Photo the user took of what they bought.
  final String? itemPhoto;
  final PaymentStatus status;
  final PaymentSource source;

  /// The split created from this payment, if any.
  final int? splitId;

  /// The bank SMS that reported this payment, so it's never added twice.
  final int? smsId;
  final DateTime paidAt;

  const Payment({
    this.id,
    required this.amount,
    this.payeeName,
    this.payeeVpa,
    this.nickname,
    this.item,
    this.tag,
    this.latitude,
    this.longitude,
    this.locationName,
    this.shopPhoto,
    this.itemPhoto,
    this.status = PaymentStatus.paid,
    this.source = PaymentSource.scan,
    this.splitId,
    this.smsId,
    required this.paidAt,
  });

  /// Best single name for this moment: what was bought, else the shop as the
  /// user knows it, else the tag, else the name in the QR.
  String get title {
    if (item != null && item!.isNotEmpty) return item!;
    if (nickname != null) return nickname!;
    if (tag != null) return tag!.label;
    return shopName;
  }

  String get shopName {
    if (nickname != null) return nickname!;
    if (payeeName != null && payeeName!.isNotEmpty) return payeeName!;
    if (payeeVpa != null && payeeVpa!.isNotEmpty) {
      return payeeVpa!.split('@').first;
    }
    return 'Payment';
  }

  /// Whether we know anything to call the shop by.
  bool get hasShop =>
      nickname != null ||
      (payeeName?.isNotEmpty ?? false) ||
      (payeeVpa?.isNotEmpty ?? false);

  /// The user went to the UPI app without scanning here first, and hasn't
  /// told us yet what they paid.
  bool get amountUnknown => status == PaymentStatus.started && amount == 0;

  /// The user's own photo wins; the automatic counter photo is the fallback.
  String? get photo => itemPhoto ?? shopPhoto;

  /// Nothing here would help the user recall this a month from now.
  bool get needsMemory =>
      itemPhoto == null &&
      tag == null &&
      nickname == null &&
      (item == null || item!.isEmpty);

  /// Columns of the `payments` table. The nickname lives in `shops`.
  Map<String, dynamic> toMap() => {
        'id': id,
        'amount': amount,
        'payee_name': payeeName,
        'payee_vpa': payeeVpa,
        'item': item,
        'tag': tag?.name,
        'latitude': latitude,
        'longitude': longitude,
        'location_name': locationName,
        'shop_photo': shopPhoto,
        'item_photo': itemPhoto,
        'status': status.name,
        'source': source.name,
        'split_id': splitId,
        'sms_id': smsId,
        'paid_at': paidAt.toIso8601String(),
      };

  factory Payment.fromMap(Map<String, dynamic> map) => Payment(
        id: map['id'] as int?,
        amount: (map['amount'] as num).toDouble(),
        payeeName: map['payee_name'] as String?,
        payeeVpa: map['payee_vpa'] as String?,
        nickname: map['nickname'] as String?,
        item: map['item'] as String?,
        tag: PaymentTag.values.asNameMap()[map['tag']],
        latitude: (map['latitude'] as num?)?.toDouble(),
        longitude: (map['longitude'] as num?)?.toDouble(),
        locationName: map['location_name'] as String?,
        shopPhoto: map['shop_photo'] as String?,
        itemPhoto: map['item_photo'] as String?,
        status: PaymentStatus.values.asNameMap()[map['status']] ??
            PaymentStatus.paid,
        source: PaymentSource.values.asNameMap()[map['source']] ??
            PaymentSource.manual,
        splitId: map['split_id'] as int?,
        smsId: map['sms_id'] as int?,
        paidAt: DateTime.parse(map['paid_at'] as String),
      );
}

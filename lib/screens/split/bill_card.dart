import 'package:flutter/material.dart' hide Split;
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/upi/upi_id.dart';
import '../../models/payment.dart';
import '../../models/split.dart';
import '../../models/split_member.dart';

/// The amount every friend owes, or null when it differs between them.
double? commonShare(List<SplitMember> members) {
  final shares = {for (final m in members) m.amountOwed / m.headCount};
  return shares.length == 1 ? shares.single : null;
}

/// The picture sent to the group: what it was, what each owes, and a QR to
/// pay it.
class BillCard extends StatelessWidget {
  final Split split;
  final List<Payment> payments;
  final List<SplitMember> members;
  final String myName;
  final String myVpa;

  const BillCard({
    super.key,
    required this.split,
    required this.payments,
    required this.members,
    required this.myName,
    required this.myVpa,
  });

  @override
  Widget build(BuildContext context) {
    final share = commonShare(members);
    final named = [for (final m in members) if (!m.isGroup) m];
    const shown = 5;
    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Container(
        width: 340,
        color: dayColor(split.createdAt),
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(split.merchant,
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(share != null ? '${money(share)} each' : money(split.amount),
                style: display(50)),
            const SizedBox(height: 16),
            for (final p in payments.take(shown))
              _Line('${p.tag?.emoji ?? '•'}  ${p.title}', money(p.amount)),
            if (payments.length > shown)
              _Line('+ ${payments.length - shown} more',
                  money(payments.skip(shown).fold(0, (s, p) => s + p.amount))),
            if (payments.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Divider(color: AppColors.ink, thickness: 1.5),
              ),
              _Line('Total', money(split.amount), bold: true),
            ],
            if (share == null)
              for (final m in named) _Line(m.name, money(m.amountOwed), bold: true)
            else if (named.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(named.map((m) => m.name).join(', '),
                    style: const TextStyle(fontSize: 15)),
              ),
            if (myVpa.isNotEmpty) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24)),
                child: Row(
                  children: [
                    QrImageView(
                      data: payMeUri(
                          vpa: myVpa,
                          name: myName,
                          amount: share,
                          note: split.merchant),
                      size: 132,
                      padding: EdgeInsets.zero,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              myName.isEmpty
                                  ? 'Pay me back'
                                  : 'Pay ${myName.split(' ').first}',
                              style: display(20)),
                          const SizedBox(height: 6),
                          Text(myVpa,
                              style: const TextStyle(fontSize: 14, height: 1.3)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _Line(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
        fontSize: 16, fontWeight: bold ? FontWeight.w700 : FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
              child: Text(label,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style),
        ],
      ),
    );
  }
}

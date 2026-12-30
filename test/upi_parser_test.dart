import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/core/utils/upi_parser.dart';

void main() {
  void expectPayment(
    String sms,
    String sender, {
    required double amount,
    String? merchant,
    String? vpa,
    required String bank,
    String? ref,
  }) {
    final p = UpiParser.parse(sms, sender);
    expect(p, isNotNull, reason: sms);
    expect(p!.amount, amount);
    expect(p.merchant, merchant);
    expect(p.vpa, vpa);
    expect(p.bankName, bank);
    expect(p.upiRef, ref);
  }

  group('finds the payment in', () {
    test('SBI, which leaves out the currency', () {
      expectPayment(
        'Dear UPI user A/C X1234 debited by 450.0 on date 05Nov26 trf to SWIGGY Refno 530912345678. If not u? call 1800111109. -SBI',
        'JD-SBIUPI-S',
        amount: 450, merchant: 'Swiggy', bank: 'SBI', ref: '530912345678',
      );
      expectPayment(
        'Dear SBI User, your A/C 1234 has been debited for Rs 450.00 on 03Nov26 by UPI to SWIGGY ref no 998877665544.',
        'SBIPSG',
        amount: 450, merchant: 'Swiggy', bank: 'SBI', ref: '998877665544',
      );
    });

    test('HDFC, when the message never says UPI', () {
      final p = UpiParser.parse(
          'Sent Rs.60.00 From HDFC Bank A/C *1234 To SHARMA TEA STALL '
          'On 30/12/26 Ref 636512345679 Not You? Call 18002586161',
          'VM-HDFCBK')!;
      expect((p.amount, p.merchant), (60, 'Sharma Tea Stall'));
    });

    test('HDFC, over several lines with a helpline number', () {
      expectPayment(
        'Sent Rs.450.00\nFrom HDFC Bank A/C *1234\nTo RAMESH KUMAR\nOn 05/11/26\nRef 530912345678\nNot You?\nCall 18002586161/SMS BLOCK UPI to 7308080808',
        'VM-HDFCBK-S',
        amount: 450, merchant: 'Ramesh Kumar', bank: 'HDFC', ref: '530912345678',
      );
      expectPayment(
        'HDFC Bank: Rs 1,850.50 debited from a/c **4321 to VPA uber.pay@icici (UPI Ref No 112233445566).',
        'HDFCBK',
        amount: 1850.50, vpa: 'uber.pay@icici', bank: 'HDFC', ref: '112233445566',
      );
    });

    test('ICICI, which says the shop was "credited"', () {
      expectPayment(
        'ICICI Bank Acct XX123 debited for Rs 450.00 on 05-Nov-26; SWIGGY credited. UPI:530912345678. Call 18002662 for dispute. SMS BLOCK 123 to 9215676766.',
        'VM-ICICIT-S',
        amount: 450, merchant: 'Swiggy', bank: 'ICICI', ref: '530912345678',
      );
      expectPayment(
        'Your A/C 9876 is debited by INR 650.00 on 03/11/26 towards STARBUCKS COFFEE via UPI. Ref No: 887766554433.',
        'ICICIB',
        amount: 650, merchant: 'Starbucks Coffee', bank: 'ICICI', ref: '887766554433',
      );
    });

    test('Axis, with the shop inside a UPI/P2M path', () {
      expectPayment(
        'INR 450.00 debited\nA/c no. XX1234\n05-11-26, 12:30:45\nUPI/P2M/530912345678/SWIGGY\nNot you? SMS BLOCKUPI Cust ID to 919951860002\nAxis Bank',
        'AX-AXISBK-S',
        amount: 450, merchant: 'Swiggy', bank: 'Axis', ref: '530912345678',
      );
      expectPayment(
        '₹ 320.00 spent on Axis Bank card/account via UPI to Chai Point Ref 554433221100.',
        'AXISBK',
        amount: 320, merchant: 'Chai Point', bank: 'Axis', ref: '554433221100',
      );
    });

    test('Kotak, by name or by UPI ID', () {
      expectPayment(
        'Sent Rs.450.00 from Kotak Bank AC X1234 to swiggy@icici on 05-11-26.UPI Ref 530912345678. Not you, https://kotak.com/KBANKT/Fraud',
        'VM-KOTAKB-S',
        amount: 450, vpa: 'swiggy@icici', bank: 'Kotak', ref: '530912345678',
      );
      expectPayment(
        'Sent Rs.1200 from Kotak Bank AC X9999 to ZOMATO on 02-11-26. UPI Ref 330784930129.',
        'KOTAKB',
        amount: 1200, merchant: 'Zomato', bank: 'Kotak', ref: '330784930129',
      );
    });

    test('uses the time the SMS arrived', () {
      final at = DateTime(2026, 11, 5, 13, 30);
      final p = UpiParser.parse(
          'Rs 40 debited via UPI to CHAI POINT', 'VM-HDFCBK-S', receivedAt: at);
      expect(p!.detectedAt, at);
    });
  });

  test('ignores everything that is not money going out', () {
    const messages = {
      'money received':
          'Credit Alert!\nRs.450.00 credited to HDFC Bank A/c XX1234 on 05-11-26 from VPA rahul@okaxis (UPI 530912345678)',
      'a refund':
          'Dear Customer, Acct XX123 is credited with Rs 450.00 for reversal of UPI txn 530912345678.',
      'a future AutoPay':
          'Rs.199.00 will be debited from your A/c XX1234 on 07-11-26 for NETFLIX UPI AutoPay mandate.',
      'a failed payment':
          'Your UPI payment of Rs 450 to SWIGGY has failed. Any amount debited will be reversed.',
      'a money request':
          'RAMESH has requested Rs 500 on UPI. On approval, amount will be debited from your account.',
      'an OTP':
          '492011 is your OTP for UPI txn of Rs 450 paid to SWIGGY. Do not share it.',
      'a card payment':
          'Rs 450 spent on HDFC Bank Card x1234 at SWIGGY.',
    };
    messages.forEach((what, sms) =>
        expect(UpiParser.parse(sms, 'VM-HDFCBK-S'), isNull, reason: what));
  });

  test('ignores "bank" SMS sent from a phone number', () {
    expect(
        UpiParser.parse('Rs 4500 debited via UPI to SHOP', '+91 98765 43210'),
        isNull);
  });
}

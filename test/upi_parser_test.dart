import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/core/utils/upi_parser.dart';

void main() {
  group('UpiParser Test Suite', () {
    test('Parses SBI UPI debit SMS correctly', () {
      const sms =
          'Dear SBI User, your A/C 1234 has been debited for Rs 450.00 on 03Nov26 by UPI to SWIGGY ref no 998877665544.';
      final payment = UpiParser.parse(sms, 'SBIPSG');

      expect(payment, isNotNull);
      expect(payment!.amount, 450.0);
      expect(payment.merchant, contains('Swiggy'));
      expect(payment.bankName, 'SBI');
      expect(payment.upiRef, '998877665544');
    });

    test('Parses HDFC UPI debit with comma amount', () {
      const sms =
          'HDFC Bank: Rs 1,850.50 debited from a/c **4321 to VPA uber.pay@icici (UPI Ref No 112233445566).';
      final payment = UpiParser.parse(sms, 'HDFCBK');

      expect(payment, isNotNull);
      expect(payment!.amount, 1850.50);
      expect(payment.merchant.isNotEmpty, isTrue);
      expect(payment.bankName, 'HDFC');
      expect(payment.upiRef, '112233445566');
    });

    test('Parses Kotak Bank UPI debit', () {
      const sms =
          'Sent Rs.1200 from Kotak Bank AC X9999 to ZOMATO on 02-11-26. UPI Ref 330784930129.';
      final payment = UpiParser.parse(sms, 'KOTAKB');

      expect(payment, isNotNull);
      expect(payment!.amount, 1200.0);
      expect(payment.merchant, contains('Zomato'));
      expect(payment.bankName, 'Kotak');
      expect(payment.upiRef, '330784930129');
    });

    test('Parses ICICI Bank UPI debit with INR symbol', () {
      const sms =
          'Your A/C 9876 is debited by INR 650.00 on 03/11/26 towards STARBUCKS COFFEE via UPI. Ref No: 887766554433.';
      final payment = UpiParser.parse(sms, 'ICICIB');

      expect(payment, isNotNull);
      expect(payment!.amount, 650.0);
      expect(payment.merchant, contains('Starbucks'));
      expect(payment.bankName, 'ICICI');
      expect(payment.upiRef, '887766554433');
    });

    test('Parses Axis Bank UPI debit with ₹ symbol', () {
      const sms =
          '₹ 320.00 spent on Axis Bank card/account via UPI to Chai Point Ref 554433221100.';
      final payment = UpiParser.parse(sms, 'AXISBK');

      expect(payment, isNotNull);
      expect(payment!.amount, 320.0);
      expect(payment.bankName, 'Axis');
      expect(payment.upiRef, '554433221100');
    });

    test('Ignores incoming credit/received SMS', () {
      const creditSms =
          'Dear Customer, your A/C 1234 has been credited with Rs 5,000.00 by UPI from RAMESH ref no 123456789012.';
      final payment = UpiParser.parse(creditSms, 'SBIINB');

      expect(payment, isNull);
    });

    test('Ignores OTP or non-UPI SMS', () {
      const otpSms =
          'Your OTP for login is 492011. Do not share this OTP with anyone.';
      final payment = UpiParser.parse(otpSms, 'HDFCBK');

      expect(payment, isNull);
    });
  });
}

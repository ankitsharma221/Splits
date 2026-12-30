import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/core/upi/upi_launcher.dart';
import 'package:split_snap/core/upi/upi_qr.dart';

void main() {
  group('UpiQr', () {
    test('reads the shop and lets the user choose the amount', () {
      final qr = UpiQr.tryParse(
          'upi://pay?pa=paytmqr281005@paytm&pn=Ramesh%20Kumar&mc=5814&mode=02')!;
      expect(qr.payeeVpa, 'paytmqr281005@paytm');
      expect(qr.payeeName, 'Ramesh Kumar');
      expect(qr.amount, isNull);
      expect(qr.payUri(250),
          'upi://pay?pa=paytmqr281005@paytm&pn=Ramesh%20Kumar&mc=5814&mode=02&am=250.00&cu=INR');
    });

    test('keeps a shop-fixed amount and every original parameter', () {
      const raw = 'upi://pay?pa=cafe@okaxis&pn=Cafe&am=640.50&cu=INR&tr=ORD9&tn=Table+4';
      final qr = UpiQr.tryParse(raw)!;
      expect(qr.amount, 640.50);
      expect(qr.payUri(1), raw);
    });

    test('never edits a signed QR, because that breaks its signature', () {
      const raw = 'upi://pay?pa=shop@ybl&pn=Style Point&sign=MEUCIQD+/x==';
      final qr = UpiQr.tryParse(raw)!;
      expect(qr.isSigned, isTrue);
      expect(qr.opensWithAmount, isFalse);
      expect(qr.payUri(250), raw);
    });

    test('knows which QRs UPI apps let us pay directly', () {
      bool business(String query) =>
          UpiQr.tryParse('upi://pay?pa=shop@ybl&pn=Shop$query')!.isBusiness;
      expect(business('&mc=5814&mode=02'), isTrue);
      expect(business('&sign=MEUCIQD'), isTrue);
      // People, and small shops with a personal QR.
      expect(business(''), isFalse);
      expect(business('&mc='), isFalse);
      expect(business('&mc=0000&mode=02&purpose=00'), isFalse);
      expect(business('&sign='), isFalse);
    });

    test('replaces empty or zero amounts instead of sending two', () {
      final qr = UpiQr.tryParse('upi://pay?pa=a@ybl&pn=A&am=&cu=INR')!;
      expect(qr.amount, isNull);
      expect(qr.payUri(40), 'upi://pay?pa=a@ybl&pn=A&am=40.00&cu=INR');
      expect(UpiQr.tryParse('upi://pay?pa=a@ybl&am=0.00')!.amount, isNull);
    });

    test('copes with untidy QRs', () {
      // Upper-case scheme, spaces, capital keys, a broken escape.
      final qr = UpiQr.tryParse('  UPI://PAY?PA=9876543210@ybl&pn=100% Pure Dosa ')!;
      expect(qr.payeeVpa, '9876543210@ybl');
      expect(qr.payeeName, '100% Pure Dosa');
      expect(qr.payUri(30), startsWith('upi://pay?PA=9876543210@ybl&'));
      expect(qr.payUri(30), isNot(contains(' ')));
    });

    test('falls back to the UPI ID when the QR has no name', () {
      expect(UpiQr.tryParse('upi://pay?pa=momostall@upi')!.shopName, 'momostall');
    });

    test('rejects anything that is not a UPI payment QR', () {
      for (final raw in [
        null,
        '',
        'https://example.com/pay?pa=a@b',
        'upi://mandate?pa=a@b',
        'upi://pay?pn=NoAddress',
        'upi://pay?pa=notanid',
        'WIFI:S:Cafe;T:WPA;P:secret;;',
      ]) {
        expect(UpiQr.tryParse(raw), isNull, reason: '$raw');
      }
    });
  });

  group('parseUpiResponse', () {
    test('understands the replies UPI apps send', () {
      expect(parseUpiResponse('txnId=AXI1&responseCode=00&Status=SUCCESS&txnRef=9'),
          UpiOutcome.success);
      expect(parseUpiResponse('txnId=&responseCode=U30&status=failure'),
          UpiOutcome.failed);
      expect(parseUpiResponse('Status=FAILED'), UpiOutcome.failed);
    });

    test('asks the user when the reply is missing or undecided', () {
      expect(parseUpiResponse(null), UpiOutcome.unknown);
      expect(parseUpiResponse(''), UpiOutcome.unknown);
      expect(parseUpiResponse('Status=SUBMITTED&txnId=1'), UpiOutcome.unknown);
      expect(parseUpiResponse('txnId=1'), UpiOutcome.unknown);
    });
  });
}

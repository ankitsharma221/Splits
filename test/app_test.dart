import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/providers/settings_provider.dart';
import 'package:split_snap/screens/pay/amount_screen.dart';
import 'support/harness.dart';

void main() {
  Harness harness(WidgetTester t) => Harness(t);

  testWidgets('first run explains the app', (t) async {
    final app = harness(t);
    await app.open(onboarded: false);
    expect(find.textContaining('Where did my money go'), findsOneWidget);
  });

  testWidgets('scan, pay and snap puts a moment in today', (t) async {
    final app = harness(t);
    await app.open();
    await app.payFor('120', tag: 'Food');

    // The UPI app gets the QR as a picture, so nothing is scanned twice.
    expect(app.upi.opened.single, 'gpay qr');
    expect(app.upi.picture!.sublist(1, 4), 'PNG'.codeUnits);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('₹120 · 1 payment · Sarojini Nagar'), findsOneWidget);
    expect(find.text('🍜 Food'), findsOneWidget);
    expect(find.text('Ramesh Kumar'), findsOneWidget);
    expect(find.text('What was this? Tap to add it.'), findsNothing);
  });

  testWidgets('skipping the photo still keeps the counter photo', (t) async {
    final app = harness(t);
    await app.open();
    await app.scan();
    await app.type(find.byType(TextField), '20');
    await app.tap(find.textContaining('with GPay'));
    await app.tapText('Yes, paid');
    await app.tapText('Skip');
    expect(find.text('Ramesh Kumar'), findsOneWidget);
    expect(find.text('What was this? Tap to add it.'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('a renamed shop is remembered at the next scan', (t) async {
    final app = harness(t);
    await app.open();
    await app.payFor('120', tag: 'Food');
    await app.tapText('🍜 Food');
    await app.type(
        find.widgetWithText(TextField, 'Ramesh Kumar'), 'Momo stall');
    await app.tapText('Save');
    expect(find.text('🍜 Momo stall'), findsOneWidget);

    await app.scan();
    expect(find.text('Momo stall'), findsOneWidget);
    expect(find.text("You've paid here once before"), findsOneWidget);
  });

  testWidgets("asks when the UPI app doesn't say, and forgets a no", (t) async {
    final app = harness(t);
    await app.open();
    await app.scan();
    await app.type(find.byType(TextField), '250');
    await app.tap(find.textContaining('with GPay'));
    expect(find.text('Did ₹250 go through?'), findsOneWidget);
    await app.tapText("No, it didn't");
    await app.tap(find.byType(CloseButton));
    await app.tapText('My day');
    expect(find.text('Nothing yet today'), findsOneWidget);
  });


  testWidgets("a UPI app that won't open leaves nothing behind", (t) async {
    final app = harness(t);
    app.upi.missing = true;
    await app.open();
    await app.scan();
    await app.type(find.byType(TextField), '250');
    await app.tap(find.textContaining('with GPay'));
    expect(find.textContaining("Couldn't open GPay"), findsOneWidget);
    await app.start();
    expect(find.text('Did this one go through?'), findsNothing);
  });

  testWidgets('asks later if the app was closed during a payment', (t) async {
    final app = harness(t);
    await app.open();
    await app.scan();
    await app.type(find.byType(TextField), '250');
    await app.tap(find.textContaining('with GPay'));

    await app.start(); // Android closed us while the UPI app was open.
    expect(find.text('Did this one go through?'), findsOneWidget);
    await app.tapText('Yes, paid');
    await app.tapText('My day');
    expect(find.textContaining('₹250 · 1 payment'), findsOneWidget);
  });


  testWidgets("an app that won't open the QR is opened to scan there", (t) async {
    final app = harness(t);
    await app.open();
    await app.scan();
    await app.type(find.byType(TextField), '250');
    await app.tapText('Pay ₹250 with GPay');
    await app.tapText("GPay didn't open the QR");
    expect(app.upi.opened, ['gpay qr', 'gpay']);
    await app.tapText('Yes, paid');
    await app.tapText('fake shutter');
    expect(find.text('₹250 · 1 payment · Sarojini Nagar'), findsOneWidget);

    // Next time there's no scanner here, so nobody has to scan twice.
    await app.tap(find.bySemanticsLabel('Pay'));
    expect(find.text('fake scan'), findsNothing);
    expect(find.text('Open GPay'), findsOneWidget);
  });

  testWidgets('if the QR cannot be sent, the app is opened to scan there', (t) async {
    final app = harness(t);
    app.upi.refusesQr = true;
    await app.open();
    await app.payFor('60');
    expect(app.upi.opened.single, 'gpay');
    expect(find.text('₹60 · 1 payment · Sarojini Nagar'), findsOneWidget);
  });

  testWidgets('a big amount is scanned live in the UPI app', (t) async {
    final app = harness(t);
    await app.open();
    await app.scan();
    await app.type(find.byType(TextField), '2000');
    expect(find.text('Pay ₹2,000 with GPay'), findsOneWidget);
    await app.type(find.byType(TextField), '2001');
    expect(find.textContaining('Over ₹2,000'), findsOneWidget);
    await app.tapText('Open GPay to pay');
    expect(app.upi.opened.single, 'gpay');
  });

  testWidgets('apps that take no QR are opened to scan there once', (t) async {
    final app = harness(t);
    app.upi.takesQr = false;
    await app.open();
    await app.tapText('Open PhonePe');
    expect(app.upi.opened.single, 'phonepe');
    expect(find.text('How much was it?'), findsOneWidget);
    await app.type(find.byType(TextField), '60');
    await app.tapText('Save');
    expect(find.text('What did you get?'), findsOneWidget);
    expect(find.text('₹60'), findsOneWidget);
    await app.tapText('Chai');
    await app.tapText('fake shutter');
    expect(find.text('₹60 · 1 payment · Sarojini Nagar'), findsOneWidget);

    // Next time the same app is one tap away.
    await app.tap(find.bySemanticsLabel('Pay'));
    await app.tapText('Open PhonePe');
    await app.tapText("I didn't pay");
    await app.tapText('My day');
    expect(find.text('₹60 · 1 payment · Sarojini Nagar'), findsOneWidget);
  });

  testWidgets("the bank's SMS fills in the amount by itself", (t) async {
    final app = harness(t);
    final messenger = t.binding.defaultBinaryMessenger;
    const sms = MethodChannel('splitsnap/sms');
    messenger.setMockMethodCallHandler(sms, (call) async => switch (call.method) {
          'supported' => true,
          _ => [
              {
                'id': 1,
                'sender': 'VM-HDFCBK-S',
                'body': 'Rs 60.00 debited via UPI to SHARMA TEA STALL',
                'date': app.now
                    .add(const Duration(minutes: 1))
                    .millisecondsSinceEpoch,
              }
            ],
        });
    addTearDown(() => messenger.setMockMethodCallHandler(sms, null));

    // Off while the app starts, so the SMS arrives during the payment.
    await app.open(prefs: {'last_upi_app': 'gpay'});
    await app.tapText('Open GPay');
    expect(find.text('How much was it?'), findsOneWidget);
    final all = ProviderScope.containerOf(t.element(find.byType(AmountScreen)));
    await all.read(settingsProvider.notifier).setSmsBackup(true);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await app.settle();
    expect(find.text('₹60 · Sharma Tea Stall'), findsOneWidget);
    await app.tapText('fake shutter');
    expect(find.text('₹60 · 1 payment · Sarojini Nagar'), findsOneWidget);
  });

  testWidgets('asks for the amount later if the app was closed', (t) async {
    final app = harness(t);
    await app.open(prefs: {'last_upi_app': 'gpay'});
    await app.tapText('Open GPay');

    await app.start(); // Android closed us while the UPI app was open.
    expect(find.text('Did you pay for something?'), findsOneWidget);
    await app.tapText('Yes, paid');
    await app.type(find.byType(TextField), '45');
    await app.tapText('Save');
    await app.tapText('fake shutter');
    expect(find.text('₹45 · 1 payment · Sarojini Nagar'), findsOneWidget);
  });

  testWidgets('looks for the place again if it was missed while scanning',
      (t) async {
    final app = harness(t)
      ..place = null;
    await app.open();
    await app.scan();
    await app.type(find.byType(TextField), '40');
    app.place = 'Sarojini Nagar';
    await app.tap(find.textContaining('with GPay'));
    await app.tapText('Yes, paid');
    await app.tapText('fake shutter');
    expect(find.text('₹40 · 1 payment · Sarojini Nagar'), findsOneWidget);
  });

  testWidgets('a signed QR warns that the amount is typed again', (t) async {
    final app = harness(t)
      ..nextQr = 'upi://pay?pa=style@ybl&pn=Style%20Point&sign=abc';
    await app.open();
    await app.scan();
    expect(find.textContaining("QR is locked"), findsOneWidget);
    await app.type(find.byType(TextField), '250');
    await app.tap(find.textContaining('with GPay'));
    expect(app.upi.opened.single, 'gpay qr');
  });

  testWidgets("closing a shop doesn't open it straight away again", (t) async {
    final app = harness(t);
    await app.open();
    await app.scan();
    await app.tap(find.byType(CloseButton));
    await app.scan();
    expect(find.text('Scan to pay'), findsOneWidget);
    app.nextQr = 'upi://pay?pa=other@ybl&pn=Other%20Shop';
    await app.scan();
    expect(find.text('Other Shop'), findsOneWidget);
  });

  testWidgets('other QRs are turned away', (t) async {
    final app = harness(t)..nextQr = 'https://example.com';
    await app.open();
    await app.scan();
    expect(find.text("That's not a UPI payment QR."), findsOneWidget);
    expect(find.text('Scan to pay'), findsOneWidget);
  });

  testWidgets('split a day: untick your own, name friends, get paid back',
      (t) async {
    final app = harness(t);
    await app.open(prefs: {'my_name': 'Ankit', 'my_vpa': 'ankit@okaxis'});
    await app.payFor('250',
        tag: 'Clothes', at: DateTime(2026, 11, 28, 11, 45),
        qr: 'upi://pay?pa=style@ybl&pn=Style');
    await app.payFor('300',
        tag: 'Food', at: DateTime(2026, 11, 28, 12, 10),
        qr: 'upi://pay?pa=ramesh@paytm&pn=Ramesh');
    await app.payFor('600',
        tag: 'Chai', at: DateTime(2026, 11, 28, 13, 30),
        qr: 'upi://pay?pa=cafe@okicici&pn=Cafe');

    await app.tapText('Split this day');
    for (final name in ['Aman', 'Priya']) {
      await app.tapText('Add name');
      await app.type(find.byType(TextField), name);
      await app.tap(find.byTooltip('Add'));
    }
    await app.tap(find.widgetWithText(CheckboxListTile, 'Clothes'));
    expect(find.text('₹300 each'), findsOneWidget);
    expect(find.textContaining('₹900 between 3 people'), findsOneWidget);

    await app.tapText('Save and make the card');
    expect(find.text('₹300 each'), findsOneWidget);
    expect(find.text('Sarojini Nagar, 28 Nov'), findsOneWidget);
    expect(find.text('Pay Ankit'), findsOneWidget);
    await app.tapText('Done');

    await app.tapText('Friends');
    expect(find.text('₹600'), findsOneWidget);
    await app.tapText('Aman');
    await app.tapText('Mark paid');
    expect(find.text('has paid you back'), findsOneWidget);
    await t.tapAt(const Offset(20, 20));
    await app.settle();
    expect(find.text('All paid'), findsOneWidget);
    // Total and Priya's row.
    expect(find.text('₹300'), findsNWidgets(2));
  });

  testWidgets('split by headcount alone, without names', (t) async {
    final app = harness(t);
    await app.open(prefs: {'my_vpa': 'ankit@okaxis'});
    await app.payFor('1000', tag: 'Food');
    await app.tapText('Split this day');
    await app.tap(find.byTooltip('One more'));
    expect(find.text('₹333 each'), findsOneWidget);
    expect(find.textContaining('Your part is ₹334'), findsOneWidget);
    await app.tapText('Save and make the card');
    await app.tapText('Done');
    await app.tapText('Friends');
    expect(find.text('₹666'), findsOneWidget);
  });

  testWidgets('the day keeps its line, its people, and can be searched',
      (t) async {
    final app = harness(t);
    await app.open();
    await app.payFor('120', tag: 'Food');
    await app.tapText("How's today going?");
    await app.type(find.byType(TextField), 'Rapido to Sarojini, Aman was late');
    await app.tapText('Add name');
    await app.type(find.byType(TextField).last, 'Aman');
    await app.tap(find.byTooltip('Add'));
    await app.tapText('Save');
    expect(find.text('Rapido to Sarojini, Aman was late'), findsOneWidget);
    expect(find.text('with Aman'), findsOneWidget);

    app.now = DateTime(2026, 12, 29, 20); // A month later.
    await app.start();
    await app.tapText('My day');
    expect(find.text('Nothing yet today'), findsOneWidget);
    await app.tap(find.byTooltip('Search your days'));
    await app.type(find.byType(TextField), 'aman food');
    await app.tapText('Saturday, 28 Nov');
    expect(find.text('Saturday'), findsOneWidget);
    expect(find.text('🍜 Food'), findsOneWidget);
  });

  testWidgets('the month adds up, and leads back to its days', (t) async {
    final app = harness(t);
    await app.open();
    await app.payFor('90', tag: 'Ride', at: DateTime(2026, 10, 30, 9));
    await app.payFor('300', tag: 'Food', at: DateTime(2026, 11, 7, 13));
    await app.payFor('40', tag: 'Chai', at: DateTime(2026, 11, 28, 10));
    await app.payFor('200', tag: 'Food', at: DateTime(2026, 11, 28, 12));
    await app.tapText('Split this day');
    await app.tapText('Save and make the card');
    await app.tapText('Done');

    await app.tapText('My day');
    await app.tap(find.byTooltip('Your month'));
    expect(find.text('November'), findsOneWidget);
    expect(find.text('₹540'), findsOneWidget);
    expect(find.text('3 payments so far'), findsOneWidget);
    expect(find.text('₹500'), findsOneWidget); // Food.
    expect(find.text('₹420'), findsOneWidget); // Without the friend's half.

    await app.tap(find.byTooltip('Month before'));
    expect(find.text('October'), findsOneWidget);
    expect(find.text('1 payment'), findsOneWidget);
    expect(
        t.widget<IconButton>(find.ancestor(
            of: find.byTooltip('Month before'),
            matching: find.byType(IconButton))).onPressed,
        isNull);
    await app.tap(find.byTooltip('Month after'));
    await app.tapText('Saturday, 7 Nov');
    expect(find.text('₹300 · 1 payment · Sarojini Nagar'), findsOneWidget);
  });

  testWidgets('a payment can be added by hand to an earlier day', (t) async {
    final app = harness(t);
    await app.open();
    await app.tapText('My day');
    await t.fling(find.byType(PageView), const Offset(300, 0), 1200);
    await app.settle();
    expect(find.text('Yesterday'), findsOneWidget);
    await app.tapText('Add a payment');
    await app.type(find.widgetWithText(TextField, '0'), '40');
    await app.type(find.widgetWithText(TextField, 'Momos'), 'chai with Dev');
    await app.tapText('Save');
    expect(find.text('chai with Dev'), findsOneWidget);
    expect(find.text('₹40 · 1 payment'), findsOneWidget);
  });

  // A small phone with large text is where layouts break.
  testWidgets('every screen fits a small phone with large text', (t) async {
    final app = harness(t);
    await app.open(
        onboarded: false, size: const Size(320, 600), textScale: 1.4);
    expect(t.takeException(), isNull);
    await app.open(
        size: const Size(320, 600), textScale: 1.4,
        prefs: {'my_name': 'Ankit Kumar Sharma', 'my_vpa': 'ankitsharma.long@okhdfcbank'});
    app.upi.takesQr = false;
    await app.start();
    await app.tapText('Open GPay');
    app.upi.takesQr = true;
    await app.start(); // Leaves the "did you pay?" card on the pay screen.
    await app.tapText('No');
    await app.payFor('123456.50',
        tag: 'Food', qr: 'upi://pay?pa=a@b&pn=Shri%20Balaji%20Sweets%20And%20Restaurant');
    await app.tapText('🍜 Food');
    await app.tapText('Save');
    await app.tapText("How's today going?");
    await app.tapText('Add name');
    await app.type(find.byType(TextField).last, 'Venkatanarasimharajuvaripeta');
    await app.tap(find.byTooltip('Add'));
    await app.tapText('Save');
    await app.tapText('Split this day');
    await app.tapText('Save and make the card');
    await app.tapText('Done');
    await app.tapText('Split');
    await app.tap(find.byType(BackButton));
    await app.tap(find.byTooltip('Settings'));
    await app.tap(find.byType(BackButton));
    await app.tap(find.byTooltip('Your month'));
    await app.tap(find.byType(BackButton));
    await app.tapText('Friends');
    expect(t.takeException(), isNull);
  });
}

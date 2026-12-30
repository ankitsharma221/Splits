import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/core/database/app_database.dart';
import 'package:split_snap/core/photos/photo_store.dart';
import 'package:split_snap/core/services/backup_service.dart';
import 'package:split_snap/core/share/whatsapp.dart';
import 'package:split_snap/core/split_math.dart';
import 'package:split_snap/core/upi/upi_id.dart';
import 'package:split_snap/models/day_note.dart';
import 'package:split_snap/models/payment.dart';
import 'package:split_snap/models/split.dart';
import 'package:split_snap/models/split_member.dart';
import 'package:split_snap/providers/days_provider.dart';
import 'package:split_snap/providers/splits_provider.dart';
import 'support/harness.dart';

void main() {
  const aman = Person(name: 'Aman', phone: '+91 98765 43210');
  const priya = Person(name: 'Priya');

  group('SplitPlan', () {
    test('shares equally, counting the user', () {
      const plan = SplitPlan(total: 900, people: 3, named: [aman, priya]);
      expect(plan.equalShare, 300);
      expect(plan.myShare, 300);
      expect(plan.members.map((m) => m.amountOwed), [300, 300]);
    });

    test('keeps shares in whole rupees and never loses money', () {
      for (final total in [100.0, 1000.0, 99.5, 7.0, 12345.67]) {
        for (var people = 2; people <= 9; people++) {
          final plan = SplitPlan(total: total, people: people);
          expect(plan.equalShare % 1, 0);
          expect(plan.owedToMe + plan.myShare, closeTo(total, 1e-6));
        }
      }
    });

    test('works from a headcount when nobody is named', () {
      const plan = SplitPlan(total: 800, people: 4, named: [aman]);
      expect(plan.members.map((m) => (m.name, m.amountOwed)),
          [('Aman', 200), ('2 friends', 400)]);
    });

    test('lets one person pay more and shares the rest', () {
      final plan = SplitPlan(
          total: 900,
          people: 3,
          named: const [aman, priya],
          custom: {aman: 500});
      expect(plan.shareOf(aman), 500);
      expect(plan.shareOf(priya), 200);
      expect(plan.myShare, 200);
    });

    test('refuses shares bigger than the bill, or splitting alone', () {
      expect(
          SplitPlan(
              total: 900,
              people: 2,
              named: const [aman],
              custom: {aman: 950}).isValid,
          isFalse);
      expect(const SplitPlan(total: 900, people: 1).isValid, isFalse);
      expect(const SplitPlan(total: 0, people: 3).isValid, isFalse);
    });
  });

  test('a friend is one person across splits, matched by phone', () {
    SplitMember m(String name, double owes, {String? phone, bool paid = false}) =>
        SplitMember(splitId: 1, name: name, phone: phone, amountOwed: owes, isSettled: paid);
    final friends = groupFriends([
      m('Priya', 50),
      m('Aman', 300, phone: '9876543210'),
      m('Aman K', 200, phone: '+91 98765-43210'),
      m('Aman', 999, phone: '9876543210', paid: true),
      m('3 friends', 600),
    ]);
    expect(friends.map((f) => (f.person.name, f.owes)), [('Aman', 500), ('Priya', 50)]);
  });

  test('suggests people from the same place first', () {
    final canteen = DateTime(2026, 11, 2), office = DateTime(2026, 11, 3);
    final people = suggestPeople(
      place: 'Canteen',
      notes: [
        DayNote(day: office, people: const [priya]),
        DayNote(day: canteen, people: const [aman]),
      ],
      placeOf: (d) => d == canteen ? 'Canteen' : 'Office',
      others: const [priya, priya],
    );
    expect(people, [aman, priya]);
  });

  group('searchDays', () {
    final sat = DateTime(2026, 11, 28), sun = DateTime(2026, 11, 29);
    final payments = [
      Payment(id: 1, amount: 120, item: 'momos', locationName: 'Sarojini Nagar',
          paidAt: sat.add(const Duration(hours: 12))),
      Payment(id: 2, amount: 100, tag: PaymentTag.ride,
          paidAt: sat.add(const Duration(hours: 11))),
      Payment(id: 3, amount: 80, item: 'momos', locationName: 'Lajpat Nagar',
          paidAt: sun.add(const Duration(hours: 12))),
    ];
    final notes = {sat: DayNote(day: sat, note: 'Aman was late', people: const [priya])};
    List<DateTime> days(String q) =>
        [for (final r in searchDays(q, payments, notes)) r.day];

    test('finds days by thing, place, person or amount, newest first', () {
      expect(days('Momos'), [sun, sat]);
      expect(days('sarojini'), [sat]);
      expect(days('priya'), [sat]);
      expect(days('80'), [sun]);
      expect(days('pizza'), isEmpty);
      expect(days('  '), isEmpty);
    });

    test('needs every word, but anywhere in the same day', () {
      expect(days('aman momos'), [sat]);
      expect(days('aman lajpat'), isEmpty);
    });
  });

  test('WhatsApp numbers always get India\'s 91 exactly once', () {
    expect(whatsappNumber('98765 43210'), '919876543210');
    expect(whatsappNumber('+91 98765-43210'), '919876543210');
    expect(whatsappNumber('09876543210'), '919876543210');
    // A real mobile number that happens to start with 91.
    expect(whatsappNumber('9123456789'), '919123456789');
    expect(whatsappNumber('12345'), isNull);
    expect(whatsappNumber(null), isNull);
  });

  test('pay-me QR carries the amount only when everyone owes the same', () {
    expect(payMeUri(vpa: 'a@okaxis', name: 'Ankit S', amount: 300, note: 'Sarojini, 28 Nov'),
        'upi://pay?pa=a@okaxis&pn=Ankit%20S&am=300.00&cu=INR&tn=Sarojini%2C%2028%20Nov');
    expect(payMeUri(vpa: 'a@okaxis', name: ''), 'upi://pay?pa=a@okaxis&cu=INR');
    expect(isUpiId('9876543210@ybl'), isTrue);
    expect(isUpiId('ankit@gmail.com'), isFalse);
    expect(isUpiId('ankit'), isFalse);
  });

  group('on a real database', () {
    late Directory dir;
    final db = AppDatabase.instance;
    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      dir = Directory.systemTemp.createTempSync('splitsnap');
      await Harness.useTempStorage(dir);
    });
    tearDown(() async {
      await db.reset();
      dir.deleteSync(recursive: true);
    });

    Future<int> fill() async {
      final photo = await PhotoStore.save(onePixel);
      final payment = await db.insertPayment(Payment(
          amount: 900, payeeVpa: 'r@upi', itemPhoto: photo, paidAt: DateTime(2026, 11, 28)));
      await db.nameShop('r@upi', 'Momo stall');
      await db.saveDayNote(DayNote(
          day: DateTime(2026, 11, 28), note: 'Sarojini', people: const [aman]));
      return db.saveSplit(
          Split(amount: 900, merchant: 'Sarojini', createdAt: DateTime(2026, 11, 28)),
          [
            SplitMember(splitId: 0, name: 'Aman', phone: '9876543210', amountOwed: 300),
            SplitMember(splitId: 0, name: 'Priya', amountOwed: 300),
          ],
          [payment]);
    }

    test('a split settles when the last person pays, and reopens', () async {
      await fill();
      final members = await db.getAllMembers();
      await db.setMembersSettled([members.first.id!], true);
      expect((await db.getAllSplits()).single.isSettled, isFalse);
      await db.setMembersSettled([members.last.id!], true);
      expect((await db.getAllSplits()).single.isSettled, isTrue);
      await db.setMembersSettled([members.last.id!], false);
      expect((await db.getAllSplits()).single.isSettled, isFalse);
    });

    test('a backup brings everything back, photos included', () async {
      await fill();
      final before = jsonEncode(await db.exportAll());
      final zip = await BackupService.create();
      final photo = (await db.getAllPayments()).single.itemPhoto!;

      // A new phone.
      await db.reset();
      dir.listSync().forEach((f) => f.deleteSync(recursive: true));
      await Harness.useTempStorage(dir);
      expect(await db.getAllPayments(), isEmpty);

      await BackupService.restore(zip);
      expect(jsonEncode(await db.exportAll()), before);
      expect(await PhotoStore.read(photo), onePixel);
      expect((await db.getAllPayments()).single.nickname, 'Momo stall');
    });

    test('a bad backup changes nothing', () async {
      await fill();
      final before = jsonEncode(await db.exportAll());
      final broken = ZipEncoder().encodeBytes(Archive()
        ..addFile(ArchiveFile.string('splitsnap.json', jsonEncode({
          'format': 1,
          'tables': {'payments': [{'id': 1, 'no_such_column': 1}]},
        }))));
      await expectLater(BackupService.restore(broken), throwsA(anything));
      await expectLater(
          BackupService.restore(utf8.encode('not a zip')), throwsA(isA<BackupException>()));
      expect(jsonEncode(await db.exportAll()), before);
    });
  });
}

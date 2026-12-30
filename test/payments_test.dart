import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:split_snap/core/database/app_database.dart';
import 'package:split_snap/models/day_story.dart';
import 'package:split_snap/models/payment.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';

void main() {
  Payment at(int hour, double amount,
          {String? place, PaymentStatus status = PaymentStatus.paid, int day = 28}) =>
      Payment(
        amount: amount,
        locationName: place,
        status: status,
        paidAt: DateTime(2026, 11, day, hour),
      );

  group('DayStory', () {
    test('tells one day in order and adds it up', () {
      final story = DayStory.from(DateTime(2026, 11, 28, 23, 59), [
        at(16, 80),
        at(11, 100),
        at(12, 120),
        at(12, 999, day: 27),
        at(12, 999, day: 29),
      ]);
      expect(story.payments.map((p) => p.amount), [100, 120, 80]);
      expect(story.total, 300);
    });

    test('leaves out payments that were never confirmed', () {
      final story = DayStory.from(
          DateTime(2026, 11, 28), [at(9, 50, status: PaymentStatus.started)]);
      expect(story.isEmpty, isTrue);
    });

    test('is named after the place most payments happened at', () {
      final story = DayStory.from(DateTime(2026, 11, 28), [
        at(9, 1, place: 'Home'),
        at(10, 1, place: 'Sarojini Nagar'),
        at(11, 1),
        at(12, 1, place: 'Sarojini Nagar'),
      ]);
      expect(story.mainPlace, 'Sarojini Nagar');
      expect(DayStory.from(DateTime(2026, 11, 28), [at(9, 1)]).mainPlace, isNull);
    });
  });

  group('Payment', () {
    test('is titled by what was bought, then the tag, then the shop', () {
      Payment make({String? item, PaymentTag? tag, String? name}) => Payment(
          amount: 1, item: item, tag: tag, payeeName: name,
          payeeVpa: 'momo@upi', paidAt: DateTime(2026));
      expect(make(item: 'momos', tag: PaymentTag.food, name: 'Ramesh').title, 'momos');
      expect(make(tag: PaymentTag.food, name: 'Ramesh').title, 'Food');
      expect(make(name: 'Ramesh').title, 'Ramesh');
      expect(make().title, 'momo');
    });
  });

  group('payments table', () {
    late Directory dir;
    late String path;
    setUp(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      dir = Directory.systemTemp.createTempSync('splitsnap');
      path = p.join(dir.path, 'test.db');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    test('survives a save and load unchanged', () async {
      final db = await AppDatabase.instance.open(path);
      final payment = Payment(
        amount: 120.5, payeeName: 'Ramesh', payeeVpa: 'r@upi', item: 'momos',
        tag: PaymentTag.food, latitude: 28.57, longitude: 77.19,
        locationName: 'Sarojini Nagar', shopPhoto: 's.jpg', itemPhoto: 'i.jpg',
        status: PaymentStatus.started, source: PaymentSource.scan,
        paidAt: DateTime(2026, 11, 28, 12, 10),
      );
      final id = await db.insert('payments', payment.toMap());
      final loaded = Payment.fromMap((await db.query('payments')).single);
      expect(loaded.toMap(), {...payment.toMap(), 'id': id});
      await db.close();
    });

    test('is added to an existing install without losing its splits', () async {
      // The schema shipped as version 1.
      final old = await openDatabase(path, version: 1, onCreate: (db, _) async {
        await db.execute('''CREATE TABLE splits (
          id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL,
          merchant TEXT NOT NULL, bank_name TEXT, upi_ref TEXT, note TEXT,
          category TEXT, latitude REAL, longitude REAL, location_name TEXT,
          wifi_name TEXT, photo_path TEXT, is_complete INTEGER NOT NULL DEFAULT 0,
          is_settled INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL)''');
      });
      final splitId = await old.insert('splits', {
        'amount': 450.0, 'merchant': 'Swiggy',
        'created_at': DateTime(2026, 11, 1).toIso8601String(),
      });
      await old.close();

      final db = await AppDatabase.instance.open(path);
      expect((await db.query('splits')).single['merchant'], 'Swiggy');
      await db.insert('payments', {
        ...at(12, 450).toMap(),
        'split_id': splitId,
      });

      // Deleting a split must not delete the memory of the payment.
      await db.delete('splits');
      expect((await db.query('payments')).single['split_id'], isNull);
      await db.close();
    });
  });
}

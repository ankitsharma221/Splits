import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/core/services/reminder_service.dart';
import 'package:split_snap/core/services/sms_backup.dart';
import 'package:split_snap/models/payment.dart';

void main() {
  group('planSmsBackup', () {
    BankSms sms(int id, double amount, int minute, {String to = 'SWIGGY'}) =>
        BankSms(
          id: id,
          sender: 'VM-HDFCBK-S',
          body: 'Rs $amount debited via UPI to $to',
          receivedAt: DateTime(2026, 11, 28, 13, minute),
        );
    Payment scanned(int id, double amount, int minute, {int? smsId}) => Payment(
        id: id, amount: amount, smsId: smsId,
        paidAt: DateTime(2026, 11, 28, 13, minute));

    test('adds a payment the user forgot to scan', () {
      final plan = planSmsBackup([sms(1, 600, 30, to: 'BLUE TOKAI')], []);
      final p = plan.toAdd.single;
      expect(p.amount, 600);
      expect(p.payeeName, 'Blue Tokai');
      expect(p.source, PaymentSource.sms);
      expect(p.paidAt, DateTime(2026, 11, 28, 13, 30));
    });

    test('recognises a payment that was scanned', () {
      final plan = planSmsBackup([sms(1, 600, 31)], [scanned(7, 600, 30)]);
      expect(plan.toAdd, isEmpty);
      expect(plan.matched, {7: 1});
    });

    test('keeps two equal payments apart', () {
      final plan = planSmsBackup(
          [sms(1, 20, 1), sms(2, 20, 5)], [scanned(7, 20, 0)]);
      expect(plan.matched, {7: 1});
      expect(plan.toAdd.single.smsId, 2);
    });

    test('does not match a different amount or a payment hours apart', () {
      final plan = planSmsBackup(
          [sms(1, 600, 59)], [scanned(7, 601, 58), scanned(8, 600, 0)]);
      expect(plan.matched, isEmpty);
      expect(plan.toAdd, hasLength(1));
    });

    test("fills in the amount the user hasn't typed yet", () {
      Payment opened(int id, int minute) => Payment(
          id: id, amount: 0, status: PaymentStatus.started,
          paidAt: DateTime(2026, 11, 28, 13, minute));
      final plan = planSmsBackup(
          [sms(1, 60, 32, to: 'SHARMA TEA'), sms(2, 20, 33)],
          [opened(7, 30), scanned(8, 20, 33)]);
      expect(plan.matched, {7: 1, 8: 2});
      expect(plan.toAdd, isEmpty);
      expect(plan.filled.keys, [7]);
      expect(plan.filled[7]!.amount, 60);
      expect(plan.filled[7]!.payeeName, 'Sharma Tea');
    });

    test('never handles the same SMS twice', () {
      final plan =
          planSmsBackup([sms(1, 600, 30)], [scanned(7, 600, 30, smsId: 1)]);
      expect(plan.toAdd, isEmpty);
      expect(plan.matched, isEmpty);
    });
  });

  group('nightsToRemind', () {
    List<DateTime> nights({
      int hour = 18, bool paid = true, bool told = false, bool sms = false,
    }) =>
        nightsToRemind(
          now: DateTime(2026, 11, 28, hour),
          time: const TimeOfDay(hour: 21, minute: 30),
          paidToday: paid, toldToday: told, smsBackup: sms,
        );

    test('reminds tonight, and only if something was paid', () {
      expect(nights(), [DateTime(2026, 11, 28, 21, 30)]);
      expect(nights(paid: false), isEmpty);
    });

    test('stays quiet once the day has its line, or the time has passed', () {
      expect(nights(told: true), isEmpty);
      expect(nights(hour: 22), isEmpty);
    });

    test('books the coming week when SMS may add payments later', () {
      final booked = nights(paid: false, sms: true);
      expect(booked, hasLength(7));
      expect(booked.first, DateTime(2026, 11, 28, 21, 30));
      expect(booked.last, DateTime(2026, 12, 4, 21, 30));
    });
  });
}

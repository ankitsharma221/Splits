import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/models/split.dart';
import 'package:split_snap/models/split_member.dart';

void main() {
  group('Models & Logic Test Suite', () {
    test('Split model serialization and copyWith', () {
      final now = DateTime(2026, 11, 3, 10, 30);
      final split = Split(
        id: 1,
        amount: 850.0,
        merchant: 'Blue Tokai',
        bankName: 'HDFC',
        upiRef: '123456789012',
        note: 'Team coffee',
        category: 'Food',
        latitude: 12.9716,
        longitude: 77.5946,
        locationName: 'Indiranagar, Bangalore',
        wifiName: 'BlueTokai_Guest',
        photoPath: '/storage/receipt.jpg',
        isComplete: true,
        isSettled: false,
        createdAt: now,
      );

      final map = split.toMap();
      expect(map['id'], 1);
      expect(map['amount'], 850.0);
      expect(map['merchant'], 'Blue Tokai');
      expect(map['is_complete'], 1);
      expect(map['is_settled'], 0);

      final fromMap = Split.fromMap(map);
      expect(fromMap.id, 1);
      expect(fromMap.amount, 850.0);
      expect(fromMap.locationName, 'Indiranagar, Bangalore');
      expect(fromMap.wifiName, 'BlueTokai_Guest');

      final updated = split.copyWith(isSettled: true, amount: 900.0);
      expect(updated.isSettled, isTrue);
      expect(updated.amount, 900.0);
      expect(updated.merchant, 'Blue Tokai');
    });

    test('SplitMember model serialization and calculations', () {
      final member = SplitMember(
        id: 10,
        splitId: 1,
        name: 'Rahul',
        phone: '9876543210',
        amountOwed: 283.33,
        isSettled: false,
      );

      final map = member.toMap();
      expect(map['id'], 10);
      expect(map['split_id'], 1);
      expect(map['name'], 'Rahul');
      expect(map['amount_owed'], 283.33);
      expect(map['is_settled'], 0);

      final fromMap = SplitMember.fromMap(map);
      expect(fromMap.name, 'Rahul');
      expect(fromMap.amountOwed, 283.33);
      expect(fromMap.isSettled, isFalse);

      final settledMember = member.copyWith(isSettled: true);
      expect(settledMember.isSettled, isTrue);
    });

    test('Equal split division calculations', () {
      const totalAmount = 1000.0;
      final friends = ['Ankit', 'Rahul', 'Priya', 'Amit'];
      final share = totalAmount / friends.length;

      expect(share, 250.0);

      final members = friends
          .map((f) => SplitMember(
                splitId: 1,
                name: f,
                amountOwed: share,
              ))
          .toList();

      final totalOwed = members.fold<double>(
          0.0, (sum, member) => sum + member.amountOwed);
      expect(totalOwed, totalAmount);
    });
  });
}

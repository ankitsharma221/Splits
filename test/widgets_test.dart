import 'package:flutter/material.dart' hide Split;
import 'package:flutter_test/flutter_test.dart';
import 'package:split_snap/models/split.dart';
import 'package:split_snap/widgets/summary_card.dart';
import 'package:split_snap/widgets/split_card.dart';
import 'package:split_snap/widgets/info_row.dart';

void main() {
  group('UI Widgets Test Suite', () {
    testWidgets('SummaryCard renders correct amounts and stats',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SummaryCard(
              totalOwed: 3450.0,
              totalSplits: 5,
              pendingSplits: 2,
            ),
          ),
        ),
      );

      expect(find.text('TOTAL OWED TO YOU'), findsOneWidget);
      expect(find.text('3450'), findsOneWidget);
      expect(find.text('2 Unsettled'), findsOneWidget);
      expect(find.text('5 total tracked payments'), findsOneWidget);
    });

    testWidgets('SplitCard renders merchant, amount, category and status',
        (tester) async {
      final split = Split(
        id: 1,
        amount: 1200.0,
        merchant: 'Third Wave Coffee',
        category: 'Food',
        locationName: 'Koramangala, Bangalore',
        note: 'Cold brew and croissant',
        isComplete: true,
        isSettled: false,
        createdAt: DateTime(2026, 11, 3, 14, 15),
      );

      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SplitCard(
              split: split,
              onTap: () {
                tapped = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('Third Wave Coffee'), findsOneWidget);
      expect(find.text('₹1200'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Koramangala, Bangalore'), findsOneWidget);
      expect(find.text('🍕'), findsOneWidget);

      await tester.tap(find.byType(SplitCard));
      expect(tapped, isTrue);
    });

    testWidgets('InfoRow renders icon, label and value', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: InfoRow(
              icon: '📍',
              label: 'Location',
              value: 'Indiranagar 100ft Road',
            ),
          ),
        ),
      );

      expect(find.text('📍'), findsOneWidget);
      expect(find.text('Location'), findsOneWidget);
      expect(find.text('Indiranagar 100ft Road'), findsOneWidget);
    });
  });
}

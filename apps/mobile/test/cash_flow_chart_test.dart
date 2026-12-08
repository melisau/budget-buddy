import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr'));

  testWidgets('the one-month view labels every day and scrolls sideways', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final days = [
      for (var d = 1; d <= 30; d++)
        {
          'date': '2026-11-${'$d'.padLeft(2, '0')}',
          'income': d * 10,
          'expense': d * 5,
        },
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: CashFlowChart(days, daily: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Labels for days the old every-fifth-day rule hid are built too.
    for (final day in ['1', '2', '3', '7', '30']) {
      expect(find.text(day, skipOffstage: false), findsOneWidget);
    }
    expect(find.byType(SingleChildScrollView), findsOneWidget);
  });
}

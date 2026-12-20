import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/overview.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr'));

  test('one date a week is labeled on a day-by-day chart', () {
    expect(
      [for (var d = 1; d <= 31; d++) d]
          .where((d) => isWeekTick('2026-12-${'$d'.padLeft(2, '0')}')),
      [1, 8, 15, 22, 29],
    );
    expect(isWeekTick('not a date'), isFalse);
  });

  testWidgets(
    'the one-month view fits the card with a price axis and weekly dates',
    (tester) async {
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
      expect(tester.takeException(), isNull);

      // Dates once a week, not every day.
      for (final day in ['1 Kas', '8 Kas', '15 Kas', '22 Kas', '29 Kas']) {
        expect(find.text(day), findsOneWidget);
      }
      for (final day in ['2', '7', '2 Kas', '30 Kas']) {
        expect(find.text(day), findsNothing);
      }
      // The price axis starts at zero, and nothing scrolls sideways.
      expect(find.text('0'), findsOneWidget);
      expect(find.byType(SingleChildScrollView), findsNothing);
    },
  );

  testWidgets('income and expenses are drawn as two lines, not bars', (
    tester,
  ) async {
    final months = [
      for (var m = 7; m <= 12; m++)
        {
          'month': '2026-${'$m'.padLeft(2, '0')}',
          'income': m * 100,
          'expense': m * 60,
        },
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: CashFlowChart(months)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.byType(BarChart), findsNothing);
    final chart = tester.widget<LineChart>(find.byType(LineChart));
    expect(chart.data.lineBarsData, hasLength(2));
    expect(chart.data.lineBarsData.map((line) => line.spots.map((s) => s.y)), [
      [700, 800, 900, 1000, 1100, 1200],
      [420, 480, 540, 600, 660, 720],
    ]);
  });

  testWidgets(
    'one huge day compresses the amount axis and entries show as bars',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final days = [
        for (var d = 1; d <= 31; d++)
          {
            'date': '2026-12-${'$d'.padLeft(2, '0')}',
            'income': d == 8 ? 7000000 : (d == 1 ? 300000 : 0),
            'expense': d % 3 == 0 ? 400 + d * 10 : 0,
            'count': d % 3 == 0 ? 2 : (d == 1 || d == 8 ? 1 : 0),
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
      expect(tester.takeException(), isNull);

      final chart = tester.widget<LineChart>(find.byType(LineChart));
      // Log scale: 7 million sits at about 7, a few hundred at about 2.6.
      expect(chart.data.maxY, 7);
      expect(chart.data.lineBarsData[0].spots[7].y, closeTo(6.845, 0.01));
      expect(chart.data.lineBarsData[1].spots[2].y, greaterThan(2.5));
      for (final line in chart.data.lineBarsData) {
        expect(line.belowBarData.show, isTrue);
        expect(line.belowBarData.gradient, isNotNull);
      }
      expect(find.textContaining('ölçek sıkıştırıldı'), findsOneWidget);

      final bars = tester.widget<BarChart>(find.byType(BarChart));
      expect(bars.data.barGroups, hasLength(31));
      expect(bars.data.barGroups[2].barRods.single.toY, 2);
      expect(find.text('İşlem sayısı'), findsWidgets);
    },
  );

  testWidgets('an older server without counts draws no bars', (tester) async {
    final days = [
      for (var d = 1; d <= 30; d++)
        {'date': '2026-11-${'$d'.padLeft(2, '0')}', 'income': d, 'expense': d},
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(body: CashFlowChart(days, daily: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(BarChart), findsNothing);
    expect(find.textContaining('ölçek sıkıştırıldı'), findsNothing);
  });
}

import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/analytics.dart';
import 'package:budgetbuddy/features/assistant.dart';
import 'package:budgetbuddy/features/category_rules.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Map<String, dynamic> analyticsData(int period) => {
  'filters': {'currency': 'TRY', 'period': period, 'month': '2026-11'},
  'series': {
    'granularity': period == 1 ? 'day' : 'month',
    'points': [
      for (var i = 1; i <= (period == 1 ? 30 : period); i++)
        {
          'start': period == 1
              ? '2026-11-${'$i'.padLeft(2, '0')}'
              : '2026-${'$i'.padLeft(2, '0')}-01',
          'end': '2026-11-30',
          'income': i == 1 ? 42000 : 0,
          'expense': (i * 137) % 900,
        },
    ],
  },
  'overview': {
    'income': 42000,
    'expense': 13000,
    'net': 29000,
    'savingsRate': .69,
    'toDate': {'income': 42000, 'expense': 13000},
    'previous': {'income': 40000, 'expense': 15000},
    'days': 30,
    'dailyExpense': 433,
    'transactions': 31,
    'highest': {'date': '2026-11-02', 'amount': 900},
    'categories': [
      for (final (i, n) in const [
        'Housing',
        'Groceries',
        'Dining',
        'Transport',
        'Health',
        'Travel',
        'Gifts',
      ].indexed)
        {
          'name': n,
          'amount': 5000 - i * 600,
          'share': .2,
          'previous': 3000,
          'count': 3,
        },
    ],
    'weekdays': [
      for (var i = 0; i < 7; i++) {'total': i * 10, 'average': i * 10},
    ],
    'pace': [
      for (var i = 0; i < 30; i++)
        {'current': i < 20 ? i * 400 : null, 'previous': i * 450},
    ],
    'topExpenses': [
      {
        'id': 'x',
        'title': 'Kira',
        'category': 'Housing',
        'amount': 15000,
        'date': '2026-11-02',
      },
    ],
  },
};

void main() {
  Future<void> pump(WidgetTester tester, Widget screen) async {
    await initializeDateFormatting('tr_TR');
    tester.view.physicalSize = const Size(360, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pageProvider.overrideWith((ref, path) async {
            if (path.startsWith('analytics')) {
              return analyticsData(path.contains('period=12') ? 12 : 1);
            }
            return {
              'rules': <Map<String, dynamic>>[],
              'categories': [
                {'id': 'g', 'name': 'Groceries', 'type': 'expense'},
              ],
            };
          }),
        ],
        child: MaterialApp(theme: buildTheme(), home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('helpers', () {
    expect(shiftMonth('2026-01', -1), '2025-12');
    expect(changeFrom(120, 100), closeTo(.2, 1e-9));
    expect(changeFrom(100, 0), isNull);
    expect(changeFrom(5000, 100), isNull);
  });

  testWidgets('one month is shown day by day and the period can change', (
    tester,
  ) async {
    await pump(tester, const AnalyticsScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('Gün gün'), findsOneWidget);
    // One date a week instead of every day.
    expect(find.text('8 Kas'), findsWidgets);
    expect(find.text('9 Kas'), findsNothing);
    await tester.tap(find.text('12 ay'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Gün gün'), findsNothing);
  });

  testWidgets('a new rule starts with the example', (tester) async {
    await pump(tester, const CategoryRulesScreen());
    await tester.tap(find.text('Kural ekle'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Migros'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.byType(ChoiceChip)).selected, isTrue);
  });

  testWidgets('the assistant offers questions to tap', (tester) async {
    await pump(tester, const AssistantScreen());
    expect(find.text('Nerede fazla harcıyorum?'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(4));
  });
}

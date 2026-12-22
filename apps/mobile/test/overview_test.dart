import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/analytics.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/data.dart';
import 'package:budgetbuddy/features/overview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'analytics_screen_test.dart' show analyticsData;

final overviewData = <String, dynamic>{
  'filters': {'currency': 'TRY'},
  'summary': {
    'balance': 1234567.89,
    'income': 48500,
    'expenses': 34737,
    'savingsRate': 28.4,
  },
  'categories': [
    for (final (n, v) in [
      ('Housing', 15000),
      ('Shopping', 8284),
      ('Subscriptions', 4000),
    ])
      <String, dynamic>{'name': n, 'value': v},
  ],
  'recent': [
    <String, dynamic>{
      'title': 'Migros Şişli',
      'transaction_date': '2026-11-28',
      'amount': 640,
      'type': 'expense',
    },
  ],
  'cashFlow': [
    for (final (m, i, e) in [
      ('2026-06', 40000, 30000),
      ('2026-07', 41000, 28000),
      ('2026-08', 46000, 33000),
      ('2026-09', 42000, 31000),
      ('2026-10', 43000, 29000),
      ('2026-11', 48500, 34737),
    ])
      <String, dynamic>{'month': m, 'income': i, 'expense': e},
  ],
};

void main() {
  Future<void> pump(WidgetTester tester, Widget screen) async {
    await initializeDateFormatting('tr_TR');
    tester.view.physicalSize = const Size(350, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardProvider.overrideWith((ref) async => overviewData),
          cachedDashboardProvider.overrideWith((ref) async => null),
          pageProvider.overrideWith(
            (ref, path) async => path.startsWith('analytics')
                ? {
                    ...analyticsData(1),
                    'filters': {
                      'currency': path.contains('currency=EUR') ? 'EUR' : 'TRY',
                      'period': 1,
                      'month': '2026-11',
                      'accounts': [
                        <String, dynamic>{
                          'id': 'e',
                          'name': 'Euro hesabı',
                          'currency': 'EUR',
                        },
                      ],
                      'familyGroups': <Map<String, dynamic>>[],
                      'currencies': ['TRY', 'EUR'],
                    },
                  }
                : {'reminders': <Map<String, dynamic>>[]},
          ),
        ],
        child: MaterialApp(theme: buildTheme(), home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('overview fits a small phone', (tester) async {
    await pump(tester, const OverviewScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('%28'), findsOneWidget);
    expect(find.text('Migros Şişli'), findsOneWidget);
    expect(find.text('Konut'), findsOneWidget);
    // The same arrows as in the transaction rows: in is down, out is up.
    expect(find.byIcon(Icons.south_west), findsOneWidget);
    expect(find.byIcon(Icons.north_east), findsOneWidget);
  });

  testWidgets('analytics: account picks its currency, table opens', (
    tester,
  ) async {
    await pump(tester, const AnalyticsScreen());
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Euro hesabı · EUR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uygula'));
    await tester.pumpAndSettle();
    expect(find.text('Kişisel · Euro hesabı · EUR'), findsOneWidget);
    await tester.tap(find.text('Tablo olarak göster'));
    await tester.pumpAndSettle();
    expect(find.textContaining('+42.000,00'), findsNothing);
    expect(find.textContaining('1 Kasım'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an optional date can be removed', (tester) async {
    Map<String, dynamic>? sent;
    await pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showFormSheet(
              context,
              title: 'x',
              fields: const [
                FieldSpec(
                  'deadline',
                  'Tarih',
                  kind: FieldKind.date,
                  required: false,
                  initial: '2027-01-01',
                ),
              ],
              onSubmit: (v) async => sent = v,
            ),
            child: const Text('aç'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tarihi kaldır'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(sent, isNotNull);
    expect(sent!['deadline'], isNull);
  });
}

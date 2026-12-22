import 'package:budgetbuddy/core/api.dart';
import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/data.dart';
import 'package:budgetbuddy/features/transactions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Map<String, dynamic> _row(String title, String date, String type) => {
  'id': title,
  'title': title,
  'type': type,
  'amount': 100,
  'currency': 'TRY',
  'category': 'Groceries',
  'categoryId': 'c',
  'accountName': 'Nakit',
  'accountId': 'a',
  'transactionDate': date,
};

class _Api extends Fake implements Api {
  final paths = <String>[];

  @override
  Future<Map<String, dynamic>> get(String path) async {
    paths.add(path);
    return {
      'transactions': [_row('Süzülen', '2020-05-04', 'expense')],
      'nextCursor': null,
    };
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  test('a day heading reads like a person would say it', () {
    final now = DateTime(2026, 12, 23, 0, 30);
    expect(dayHeading('2026-12-23', now), 'Bugün');
    expect(dayHeading('2026-12-22', now), 'Dün');
    expect(dayHeading('2026-12-12', now), '12 Aralık');
    expect(dayHeading('2025-12-12', now), '12 Aralık 2025');
  });

  test('the page path carries only the chosen filters', () {
    expect(transactionPagePath(), 'transactions?limit=50');
    expect(
      transactionPagePath(filter: {'type': 'income', 'from': '2026-12-01'}),
      'transactions?limit=50&type=income&from=2026-12-01',
    );
  });

  testWidgets('filters are asked from the server and can be cleared', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          transactionsProvider.overrideWith(
            (ref) async => <String, dynamic>{
              'transactions': [
                _row('Market', '2020-05-04', 'expense'),
                _row('Manav', '2020-05-04', 'expense'),
                _row('Maaş', '2020-05-01', 'income'),
              ],
              'nextCursor': null,
              'accounts': <Map<String, dynamic>>[
                {'id': 'a', 'name': 'Nakit', 'currency': 'TRY'},
              ],
              'categories': <Map<String, dynamic>>[
                {'id': 'c', 'name': 'Groceries', 'type': 'expense'},
              ],
            },
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const TransactionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // One heading for the two entries of the same day, and the account name.
    expect(find.text('4 Mayıs 2020'), findsOneWidget);
    expect(find.text('1 Mayıs 2020'), findsOneWidget);
    expect(find.textContaining(' · Nakit'), findsNWidgets(3));

    await tester.tap(find.byTooltip('Filtreler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tüm türler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gider').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sonuçları göster'));
    await tester.pumpAndSettle();
    expect(api.paths, ['transactions?limit=50&type=expense']);
    expect(find.text('Süzülen'), findsOneWidget);
    expect(find.text('Maaş'), findsNothing);
    expect(find.text('1 filtre etkin'), findsOneWidget);

    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Maaş'), findsOneWidget);
    expect(find.text('Süzülen'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a filtered list is loaded again after a change', (tester) async {
    tester.view.physicalSize = const Size(375, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api();
    final container = ProviderContainer(
      overrides: [
        apiProvider.overrideWithValue(api),
        transactionsProvider.overrideWith(
          (ref) async => <String, dynamic>{
            'transactions': <Map<String, dynamic>>[],
            'nextCursor': null,
            'accounts': <Map<String, dynamic>>[],
            'categories': <Map<String, dynamic>>[],
          },
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildTheme(),
          home: const TransactionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'süz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Süzülen'), findsOneWidget);
    container.invalidate(transactionsProvider);
    await tester.pumpAndSettle();
    expect(api.paths, hasLength(2));
    expect(find.text('Süzülen'), findsOneWidget);
  });
}

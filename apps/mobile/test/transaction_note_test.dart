import 'package:budgetbuddy/core/api.dart';
import 'package:budgetbuddy/features/data.dart';
import 'package:budgetbuddy/features/transactions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _Api extends Fake implements Api {
  List<dynamic>? sent;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #patch) return super.noSuchMethod(invocation);
    sent = invocation.positionalArguments;
    return Future<Map<String, dynamic>>.value({});
  }
}

void main() {
  for (final (typed, expected) in [('Yeni not ', 'Yeni not'), ('', '')]) {
    testWidgets('the note is shown, changed and sent: "$expected"', (
      tester,
    ) async {
      await initializeDateFormatting('tr_TR');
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
                'transactions': <Map<String, dynamic>>[],
                'accounts': <Map<String, dynamic>>[
                  {'id': 'a', 'name': 'Dolar', 'currency': 'USD'},
                ],
                'categories': <Map<String, dynamic>>[
                  {'id': 'c', 'name': 'Groceries', 'type': 'expense'},
                ],
              },
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showEditTransaction(context, {
                    'id': 't',
                    'type': 'expense',
                    'amount': 12.5,
                    'title': 'Market',
                    'categoryId': 'c',
                    'accountId': 'a',
                    'transactionDate': '2026-12-01',
                    'note': 'Eski not',
                  }),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Eski not'), findsOneWidget);
      expect(find.text(r'$ '), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Eski not'),
        typed,
      );
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(api.sent?[0], 'transactions/t');
      expect((api.sent?[1] as Map)['note'], expected);
      expect(tester.takeException(), isNull);
    });
  }
}

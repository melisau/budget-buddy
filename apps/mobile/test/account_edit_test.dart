import 'package:budgetbuddy/core/api.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/data.dart';
import 'package:budgetbuddy/features/finance_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _Api extends Fake implements Api {
  Object? sent;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #patch && invocation.memberName != #post) {
      return super.noSuchMethod(invocation);
    }
    sent = invocation.positionalArguments;
    return Future<Map<String, dynamic>>.value({});
  }
}

void main() {
  Future<_Api> open(
    WidgetTester tester, {
    bool second = false,
    String item = 'Düzenle',
  }) async {
    await initializeDateFormatting('tr_TR');
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          pageProvider.overrideWith(
            (ref, path) async => {
              'accounts': [
                <String, dynamic>{
                  'id': 'cash',
                  'name': 'Cash wallet',
                  'type': 'cash',
                  'currency': 'TRY',
                  'initialBalance': 750.5,
                  'balance': 500.5,
                  'archivedAt': null,
                },
                if (second)
                  <String, dynamic>{
                    'id': 'usd',
                    'name': 'Dollar',
                    'type': 'cash',
                    'currency': 'USD',
                    'initialBalance': 0,
                    'balance': 0,
                    'archivedAt': null,
                  },
              ],
            },
          ),
        ],
        child: const MaterialApp(home: AccountsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    if (second) return api;
    await tester.tap(find.byTooltip('Hesap işlemleri'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('the opening balance can be changed', (tester) async {
    final api = await open(tester);
    expect(find.text('750,5'), findsOneWidget);
    expect(find.textContaining('kayıtlı işlemler'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '1.250,75');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(api.sent, [
      'accounts/cash',
      {'name': 'Cash wallet', 'initialBalance': 1250.75},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the total is shown per currency, balances on the right', (
    tester,
  ) async {
    await open(tester, second: true);
    expect(find.text('Toplam bakiye'), findsOneWidget);
    // Once in the total, once on the account.
    expect(find.textContaining('500,50'), findsNWidgets(2));
    expect(find.textContaining('2 aktif hesapta'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a debt may be below zero, an empty field is refused', (
    tester,
  ) async {
    final api = await open(tester);
    final field = find.byType(TextFormField).last;
    await tester.enterText(field, '');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(api.sent, isNull);
    await tester.enterText(field, '-200');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect((api.sent! as List)[1], containsPair('initialBalance', -200));
  });

  testWidgets('a transfer can move the full balance to another currency', (
    tester,
  ) async {
    final api = await open(tester, second: true);
    await tester.tap(find.text('Hesaplar arası transfer'));
    await tester.pumpAndSettle();
    expect(find.text('Tüm bakiyeyi aktar'), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cash wallet (TRY)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dollar (USD)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tüm bakiyeyi aktar'));
    await tester.enterText(find.byType(TextFormField).last, '12');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    final body = (api.sent! as List)[1] as Map;
    expect(body['amount'], 500.5);
    expect(body['receivedAmount'], 12);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the remaining amount records the difference after a preview', (
    tester,
  ) async {
    final api = await open(tester, item: 'Bakiyeyi düzelt');
    expect(find.textContaining('Uygulamadaki bakiye'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '490');
    await tester.pump();
    expect(
      find.textContaining('Diğer giderler olarak kaydedilecek'),
      findsOneWidget,
    );
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(api.sent, [
      'accounts/cash/adjust',
      {'actualBalance': 490, 'expectedBalance': 500.5},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a matching amount saves nothing', (
    tester,
  ) async {
    final api = await open(tester, item: 'Bakiyeyi düzelt');
    final field = find.byType(TextField).last;
    await tester.enterText(field, '500,5');
    await tester.pump();
    expect(find.textContaining('Bakiye zaten tutuyor'), findsOneWidget);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(api.sent, isNull);
  });

  test('balanceAdjustment rounds to cents', () {
    expect(balanceAdjustment(300, 290), (expense: true, amount: 10));
    expect(balanceAdjustment(300, 320.25), (expense: false, amount: 20.25));
    expect(balanceAdjustment(0.1 + 0.2, 0.3), isNull);
  });
}

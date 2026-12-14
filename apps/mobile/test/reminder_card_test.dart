import 'package:budgetbuddy/core/api.dart';
import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/data.dart';
import 'package:budgetbuddy/features/reminders.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _Api extends Api {
  Map<String, dynamic>? sent;

  @override
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    String? requestId,
  }) async {
    sent = body;
    return {};
  }
}

void main() {
  for (final (answer, confirm, paid) in [
    ('Ödedim', 'Evet, kaydet', true),
    ('Bu sefer ödemedim', 'Evet, atla', false),
  ]) {
    testWidgets('"$answer" can be chosen and is sent', (tester) async {
      await initializeDateFormatting('tr_TR');
      tester.view.physicalSize = const Size(340, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _Api();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiProvider.overrideWithValue(api),
            pageProvider.overrideWith(
              (ref, path) async => {
                'reminders': [
                  {
                    'id': 'r',
                    'title': 'Claude',
                    'amount': 1000,
                    'type': 'expense',
                    'currency': 'TRY',
                    'nextDate': '2026-12-01',
                  },
                ],
              },
            ),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            home: Scaffold(body: ListView(children: const [DueReminders()])),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      await tester.tap(find.text(confirm));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(api.sent, {'date': '2026-12-01', 'paid': paid});
    });
  }

  testWidgets('before the payment date the card only says it is coming', (
    tester,
  ) async {
    await initializeDateFormatting('tr_TR');
    tester.view.physicalSize = const Size(340, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final tomorrow = isoDate(DateTime(now.year, now.month, now.day + 1));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(_Api()),
          pageProvider.overrideWith(
            (ref, path) async => {
              'reminders': [
                {
                  'id': 'r',
                  'title': 'Amazon Prime',
                  'amount': 69.9,
                  'type': 'expense',
                  'currency': 'TRY',
                  'nextDate': tomorrow,
                },
              ],
            },
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(body: ListView(children: const [DueReminders()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ödedim'), findsNothing);
    expect(find.text('Bu sefer ödemedim'), findsNothing);
    expect(
      find.text('Ödeme günü geldiğinde ödenip ödenmediğini sana soracağız.'),
      findsOneWidget,
    );
  });

  test('paid or not is asked only from the payment date on', () {
    final today = DateTime(2026, 12, 14, 15, 30);
    expect(canSettleNow('2026-12-15', today), isFalse);
    expect(canSettleNow('2026-12-14', today), isTrue);
    expect(canSettleNow('2026-12-10', today), isTrue);
  });
}

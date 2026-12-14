import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/brand_badge.dart';
import 'package:budgetbuddy/features/brand_icons.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/family_shared.dart';
import 'package:budgetbuddy/features/goals.dart';
import 'package:budgetbuddy/features/plan_math.dart';
import 'package:budgetbuddy/features/recurring.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Item _item(String title, String type, num amount, {bool active = true}) => {
  'id': title,
  'kind': 'regular',
  'type': type,
  'title': title,
  'amount': amount,
  'monthlyAmount': amount,
  'frequency': 'monthly',
  'startDate': '2026-01-01',
  'nextDate': '2099-12-23',
  'active': active,
  'reminderDays': null,
  'categoryName': title == 'Claude' ? 'Subscriptions' : 'Housing',
};

final _data = <String, dynamic>{
  'available': true,
  'currency': 'TRY',
  'items': [
    _item('Claude', 'expense', 1000),
    _item('Kira', 'expense', 15000),
    _item('Çok uzun bir gelir adı burada yazıyor', 'income', 1234567),
    _item('Spor', 'expense', 600, active: false),
  ],
  'categories': [
    {'id': 'h', 'name': 'Housing', 'type': 'expense'},
    {'id': 's', 'name': 'Subscriptions', 'type': 'expense'},
    {'id': 'm', 'name': 'Salary', 'type': 'income'},
  ],
  'accounts': <Item>[],
};

Future<void> _pump(WidgetTester tester, Widget screen) async {
  await initializeDateFormatting('tr_TR');
  tester.view.physicalSize = const Size(375, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        pageProvider.overrideWith(
          (ref, path) async => switch (path) {
            'recurring' => _data,
            'goals' => {
              'currency': 'TRY',
              'goals': [
                {
                  'id': 'a',
                  'name': 'Araba',
                  'target_amount': 900,
                  'current_amount': 900,
                  'deadline': null,
                },
                {
                  'id': 't',
                  'name': 'Tatil',
                  'target_amount': 50000,
                  'current_amount': 0,
                  'deadline': isoDate(
                    DateTime.now().add(const Duration(days: 33)),
                  ),
                },
              ],
            },
            'allowance' => {
              'plan': {'monthly_amount': 10000, 'savings_percent': 20},
            },
            'family/g/shopping' => {
              'sharedGoals': [
                {
                  'id': 't',
                  'name': 'Tatil',
                  'progress': 24,
                  'sharedByUserId': 'u',
                },
              ],
            },
            'family/g/upcoming' => {
              'upcoming': [
                {
                  'id': 'n',
                  'title': 'Netflix',
                  'ownerUserId': 'u',
                  'amount': 200,
                  'type': 'expense',
                  'nextDate': '2026-12-01',
                },
              ],
            },
            _ => {'groups': <Item>[]},
          },
        ),
      ],
      child: MaterialApp(theme: buildTheme(), home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final today = DateTime(2026, 11, 29);

  test('monthly amount, months rounded up', () {
    Item goal(String? deadline, [num current = 0]) => {
      'target_amount': 50000,
      'current_amount': current,
      'deadline': deadline,
    };
    expect(monthlyNeeded(goal('2027-01-01'), today), 25000);
    expect(monthlyNeeded(goal('2027-02-25'), today)!.round(), 16667);
    expect(monthlyNeeded(goal(null), today), isNull);
    expect(monthlyNeeded(goal('2026-11-28'), today), isNull);
    expect(monthlyNeeded(goal('2027-01-01', 60000), today), isNull);
  });

  test('paused items are left out of the totals', () {
    final s = summarizeRecurring(_data['items'] as List<Item>);
    expect(s.expense, 16000);
    expect(s.expenseCount, 2);
    expect(s.incomeCount, 1);
  });

  test('every brand mark parses into its 24x24 box', () {
    for (final d in [...brandIconPaths.values, ...brandIconStrokes.values]) {
      // Points on the outline itself; getBounds would include control points.
      for (final metric in parseSvgPath(d).computeMetrics()) {
        for (var at = 0.0; at < metric.length; at += 0.5) {
          final point = metric.getTangentForOffset(at)!.position;
          expect(point.dx, inInclusiveRange(-.1, 24.1));
          expect(point.dy, inInclusiveRange(-.1, 24.1));
        }
      }
    }
  });

  testWidgets('recurring: grouped list with totals fits a phone', (
    tester,
  ) async {
    await _pump(tester, const RecurringScreen());
    expect(tester.takeException(), isNull);
    expect(find.text('Abonelikler'), findsOneWidget);
    expect(find.text('Duraklatıldı'), findsOneWidget);
    expect(find.text(money(16000)), findsOneWidget);
    expect(find.text('+ Abonelik'), findsOneWidget);
    await tester.tap(find.text('+ Abonelik'));
    await tester.pumpAndSettle();
    expect(find.text('Abonelik ekle'), findsOneWidget);
    expect(find.text('Spotify'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recurring form: picks fill in, type stays switchable', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    await _pump(
      tester,
      Scaffold(
        body: RecurringForm(data: _data, onSubmit: (b) async => sent = b),
      ),
    );
    expect(find.text('Spotify'), findsNothing);
    expect(find.byType(SegmentedButton<String>), findsOneWidget);
    await tester.tap(find.text('Gelir'));
    await tester.pumpAndSettle();
    expect(find.text('Spotify'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Maaş').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '45000');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(sent?['type'], 'income');
    expect(sent?['kind'], 'regular');
    expect(sent?['title'], 'Maaş');
    expect(sent?['category'], 'm');
    expect(sent?['amount'], 45000);
    expect(sent?.containsKey('recordPast'), isFalse);
    expect(find.byKey(const Key('record-past')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing an item that started in the past asks nothing', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    await _pump(
      tester,
      Scaffold(
        body: RecurringForm(
          data: _data,
          item: {..._item('Kira', 'expense', 15000), 'categoryId': 'h'},
          onSubmit: (b) async => sent = b,
        ),
      ),
    );
    expect(find.byKey(const Key('record-past')), findsNothing);
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(sent?.containsKey('recordPast'), isFalse);
  });

  test('payments already made before today', () {
    final today = DateTime(2026, 12, 14);
    expect(pastOccurrences('2026-12-14', 'monthly', today), isEmpty);
    expect(pastOccurrences('2026-12-20', 'monthly', today), isEmpty);
    expect(pastOccurrences('2026-12-13', 'monthly', today), ['2026-12-13']);
    expect(pastOccurrences('2026-09-30', 'monthly', today), [
      '2026-09-30',
      '2026-10-30',
      '2026-11-30',
    ]);
    expect(
      pastOccurrences('2026-09-30', 'monthly', today, end: '2026-10-31'),
      ['2026-09-30', '2026-10-30'],
    );
    expect(pastOccurrences('2026-11-30', 'weekly', today), [
      '2026-11-30',
      '2026-12-07',
    ]);
    expect(pastOccurrences('2020-01-01', 'weekly', today).length, 36);
    expect(occurrenceAt('2026-01-31', 'monthly', 1), '2026-02-28');
    expect(occurrenceAt('2024-02-29', 'yearly', 1), '2025-02-28');
  });

  testWidgets('a subscription can repeat every six months or a custom time', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    await _pump(
      tester,
      Scaffold(
        body: RecurringForm(
          data: _data,
          preset: RecurringPreset.subscription,
          onSubmit: (b) async => sent = b,
        ),
      ),
    );
    expect(find.byType(SegmentedButton<String>), findsNothing);
    expect(find.text('Claude'), findsNothing);
    await tester.tap(find.text('Spotify'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(1), '600');
    await tester.tap(find.text('Aylık'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6 ayda bir').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(sent?['kind'], 'subscription');
    expect(sent?['category'], 's');
    expect((sent?['frequency'], sent?['interval']), ('monthly', 6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a custom interval opens for editing', (tester) async {
    Map<String, dynamic>? sent;
    await _pump(
      tester,
      Scaffold(
        body: RecurringForm(
          data: _data,
          item: {
            ..._item('Dergi', 'expense', 90),
            'interval': 4,
            'categoryId': 'h',
          },
          onSubmit: (b) async => sent = b,
        ),
      ),
    );
    expect(find.text('Özel…'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, '4'), '5');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect((sent?['frequency'], sent?['interval']), ('monthly', 5));
  });

  testWidgets('goals: nearest first, completed last, plan compared', (
    tester,
  ) async {
    await _pump(tester, const GoalsScreen());
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Tatil')).dy,
      lessThan(tester.getTopLeft(find.text('Araba')).dy),
    );
    expect(find.text('33 gün kaldı'), findsOneWidget);
    expect(find.textContaining('Planın ayda'), findsOneWidget);
    expect(find.text('Para ekle'), findsOneWidget);
  });

  testWidgets('save stays visible with the keyboard open', (tester) async {
    await _pump(
      tester,
      Scaffold(
        resizeToAvoidBottomInset: false,
        body: RecurringForm(data: _data, onSubmit: (_) async {}),
      ),
    );
    tester.view.physicalSize = const Size(375, 812);
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getBottomLeft(find.text('Kaydet')).dy, lessThan(812 - 320));
  });

  testWidgets('the row of suggestions shows an arrow that scrolls it', (
    tester,
  ) async {
    await _pump(
      tester,
      Scaffold(
        body: RecurringForm(
          data: _data,
          preset: RecurringPreset.subscription,
          onSubmit: (_) async {},
        ),
      ),
    );
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    final before = tester.getTopLeft(find.text('Spotify')).dx;
    await tester.tap(find.byIcon(Icons.chevron_right).first);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Spotify')).dx, lessThan(before));
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
  });

  testWidgets('family page shows shared goals without amounts', (tester) async {
    await _pump(
      tester,
      const Scaffold(
        body: FamilyShared(
          group: {
            'id': 'g',
            'members': [
              {'userId': 'u', 'name': 'Deniz'},
            ],
          },
        ),
      ),
    );
    expect(find.text('Tatil · Deniz'), findsOneWidget);
    expect(find.text('%24'), findsOneWidget);
    expect(find.text('Netflix'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

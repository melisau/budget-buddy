import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/budgets.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/social_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

final budgetData = <String, dynamic>{
  'currency': 'TRY',
  'categories': <Map<String, dynamic>>[],
  'budgets': [
    for (final (name, limit, spent, usage, status) in [
      ('Education', 2000, 212, 11, 'safe'),
      ('Dining', 1500, 1750, 117, 'exceeded'),
      ('Transport', 1000, 820, 82, 'approaching'),
    ])
      <String, dynamic>{
        'id': name,
        'categoryId': name,
        'categoryName': name,
        'limit': limit,
        'spent': spent,
        'usage': usage,
        'status': status,
      },
  ],
};

final wishData = <String, dynamic>{
  'lists': [
    for (final (id, title, occasion, days) in [
      ('a', 'Eski yılbaşı', 'new_year', -9),
      ('b', 'Doğum günüm benim için çok uzun bir liste adı', 'birthday', 241),
      ('c', 'Yeni ev', 'housewarming', 18),
    ])
      <String, dynamic>{
        'id': id,
        'title': title,
        'occasion': occasion,
        'eventDate': isoDate(DateTime.now().add(Duration(days: days))),
        'mine': true,
        'surprise': true,
        'color': id == 'b' ? 'yellow' : null,
        'shareToken': id == 'b' ? 'x' : null,
        'familyGroupId': null,
        'items': [
          if (id == 'b')
            <String, dynamic>{
              'id': 'm',
              'name': 'Macbook',
              'note': 'Gri renk',
              'productUrl': 'https://www.trendyol.com/x',
              'price': 45000,
              'priceCurrency': 'TRY',
              'priority': true,
              'reserved': null,
              'reservedByMe': false,
            },
        ],
      },
  ],
};

void main() {
  Future<void> pump(WidgetTester tester, Widget screen) async {
    await initializeDateFormatting('tr_TR');
    tester.view.physicalSize = const Size(350, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pageProvider.overrideWith(
            (ref, path) async => path.startsWith('budgets/total')
                ? {
                    'available': true,
                    'limit': 12000,
                    'spent': 5982,
                    'income': 0,
                    'usage': 50,
                    'status': 'safe',
                    'currency': 'TRY',
                  }
                : path.startsWith('budgets')
                ? budgetData
                : path == 'wishlists'
                ? wishData
                : {'groups': <Map<String, dynamic>>[]},
          ),
        ],
        child: MaterialApp(theme: buildTheme(), home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('budget pace', () {
    final today = DateTime(2026, 11, 16);
    expect(budgetPace(3000, 1500, '2026-11', today).perDay, 100);
    expect(
      budgetPace(3000, 2400, '2026-11', DateTime(2026, 11, 15)).ahead,
      true,
    );
    expect(budgetPace(100, 40, '2026-10', today).perDay, isNull);
    expect(budgetPace(310, 0, '2026-12', today).perDay, 10);
  });

  testWidgets('budgets: most used first, fits a small phone', (tester) async {
    await pump(tester, const BudgetsScreen());
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Yeme içme')).dy,
      lessThan(tester.getTopLeft(find.text('Eğitim')).dy),
    );
    expect(find.textContaining('Limit aşıldı'), findsOneWidget);
    expect(find.text('Genel aylık bütçe'), findsOneWidget);
  });

  testWidgets('wishlists: nearest first, past apart', (tester) async {
    await pump(tester, const WishlistsScreen());
    expect(tester.takeException(), isNull);
    final home = tester.getTopLeft(find.text('Yeni ev')).dy;
    final old = tester.getTopLeft(find.text('Eski yılbaşı')).dy;
    expect(home, lessThan(tester.getTopLeft(find.text('Geçmiş listeler')).dy));
    expect(old, greaterThan(home));
    expect(find.text('trendyol.com'), findsOneWidget);
    expect(find.textContaining('241 gün kaldı'), findsOneWidget);
  });
}

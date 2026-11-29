import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/category_chips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const names = [
    'Housing',
    'Travel',
    'Health',
    'Insurance',
    'Shopping',
    'Utilities',
    'Transport',
    'Groceries',
  ];
  final options = {for (final n in names) n: categoryLabel(n)};

  Future<void> pump(
    WidgetTester tester,
    GlobalKey<FormState> form, {
    String? initial,
  }) {
    String? value = initial;
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            key: form,
            child: StatefulBuilder(
              builder: (_, setState) => CategoryChips(
                options: options,
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      ),
    );
  }

  test('the most used categories come first', () {
    expect(orderCategories(options).take(4).map((o) => o.key), [
      'Groceries',
      'Transport',
      'Utilities',
      'Shopping',
    ]);
  });

  testWidgets('a chip must be picked before the form is valid', (tester) async {
    final form = GlobalKey<FormState>();
    await pump(tester, form);
    expect(form.currentState!.validate(), isFalse);
    await tester.tap(find.text(categoryLabel('Groceries')));
    await tester.pump();
    expect(form.currentState!.validate(), isTrue);
  });

  testWidgets('"Tümü" shows the rest', (tester) async {
    await pump(tester, GlobalKey<FormState>());
    expect(find.text(categoryLabel('Insurance')), findsNothing);
    await tester.tap(find.text('Tümü'));
    await tester.pump();
    expect(find.text(categoryLabel('Insurance')), findsOneWidget);
  });

  testWidgets('a chosen category outside the first ones stays visible', (
    tester,
  ) async {
    await pump(tester, GlobalKey<FormState>(), initial: 'Insurance');
    expect(find.text(categoryLabel('Insurance')), findsOneWidget);
  });
}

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

  testWidgets('every category is in one sideways-scrolling row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester, GlobalKey<FormState>());
    expect(find.byType(ChoiceChip), findsNWidgets(names.length));
    final tops = tester
        .widgetList(find.byType(ChoiceChip))
        .indexed
        .map((c) => tester.getTopLeft(find.byType(ChoiceChip).at(c.$1)).dy)
        .toSet();
    expect(tops, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chosen category is scrolled into view', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester, GlobalKey<FormState>(), initial: 'Insurance');
    await tester.pumpAndSettle();
    final chip = find.text(categoryLabel('Insurance'));
    expect(tester.getTopLeft(chip).dx, inInclusiveRange(0, 375));
  });

  test('a picked category fills only an empty or untouched description', () {
    expect(titleForCategory('', '', 'Market'), 'Market');
    expect(titleForCategory('Market', 'Market', 'Ulaşım'), 'Ulaşım');
    expect(titleForCategory('Market', 'Market', ''), '');
    expect(titleForCategory('Migros', '', 'Market'), 'Migros');
    expect(titleForCategory('Market 2', 'Market', 'Ulaşım'), 'Market 2');
  });
}

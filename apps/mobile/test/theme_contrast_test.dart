import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/core/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + .05) / ((x > y ? y : x) + .05);
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('text colors meet WCAG AA in ${brightness.name}', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(brightness),
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      for (final surface in [context.page, context.surface]) {
        for (final text in [
          context.ink,
          context.muted,
          context.accent,
          context.income,
          context.expense,
        ]) {
          expect(contrast(text, surface), greaterThanOrEqualTo(4.5));
        }
        final field = Theme.of(context).inputDecorationTheme.enabledBorder!;
        expect(
          contrast(field.borderSide.color, surface),
          greaterThanOrEqualTo(3),
        );
      }
      expect(contrast(context.muted, context.soft), greaterThanOrEqualTo(4.5));
    });

    testWidgets('a transaction row is readable in ${brightness.name}', (
      tester,
    ) async {
      for (final isIncome in [true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(brightness),
            home: Card(
              child: TransactionTile(
                title: 'x',
                subtitle: 'y',
                amount: 5,
                isIncome: isIncome,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final surface = tester.element(find.byType(TransactionTile)).surface;
        final amount = tester.widget<Text>(find.textContaining('5,00'));
        expect(
          contrast(amount.style!.color!, surface),
          greaterThanOrEqualTo(4.5),
        );
        final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(
          contrast(
            icon.color!,
            Color.alphaBlend(avatar.backgroundColor!, surface),
          ),
          greaterThanOrEqualTo(3),
        );
      }
    });
  }
}

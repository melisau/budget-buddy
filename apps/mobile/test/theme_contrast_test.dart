import 'package:budgetbuddy/core/theme.dart';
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
  }
}

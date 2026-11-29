import 'package:budgetbuddy/core/i18n.dart';
import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/onboarding.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => I18n.language.value = 'tr');

  for (final (language, next) in [
    ('tr', 'İleri'),
    ('en', 'Next'),
    ('de', 'Weiter'),
  ]) {
    testWidgets('every welcome page fits a small phone in $language', (
      tester,
    ) async {
      I18n.language.value = language;
      tester.view.physicalSize = const Size(340, 620);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: buildTheme(),
            home: const OnboardingScreen(),
          ),
        ),
      );
      for (var page = 0; page < 4; page++) {
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(next));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      expect(find.byType(SegmentedButton<String>), findsOneWidget);
      expect(find.text(next), findsNothing);
    });
  }
}

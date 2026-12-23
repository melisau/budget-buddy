import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/more.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('every page is listed under a heading, also with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: MoreScreen(),
        ),
      ),
    );
    for (final title in ['Para', 'Plan', 'Aile', 'Uygulama']) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.byType(ListTile), findsNWidgets(11));
    expect(tester.takeException(), isNull);
  });
}

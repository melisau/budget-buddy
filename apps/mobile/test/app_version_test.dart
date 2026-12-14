import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/app_version.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an older build needs an update, a newer or unknown one does not', () {
    expect(needsUpdate(101, 100), isTrue);
    expect(needsUpdate(100, 100), isFalse);
    expect(needsUpdate(99, 100), isFalse);
    expect(needsUpdate(null, 100), isFalse);
    expect(needsUpdate(101, 0), isFalse);
  });

  Future<void> pump(WidgetTester tester, int installed, Object latest) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pageProvider.overrideWith(
            (ref, path) async => <String, dynamic>{'latestBuild': latest},
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: Scaffold(body: UpdateNotice(installedBuild: installed)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('an old install sees the update card', (tester) async {
    await pump(tester, 100, 101);
    expect(find.text('Yeni sürüm hazır'), findsOneWidget);
    expect(find.text('Güncelle'), findsOneWidget);
  });

  testWidgets('an up-to-date install sees nothing', (tester) async {
    await pump(tester, 101, 101);
    expect(find.text('Yeni sürüm hazır'), findsNothing);
  });
}

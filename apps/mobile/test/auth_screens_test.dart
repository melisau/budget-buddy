import 'package:budgetbuddy/features/auth_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  Future<void> openLink(
    WidgetTester tester, {
    bool signedIn = false,
    String token = 'abc',
    required Future<void> Function(String) verify,
  }) async {
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: GoRouter(
          initialLocation: '/confirm',
          routes: [
            GoRoute(
              path: '/confirm',
              builder: (_, _) => ConfirmEmailScreen(
                token: token,
                signedIn: signedIn,
                verify: verify,
              ),
            ),
            GoRoute(path: '/overview', builder: (_, _) => const Text('home')),
            GoRoute(path: '/sign-in', builder: (_, _) => const Text('login')),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a sign-up link confirms and opens the app', (tester) async {
    final tokens = <String>[];
    await openLink(tester, verify: (t) async => tokens.add(t));
    expect(tokens, ['abc']);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a link never switches the signed-in account', (tester) async {
    var calls = 0;
    await openLink(tester, signedIn: true, verify: (_) async => calls++);
    expect(calls, 0);
    expect(find.textContaining('zaten bir hesap açık'), findsOneWidget);
  });

  testWidgets('a used link leads to sign-in', (tester) async {
    await openLink(
      tester,
      verify: (_) async => throw const AuthException('expired'),
    );
    expect(find.textContaining('süresi dolmuş'), findsOneWidget);
    await tester.tap(find.text('Giriş yap'));
    await tester.pumpAndSettle();
    expect(find.text('login'), findsOneWidget);
  });

  testWidgets('a lost connection can be tried again', (tester) async {
    var calls = 0;
    await openLink(
      tester,
      verify: (_) async {
        if (calls++ == 0) throw Exception('offline');
      },
    );
    await tester.tap(find.text('Tekrar dene'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a link without a token is refused', (tester) async {
    var calls = 0;
    await openLink(tester, token: '', verify: (_) async => calls++);
    expect(calls, 0);
    expect(find.textContaining('süresi dolmuş'), findsOneWidget);
  });

  test('e-mail addresses are checked like on the web', () {
    expect(isEmail('ad@ornek.com'), isTrue);
    expect(isEmail(' ad@ornek.com '), isTrue);
    expect(isEmail('ad@ornek'), isFalse);
    expect(isEmail('ad ornek@x.com'), isFalse);
  });
}

import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/social_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only accepted non-owner members can take over a group', () {
    final group = {
      'members': [
        {'userId': 'u1', 'role': 'owner', 'invitationStatus': 'accepted'},
        {'userId': 'u2', 'role': 'member', 'invitationStatus': 'accepted'},
        {'userId': null, 'role': 'member', 'invitationStatus': 'pending'},
        {'userId': 'u4', 'role': 'viewer', 'invitationStatus': 'accepted'},
      ],
    };
    expect(FamilyScreen.transferCandidates(group).map((m) => m['userId']), [
      'u2',
      'u4',
    ]);
  });

  test('a typed name may differ in letter case and spacing', () {
    expect(sameTyped(' yılmaz  AİLESİ', 'Yılmaz Ailesi'), isTrue);
    expect(sameTyped('YILMAZ AILESI', 'Yılmaz Ailesi'), isTrue);
    expect(sameTyped('Yılmaz', 'Yılmaz Ailesi'), isFalse);
    expect(sameTyped('', 'Yılmaz Ailesi'), isFalse);
  });

  Future<void> pump(WidgetTester tester, List<String> roles) async {
    tester.view.physicalSize = const Size(375, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pageProvider.overrideWith(
            (ref, path) async => path == 'family'
                ? {
                    'groups': [
                      for (final (i, role) in roles.indexed)
                        <String, dynamic>{
                          'id': 'g$i',
                          'name': 'Grup $i',
                          'role': role,
                          'currency': 'TRY',
                          'members': <Map<String, dynamic>>[],
                        },
                    ],
                  }
                : <String, dynamic>{},
          ),
        ],
        child: const MaterialApp(home: FamilyScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder button(String text) => find.descendant(
    of: find.byType(FloatingActionButton),
    matching: find.text(text),
  );

  testWidgets('without a group the big button creates one', (tester) async {
    await pump(tester, []);
    expect(button('Grup oluştur'), findsOneWidget);
  });

  testWidgets('with a group it adds an item; the rest is under manage', (
    tester,
  ) async {
    await pump(tester, ['owner']);
    expect(button('Ürün ekle'), findsOneWidget);
    expect(find.text('Grubu sil'), findsNothing);
    await tester.tap(find.text('Grubu yönet'));
    await tester.pumpAndSettle();
    expect(find.text('Grubu sil'), findsOneWidget);
    await tester.tap(find.text('Grup oluştur'));
    await tester.pumpAndSettle();
    expect(find.text('Aile grubu oluştur'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with several groups the item form asks which one', (
    tester,
  ) async {
    await pump(tester, ['viewer', 'member', 'owner']);
    await tester.tap(button('Ürün ekle'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    // The first group that can be changed, not the one that is only viewed.
    expect(
      find.descendant(
        of: find.byType(DropdownButtonFormField<String>),
        matching: find.text('Grup 1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a viewer can leave or create a group but adds nothing', (
    tester,
  ) async {
    await pump(tester, ['viewer']);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.tap(find.text('Grubu yönet'));
    await tester.pumpAndSettle();
    expect(find.text('Gruptan ayrıl'), findsOneWidget);
    expect(find.text('Grup oluştur'), findsOneWidget);
    expect(find.text('Grubu sil'), findsNothing);
  });
}

import 'package:budgetbuddy/core/api.dart';
import 'package:budgetbuddy/features/avatar.dart';
import 'package:budgetbuddy/features/avatar_icons.dart';
import 'package:budgetbuddy/features/brand_badge.dart';
import 'package:budgetbuddy/features/common.dart';
import 'package:budgetbuddy/features/data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('initials come from the first and last name', () {
    expect(initialsOf('Melisa Uyar'), 'MU');
    expect(initialsOf('  ayşe  '), 'A');
    expect(initialsOf(''), '?');
  });

  test('only icons the server can store are offered', () {
    // An older server does not list its choices.
    expect(avatarChoices(null), hasLength(6));
    expect(avatarChoices({'icon': 'cat'}), hasLength(6));
    // A newer server may know icons this version cannot draw.
    expect(
      avatarChoices({
        'icons': ['initials', 'cat', 'rocket', 'not-yet-drawn'],
      }),
      ['initials', 'cat', 'rocket'],
    );
  });

  test('every icon can be drawn, fits its box and has a name', () {
    const box = Rect.fromLTWH(-.5, -.5, 25, 25);
    for (final MapEntry(:key, :value) in avatarIconPaths.entries) {
      // Points on the outline: getBounds would also count curve handles.
      final outline = [
        for (final part in parseSvgPath(value).computeMetrics())
          for (var at = 0.0; at < part.length; at += .5)
            part.getTangentForOffset(at)!.position,
      ];
      expect(outline, isNotEmpty, reason: key);
      expect(outline.every(box.contains), isTrue, reason: key);
      expect(avatarLabel(key), isNot(key));
    }
  });

  testWidgets('the picker marks the chosen icon and saves another', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    final api = _Api();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          pageProvider.overrideWith(
            (ref, path) async => <String, dynamic>{
              'icon': 'cat',
              'url': null,
              'icons': ['initials', ...avatarIconPaths.keys],
            },
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => InkWell(
                onTap: () => showAvatarPicker(context, ref, 'Melisa Uyar'),
                child: const ProfileAvatar(name: 'Melisa Uyar'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ProfileAvatar));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kedi')),
      matchesSemantics(
        label: 'Kedi',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    final rocket = find.bySemanticsLabel('Roket');
    await tester.ensureVisible(rocket);
    await tester.pumpAndSettle();
    await tester.tap(rocket);
    await tester.pumpAndSettle();
    expect(api.sent, {'icon': 'rocket'});
    semantics.dispose();
  });
}

class _Api extends Fake implements Api {
  Object? sent;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #patch) return super.noSuchMethod(invocation);
    sent = invocation.positionalArguments[1];
    return Future<Map<String, dynamic>>.value({});
  }
}

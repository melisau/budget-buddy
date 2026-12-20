import 'package:budgetbuddy/features/avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('initials come from the first and last name', () {
    expect(initialsOf('Melisa Uyar'), 'MU');
    expect(initialsOf('  ayşe  '), 'A');
    expect(initialsOf(''), '?');
  });

  test('the icon choices match the web', () {
    expect(avatarIcons, [
      'initials',
      'cat',
      'dog',
      'flower',
      'sun',
      'mountain',
    ]);
  });

  testWidgets('the dog choice draws a dog, not the rabbit icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: Center(child: avatarGlyph('dog', size: 30))),
    );
    expect(find.byType(DogIcon), findsOneWidget);
    expect(tester.getSize(find.byType(DogIcon)), const Size(30, 30));
    expect(find.byIcon(Icons.cruelty_free), findsNothing);
  });
}

import 'package:budgetbuddy/core/api.dart';
import 'package:budgetbuddy/core/i18n.dart';
import 'package:budgetbuddy/core/theme.dart';
import 'package:budgetbuddy/features/assistant.dart';
import 'package:budgetbuddy/features/data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api extends Api {
  final sent = <Map<String, dynamic>>[];

  @override
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    String? requestId,
  }) async {
    sent.add(body);
    return {
      'answer': 'Antwort ${sent.length}',
      'session': {'conversation_id': 'c${sent.length}'},
    };
  }
}

void main() {
  testWidgets('a new chat starts empty, and answers follow the app language', (
    tester,
  ) async {
    I18n.language.value = 'de';
    addTearDown(() => I18n.language.value = 'tr');
    final api = _Api();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiProvider.overrideWithValue(api)],
        child: MaterialApp(theme: buildTheme(), home: const AssistantScreen()),
      ),
    );
    expect(find.text('Neues Gespräch'), findsNothing);

    Future<void> ask(String question) async {
      await tester.enterText(find.byType(TextField), question);
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
    }

    await ask('Erste Frage');
    await ask('Zweite Frage');
    expect(api.sent.first['language'], 'de');
    expect(api.sent.last['conversationId'], 'c1');

    await tester.tap(find.text('Neues Gespräch'));
    await tester.pumpAndSettle();
    expect(find.text('Antwort 1'), findsNothing);
    expect(find.text('Neues Gespräch'), findsNothing);

    await ask('Dritte Frage');
    expect(api.sent.last.containsKey('conversationId'), isFalse);
  });
}

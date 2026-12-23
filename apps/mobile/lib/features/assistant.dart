import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import 'data.dart';
import '../core/i18n.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<({bool mine, String text})> _messages = [];
  String? _conversationId;
  bool _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  });

  List<(IconData, String)> get _examples => [
    (
      Icons.trending_up,
      tx(
        'Nerede fazla harcıyorum?',
        'Where am I overspending?',
        'Wo gebe ich zu viel aus?',
      ),
    ),
    (
      Icons.calendar_month_outlined,
      tx(
        'Bu ayı geçen ayla karşılaştır.',
        'Compare this month with last month.',
        'Vergleiche diesen Monat mit dem letzten.',
      ),
    ),
    (
      Icons.savings_outlined,
      tx(
        'Ayda ₺2.000 nasıl biriktirebilirim?',
        'How can I save 2,000 a month?',
        'Wie kann ich 2.000 im Monat sparen?',
      ),
    ),
    (
      Icons.receipt_long_outlined,
      tx(
        'En büyük giderlerim neler?',
        'What are my largest expenses?',
        'Was sind meine größten Ausgaben?',
      ),
    ),
  ];

  void _startOver() => setState(() {
    _messages.clear();
    _conversationId = null;
    _input.clear();
  });

  Future<void> _send([String? example]) async {
    final question = (example ?? _input.text).trim();
    if (question.length < 2 || _busy) return;
    if (example == null) _input.clear();
    setState(() {
      _busy = true;
      _messages.add((mine: true, text: question));
    });
    _toEnd();
    try {
      final result = await ref.read(apiProvider).post('assistant', {
        'question': question,
        'language': I18n.language.value,
        'conversationId': ?_conversationId,
      });
      final session = result['session'] as Map<String, dynamic>?;
      _conversationId =
          session?['conversation_id'] as String? ?? _conversationId;
      if (mounted) {
        setState(
          () => _messages.add((mine: false, text: '${result['answer']}')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _messages.add((mine: false, text: '$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
      _toEnd();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(t('AI Asistan')),
      actions: [
        if (_messages.isNotEmpty)
          TextButton.icon(
            onPressed: _busy ? null : _startOver,
            icon: const Icon(Icons.add),
            label: Text(
              tx('Yeni konuşma', 'New conversation', 'Neues Gespräch'),
            ),
          ),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
                  children: [
                    Center(
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: context.soft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          Icons.auto_awesome,
                          size: 30,
                          color: context.accent,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t(
                        'Harcamalarını sor, sade bir açıklama al.\nYatırım tavsiyesi vermez.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.muted, fontSize: 16),
                    ),
                    const SizedBox(height: 24),
                    for (final (icon, text) in _examples)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: Icon(icon, color: context.accent),
                            title: Text(
                              text,
                              style: TextStyle(
                                color: context.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: Icon(
                              Icons.arrow_upward,
                              size: 18,
                              color: context.muted,
                            ),
                            onTap: _busy ? null : () => _send(text),
                          ),
                        ),
                      ),
                  ],
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(16),
                  itemCount: _messages.length + (_busy ? 1 : 0),
                  itemBuilder: (_, i) {
                    if (i == _messages.length) {
                      return const Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        ),
                      );
                    }
                    final m = _messages[i];
                    return Align(
                      alignment: m.mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .82,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: m.mine ? brand : context.surface,
                          border: m.mine
                              ? null
                              : Border.all(color: context.line),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SelectableText(
                          m.mine ? m.text : plainReply(m.text),
                          style: TextStyle(
                            color: m.mine ? Colors.white : context.ink,
                            height: 1.35,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        // Ready questions stay above the input once the chat has started,
        // as on the web.
        if (_messages.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              itemCount: _examples.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ActionChip(
                label: Text(_examples[i].$2),
                visualDensity: VisualDensity.compact,
                onPressed: _busy ? null : () => _send(_examples[i].$2),
              ),
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    maxLength: 800,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: t('Bir soru yaz'),
                      counterText: '',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: t('Gönder'),
                  onPressed: _busy ? null : () => _send(),
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Replies are shown as plain text; drops Markdown marks a model may still
/// add, and unfolds tables (also ones squeezed onto one line) into lines.
String plainReply(String text) {
  final out = text
      .replaceAll(RegExp(r'^[ \t]*#{1,6}[ \t]+', multiLine: true), '')
      .replaceAllMapped(RegExp(r'\*\*(.+?)\*\*'), (m) => m[1]!)
      .replaceAll(RegExp(r'^[ \t]*\*[ \t]+', multiLine: true), '- ')
      .replaceAll(RegExp(r'\|?(?:[ \t]*:?-{3,}:?[ \t]*\|)+'), '\n')
      .replaceAll(RegExp(r'[ \t]*\|[ \t]*\|[ \t]*'), '\n')
      .replaceAllMapped(RegExp(r'([:.!?])[ \t]*\|[ \t]*'), (m) => '${m[1]}\n')
      .replaceAll(
        RegExp(r'^[ \t]*\|[ \t]*|[ \t]*\|[ \t]*$', multiLine: true),
        '',
      )
      .replaceAll(RegExp(r'[ \t]*\|[ \t]*'), ' · ')
      .replaceAll(RegExp(r'\n[ \t]+'), '\n')
      .replaceAll(RegExp(r'\n{2,}'), '\n');
  return out.trim();
}

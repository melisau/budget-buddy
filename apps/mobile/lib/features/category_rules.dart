import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'common.dart';
import 'data.dart';
import 'plan_widgets.dart';
import '../core/i18n.dart';

/// "If the description contains X, use category Y" rules, same as the web.
class CategoryRulesScreen extends StatelessWidget {
  const CategoryRulesScreen({super.key});
  static const _path = 'category-rules';
  static Map<String, String> get _types => {
    'expense': t('Gider'),
    'income': t('Gelir'),
  };

  static const exampleKeyword = 'Migros';

  /// The grocery category the form starts with, until a rule for the example
  /// word exists.
  static String? exampleCategory(Map<String, dynamic> d) {
    for (final r in rows(d['rules'])) {
      if ('${r['keyword']}'.toLowerCase() == exampleKeyword.toLowerCase()) {
        return null;
      }
    }
    for (final c in rows(d['categories'])) {
      if (c['type'] == 'expense' && c['name'] == 'Groceries') {
        return '${c['id']}';
      }
    }
    return null;
  }

  static Map<String, String> categoriesFor(
    List<Map<String, dynamic>> categories,
    Object? type,
  ) => {
    for (final c in categories)
      if (c['type'] == (type ?? 'expense'))
        '${c['id']}': categoryLabel('${c['name']}'),
  };

  @override
  Widget build(BuildContext context) => ApiPage(
    title: t('Kategori kuralları'),
    path: _path,
    addLabel: t('Kural ekle'),
    onAdd: (context, ref, d) {
      final example = exampleCategory(d);
      showFormSheet(
        context,
        title: t('Kural ekle'),
        fields: [
          FieldSpec(
            'keyword',
            t('Açıklama şunu içerirse'),
            initial: example == null ? null : exampleKeyword,
          ),
          FieldSpec(
            'type',
            t('Tür'),
            kind: FieldKind.choice,
            options: _typeOptions,
            initial: 'expense',
            resets: 'categoryId',
          ),
          FieldSpec(
            'categoryId',
            t('Kategori'),
            kind: FieldKind.category,
            options: (v) => categoriesFor(rows(d['categories']), v['type']),
            initial: example,
          ),
        ],
        onSubmit: (v) async {
          await ref.read(apiProvider).post(_path, {
            ...v,
            'keyword': '${v['keyword']}'.trim(),
          });
          ref.invalidate(pageProvider(_path));
        },
      );
    },
    builder: (context, ref, d) {
      if (d['available'] == false) {
        return [EmptyNote(t('Kategori kuralları şu anda kullanılamıyor.'))];
      }
      final items = rows(d['rules']);
      return [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Text(
                  tx(
                    'Bir kez kural koy, kategoriyi her seferinde elle seçme. Yeni ve içe aktarılan işlemlerde çalışır; eskileri değiştirmez.',
                    'Set a rule once and stop choosing the category by hand. Works for new and imported transactions; past ones stay as they are.',
                    'Lege einmal eine Regel fest und wähle die Kategorie nicht mehr von Hand. Gilt für neue und importierte Transaktionen.',
                  ),
                  style: TextStyle(color: context.ink),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      tx(
                        'Örnek: “Migros Şişli” yazan işlem',
                        'Example: a transaction called “Migros Store”',
                        'Beispiel: Transaktion „Migros Berlin“',
                      ),
                      style: TextStyle(color: context.muted),
                    ),
                    Icon(Icons.arrow_forward, size: 16, color: context.muted),
                    PlanBadge(
                      categoryLabel('Groceries'),
                      color: context.accent,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const Gap(),
        if (items.isEmpty)
          EmptyNote(
            tx(
              'Henüz kural yok. “Kural ekle”ye bas, örnek hazır gelir.',
              'No rules yet. Press “Add rule”; an example is filled in.',
              'Noch keine Regeln. Tippe auf „Regel hinzufügen“, ein Beispiel ist schon ausgefüllt.',
            ),
          ),
        for (final r in items)
          Card(
            child: ListTile(
              leading: Icon(
                Icons.rule,
                color: r['type'] == 'income'
                    ? context.income
                    : context.expense,
              ),
              title: Text(
                '“${r['keyword']}”',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.ink,
                ),
              ),
              subtitle: Text(
                '${_types[r['type']] ?? ''} → ${categoryLabel('${r['categoryName']}')}',
              ),
              trailing: IconButton(
                tooltip: t('Kuralı sil'),
                icon: Icon(Icons.delete_outline, color: context.muted),
                onPressed: () async {
                  if (await confirmDelete(context, '“${r['keyword']}”') &&
                      context.mounted) {
                    await runAction(
                      context,
                      ref,
                      _path,
                      (api) => api.delete('$_path/${r['id']}'),
                    );
                  }
                },
              ),
            ),
          ),
      ];
    },
  );

  static Map<String, String> _typeOptions(Map<String, dynamic> _) => _types;
}

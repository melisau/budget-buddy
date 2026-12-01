import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import 'common.dart';
import 'data.dart';
import 'transactions.dart' show amountText;
import '../core/i18n.dart';

Map<String, String> get _accountTypes => {
  'cash': t('Nakit'),
  'checking': t('Vadesiz hesap'),
  'savings': t('Birikim'),
  'credit_card': t('Kredi kartı'),
  'digital_wallet': t('Dijital cüzdan'),
};
const _currencies = {'TRY': 'TRY', 'EUR': 'EUR', 'USD': 'USD', 'GBP': 'GBP'};

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});
  static const _path = 'accounts';

  @override
  Widget build(BuildContext context) => ApiPage(
    title: t('Hesaplar'),
    path: _path,
    addLabel: t('Hesap ekle'),
    onAdd: (context, ref, _) => showFormSheet(
      context,
      title: t('Hesap ekle'),
      fields: [
        FieldSpec('name', t('Hesap adı')),
        FieldSpec(
          'type',
          t('Tür'),
          kind: FieldKind.choice,
          options: (_) => _accountTypes,
          initial: 'checking',
        ),
        FieldSpec(
          'currency',
          t('Para birimi'),
          kind: FieldKind.choice,
          options: (_) => _currencies,
          initial: 'TRY',
        ),
        FieldSpec(
          'initialBalance',
          t('Başlangıç bakiyesi'),
          kind: FieldKind.amount,
          initial: 0,
        ),
      ],
      onSubmit: (v) async {
        await ref.read(apiProvider).post(_path, v);
        ref.invalidate(pageProvider(_path));
        ref.invalidate(dashboardProvider);
      },
    ),
    refreshAlso: const [_archivedPath],
    builder: (context, ref, d) {
      final items = rows(d['accounts']);
      final all = ref.watch(pageProvider(_archivedPath)).value;
      final archived = rows(all?['accounts'])
          .where((a) => a['archivedAt'] != null)
          .toList();
      return [
        if (items.length >= 2)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.swap_horiz),
              label: Text(t('Hesaplar arası transfer')),
              onPressed: () => _transfer(context, ref, items),
            ),
          ),
        if (items.isEmpty) EmptyNote(t('Henüz hesap yok.')),
        for (final a in items) ...[
          Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(Icons.account_balance_outlined),
              ),
              title: Text(
                '${a['name']}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.ink,
                ),
              ),
              subtitle: Text(
                '${_accountTypes[a['type']] ?? a['type']} · ${money(a['balance'] as num, '${a['currency']}')}',
              ),
              trailing: PopupMenuButton<String>(
                tooltip: t('Hesap işlemleri'),
                onSelected: (v) => v == 'edit'
                    ? _edit(context, ref, a)
                    : _setArchived(context, ref, a, true),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(t('Düzenle'))),
                  PopupMenuItem(value: 'archive', child: Text(t('Arşivle'))),
                ],
              ),
            ),
          ),
          const Gap(),
        ],
        if (archived.isNotEmpty)
          ExpansionTile(
            title: Text(
              tx(
                'Arşivlenen hesaplar (${archived.length})',
                'Archived accounts (${archived.length})',
                'Archivierte Konten (${archived.length})',
              ),
              style: TextStyle(color: context.ink),
            ),
            children: [
              for (final a in archived)
                ListTile(
                  leading: Icon(
                    Icons.inventory_2_outlined,
                    color: context.muted,
                  ),
                  title: Text('${a['name']}'),
                  trailing: TextButton(
                    onPressed: () => _setArchived(context, ref, a, false),
                    child: Text(t('Geri al')),
                  ),
                ),
            ],
          ),
      ];
    },
  );

  static const _archivedPath = 'accounts?archived=true';

  static Future<void> _setArchived(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> a,
    bool archived,
  ) async {
    if (archived) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            tx(
              '“${a['name']}” arşivlensin mi?',
              'Archive “${a['name']}”?',
              '„${a['name']}“ archivieren?',
            ),
          ),
          content: Text(
            t(
              'İşlemleri silinmez. Hesap listelerde ve formlarda görünmez; istediğin zaman geri alabilirsin.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('Vazgeç')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('Arşivle')),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    await runAction(
      context,
      ref,
      _path,
      (api) => api.patch('accounts/${a['id']}', {'archived': archived}),
    );
    ref.invalidate(pageProvider(_archivedPath));
  }

  static Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> a,
  ) {
    final initial = a['initialBalance'] as num;
    // Cents may carry floating point noise.
    final recorded = num.parse(
      ((a['balance'] as num) - initial).toStringAsFixed(2),
    );
    final total = money(recorded, '${a['currency']}');
    return showFormSheet(
      context,
      title: t('Hesabı düzenle'),
      fields: [
        FieldSpec('name', t('Hesap adı'), initial: '${a['name']}'),
        FieldSpec(
          'initialBalance',
          '${t('Başlangıç bakiyesi')} (${a['currency']})',
          kind: FieldKind.amount,
          allowNegative: true,
          initial: amountText(initial),
          helper: tx(
            'Güncel bakiye = başlangıç bakiyesi + kayıtlı işlemler ($total).',
            'Current balance = opening balance + recorded transactions ($total).',
            'Aktueller Saldo = Anfangssaldo + erfasste Buchungen ($total).',
          ),
        ),
      ],
      onSubmit: (v) async {
        await ref.read(apiProvider).patch('accounts/${a['id']}', {
          'name': '${v['name']}'.trim(),
          'initialBalance': v['initialBalance'],
        });
        ref.invalidate(pageProvider(_path));
        ref.invalidate(dashboardProvider);
      },
    );
  }

  static Future<void> _transfer(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, dynamic>> accounts,
  ) {
    final names = {
      for (final a in accounts) '${a['id']}': '${a['name']} (${a['currency']})',
    };
    Map<String, dynamic>? account(Object? id) =>
        accounts.where((a) => a['id'] == id).firstOrNull;
    return showFormSheet(
      context,
      title: t('Hesaplar arası transfer'),
      fields: [
        FieldSpec(
          'fromAccountId',
          t('Gönderen hesap'),
          kind: FieldKind.choice,
          options: (_) => names,
          resets: 'toAccountId',
        ),
        FieldSpec(
          'toAccountId',
          t('Alan hesap'),
          kind: FieldKind.choice,
          options: (v) => {...names}..remove(v['fromAccountId']),
        ),
        FieldSpec(
          'amount',
          t('Tutar'),
          kind: FieldKind.amount,
          fillLabel: t('Tüm bakiyeyi aktar'),
          fill: (v) {
            final balance = num.parse(
              ((account(v['fromAccountId'])?['balance'] as num?) ?? 0)
                  .toStringAsFixed(2),
            );
            return balance > 0 ? amountText(balance) : null;
          },
        ),
        FieldSpec(
          'receivedAmount',
          t('Hesaba geçen tutar'),
          kind: FieldKind.amount,
          visible: (v) {
            final from = account(v['fromAccountId'])?['currency'];
            final to = account(v['toAccountId'])?['currency'];
            return from != null && to != null && from != to;
          },
        ),
        FieldSpec(
          'date',
          t('Tarih'),
          kind: FieldKind.date,
          initial: isoDate(DateTime.now()),
        ),
      ],
      onSubmit: (v) async {
        await ref.read(apiProvider).post('accounts/transfer', v);
        ref.invalidate(pageProvider(_path));
        ref.invalidate(dashboardProvider);
        ref.invalidate(transactionsProvider);
      },
    );
  }
}

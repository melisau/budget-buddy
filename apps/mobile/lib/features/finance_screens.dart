import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import 'common.dart';
import 'data.dart';
import 'plan_math.dart' show asNum;
import 'transactions.dart' show amountText, showAddTransaction;
import '../core/i18n.dart';

Map<String, String> get _accountTypes => {
  'cash': t('Nakit'),
  'checking': t('Vadesiz hesap'),
  'savings': t('Birikim'),
  'credit_card': t('Kredi kartı'),
  'digital_wallet': t('Dijital cüzdan'),
};
const _currencies = {'TRY': 'TRY', 'EUR': 'EUR', 'USD': 'USD', 'GBP': 'GBP'};

const _accountIcons = {
  'cash': Icons.payments_outlined,
  'savings': Icons.savings_outlined,
  'credit_card': Icons.credit_card,
  'digital_wallet': Icons.account_balance_wallet_outlined,
};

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
        if (items.isNotEmpty) ...[_Totals(items), const Gap()],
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
                child: Icon(
                  _accountIcons[a['type']] ?? Icons.account_balance_outlined,
                ),
              ),
              title: Text(
                '${a['name']}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: context.ink,
                ),
              ),
              subtitle: Text(_accountTypes[a['type']] ?? '${a['type']}'),
              contentPadding: const EdgeInsets.only(left: 16, right: 4),
              trailing: _Balance(
                money(asNum(a['balance']), '${a['currency']}'),
                menu: PopupMenuButton<String>(
                  tooltip: t('Hesap işlemleri'),
                  onSelected: (v) => switch (v) {
                    'add' => showAddTransaction(
                      context,
                      type: 'income',
                      accountId: '${a['id']}',
                    ),
                    'adjust' => _adjust(context, ref, a),
                    'edit' => _edit(context, ref, a),
                    _ => _setArchived(context, ref, a, true),
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'add', child: Text(t('Para ekle'))),
                    PopupMenuItem(
                      value: 'adjust',
                      child: Text(t('Bakiyeyi düzelt')),
                    ),
                    PopupMenuItem(value: 'edit', child: Text(t('Düzenle'))),
                    PopupMenuItem(value: 'archive', child: Text(t('Arşivle'))),
                  ],
                ),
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

  /// "Bakiyeyi düzelt": the person enters what is really left; the server
  /// records the difference as Other expenses or Other income.
  static Future<void> _adjust(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> a,
  ) async {
    final balance = num.parse((a['balance'] as num).toStringAsFixed(2));
    final actual = await showDialog<num>(
      context: context,
      builder: (_) => AdjustBalanceDialog(
        balance: balance,
        currency: '${a['currency']}',
      ),
    );
    if (actual == null || !context.mounted) return;
    if (balanceAdjustment(balance, actual) == null) return;
    await runAction(
      context,
      ref,
      _path,
      (api) => api.post('accounts/${a['id']}/adjust', {
        'actualBalance': actual,
        'expectedBalance': balance,
      }),
    );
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
            'Güncel bakiye = başlangıç bakiyesi + kayıtlı işlemler ($total). Bu tutarı değiştirmek eskisinin yerine geçer, üstüne eklemez. Para eklemek için hesap menüsünden Para ekle\'yi kullan.',
            'Current balance = opening balance + recorded transactions ($total). Changing this amount replaces it; it does not add to it. To add money, use Add money in the account menu.',
            'Aktueller Saldo = Anfangssaldo + erfasste Buchungen ($total). Eine Änderung ersetzt diesen Betrag, sie wird nicht addiert. Um Geld hinzuzufügen, nutze Geld hinzufügen im Kontomenü.',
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

/// The entry that turns [current] into [actual]: an expense when less is
/// left, income when more is, null when they already match. Same as
/// `lib/finance/balance-adjustment.ts` on the web.
({bool expense, num amount})? balanceAdjustment(num current, num actual) {
  final cents = (actual * 100).round() - (current * 100).round();
  if (cents == 0) return null;
  return (expense: cents < 0, amount: cents.abs() / 100);
}

/// Asks for the amount really left in an account and shows, before saving,
/// how the difference will be recorded. Pops the amount, or null.
class AdjustBalanceDialog extends StatefulWidget {
  const AdjustBalanceDialog({
    super.key,
    required this.balance,
    required this.currency,
  });

  final num balance;
  final String currency;

  @override
  State<AdjustBalanceDialog> createState() => _AdjustBalanceDialogState();
}

class _AdjustBalanceDialogState extends State<AdjustBalanceDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? get _preview {
    final actual = parseAmount(_controller.text);
    if (actual == null) return null;
    final change = balanceAdjustment(widget.balance, actual);
    if (change == null) {
      return t('Bakiye zaten tutuyor. Bir şey kaydedilmeyecek.');
    }
    final amount = money(change.amount, widget.currency);
    return change.expense
        ? tx(
            '$amount Diğer giderler olarak kaydedilecek.',
            '$amount will be recorded as Other expenses.',
            '$amount wird als Sonstige Ausgaben erfasst.',
          )
        : tx(
            '$amount Diğer gelir olarak kaydedilecek.',
            '$amount will be recorded as Other income.',
            '$amount wird als Sonstige Einnahmen erfasst.',
          );
  }

  void _save() {
    final actual = parseAmount(_controller.text);
    if (actual != null) Navigator.pop(context, actual);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return AlertDialog(
      title: Text(t('Bakiyeyi düzelt')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(
              'Bu hesapta gerçekte kalan tutarı gir. Komisyon, vergi ya da aktarım kesintisi gibi küçük farklar kaydedilir.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            tx(
              'Uygulamadaki bakiye: ${money(widget.balance, widget.currency)}',
              'Balance in the app: ${money(widget.balance, widget.currency)}',
              'Saldo in der App: ${money(widget.balance, widget.currency)}',
            ),
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
              signed: true,
            ),
            decoration: InputDecoration(
              labelText: '${t('Kalan tutar')} (${widget.currency})',
              helperText: preview,
              helperMaxLines: 3,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Vazgeç')),
        ),
        TextButton(
          onPressed: preview == null ? null : _save,
          child: Text(t('Kaydet')),
        ),
      ],
    );
  }
}

/// The balance on the right of an account, then its menu. Long amounts shrink
/// so the name keeps its place.
class _Balance extends StatelessWidget {
  const _Balance(this.amount, {required this.menu});

  final String amount;
  final Widget menu;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .36,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            amount,
            style: TextStyle(
              color: context.ink,
              fontSize: TypeScale.bodyLarge,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
      menu,
    ],
  );
}

/// Total balance, one line per currency, like the card on the web.
class _Totals extends StatelessWidget {
  const _Totals(this.accounts);

  final List<Map<String, dynamic>> accounts;

  @override
  Widget build(BuildContext context) {
    final totals = <String, num>{};
    for (final a in accounts) {
      totals.update(
        '${a['currency']}',
        (sum) => sum + asNum(a['balance']),
        ifAbsent: () => asNum(a['balance']),
      );
    }
    const soft = TextStyle(color: Color(0xFFC7CEE2));
    final count = accounts.length;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: heroGradient,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(t('Toplam bakiye'), style: soft),
          for (final MapEntry(:key, :value) in totals.entries)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                money(value, key),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          Text(
            tx(
              '$count aktif hesapta, para birimine göre',
              'Across $count active accounts, grouped by currency',
              'Über $count aktive Konten, nach Währung gruppiert',
            ),
            style: soft,
          ),
        ],
      ),
    );
  }
}

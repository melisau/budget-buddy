import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'analytics.dart' show shiftMonth;
import 'common.dart';
import 'data.dart';
import 'plan_math.dart';
import 'plan_widgets.dart';

const _categoryIcons = {
  'Housing': Icons.home_outlined,
  'Groceries': Icons.shopping_basket_outlined,
  'Dining': Icons.restaurant_outlined,
  'Transport': Icons.directions_bus_outlined,
  'Utilities': Icons.bolt_outlined,
  'Health': Icons.favorite_border,
  'Education': Icons.school_outlined,
  'Entertainment': Icons.movie_outlined,
  'Shopping': Icons.shopping_bag_outlined,
  'Subscriptions': Icons.repeat,
  'Personal care': Icons.spa_outlined,
  'Travel': Icons.flight_outlined,
  'Insurance': Icons.verified_user_outlined,
  'Debt payments': Icons.account_balance_outlined,
  'Gifts': Icons.card_giftcard,
  'Other expenses': Icons.payments_outlined,
};

/// How a monthly budget is going, same as the web's `lib/finance/budget-pace.ts`.
({double elapsed, int daysLeft, num? perDay, bool ahead}) budgetPace(
  num limit,
  num spent,
  String month,
  DateTime today,
) {
  final first = DateTime.parse('$month-01');
  final days = DateTime(first.year, first.month + 1, 0).day;
  final now = isoDate(today).substring(0, 7);
  final order = now.compareTo(month);
  final day = order == 0
      ? today.day
      : order > 0
      ? days
      : 0;
  final left = order == 0
      ? days - day + 1
      : order > 0
      ? 0
      : days;
  final remaining = limit - spent;
  return (
    elapsed: day / days,
    daysLeft: left,
    perDay: left > 0 && remaining > 0 ? remaining / left : null,
    ahead:
        order == 0 &&
        limit > 0 &&
        spent < limit &&
        spent / limit > day / days + .1,
  );
}

class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  String _month = currentMonth();
  bool _busy = false;

  String get _path => 'budgets?month=$_month';
  String get _totalPath => 'budgets/total?month=$_month';
  bool get _current => _month == currentMonth();
  String get _monthName =>
      DateFormat('MMMM yyyy', I18n.locale).format(DateTime.parse('$_month-01'));
  String _percent(num usage) =>
      NumberFormat.percentPattern(I18n.locale).format(usage / 100);

  Future<void> _edit(Map<String, dynamic> d, [Item? budget]) {
    final used = {for (final b in rows(d['budgets'])) '${b['categoryId']}'};
    return showFormSheet(
      context,
      title: budget == null
          ? t('Bütçe ekle')
          : categoryLabel('${budget['categoryName']}'),
      fields: [
        if (budget == null)
          FieldSpec(
            'categoryId',
            t('Kategori'),
            kind: FieldKind.category,
            options: (_) => {
              for (final c in rows(d['categories']))
                if (!used.contains('${c['id']}'))
                  '${c['id']}': categoryLabel('${c['name']}'),
            },
          ),
        FieldSpec(
          'amountLimit',
          t('Aylık limit'),
          kind: FieldKind.amount,
          initial: budget?['limit'],
        ),
      ],
      onSubmit: (v) async {
        final api = ref.read(apiProvider);
        budget == null
            ? await api.post('budgets', {...v, 'month': _month})
            : await api.patch('budgets/${budget['id']}', {
                'categoryId': budget['categoryId'],
                'amountLimit': v['amountLimit'],
                'month': _month,
              });
        ref.invalidate(pageProvider(_path));
      },
    );
  }

  Future<void> _editTotal(num? limit, num incomeThisMonth) => showFormSheet(
    context,
    title: tx(
      'Genel aylık bütçe',
      'Overall monthly budget',
      'Monatliches Gesamtbudget',
    ),
    fields: [
      FieldSpec(
        'amountLimit',
        t('Aylık limit'),
        kind: FieldKind.amount,
        initial:
            limit ?? (incomeThisMonth > 0 ? incomeThisMonth.round() : null),
      ),
    ],
    onSubmit: (v) async {
      await ref.read(apiProvider).put('budgets/total', {
        'month': _month,
        'amountLimit': v['amountLimit'],
      });
      ref.invalidate(pageProvider(_totalPath));
    },
  );

  /// Creates this month's budgets from the previous month's limits.
  Future<void> _copyPrevious() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    var message = tx(
      'Önceki ayın bütçeleri kopyalandı.',
      "Previous month's budgets copied.",
      'Budgets des Vormonats kopiert.',
    );
    try {
      final api = ref.read(apiProvider);
      final previous = rows(
        (await api.get('budgets?month=${shiftMonth(_month, -1)}'))['budgets'],
      );
      if (previous.isEmpty) {
        message = tx(
          'Önceki ayda bütçe yok.',
          'There are no budgets in the previous month.',
          'Im vorherigen Monat gibt es keine Budgets.',
        );
      }
      for (final b in previous) {
        await api.post('budgets', {
          'categoryId': b['categoryId'],
          'amountLimit': b['limit'],
          'month': _month,
        });
      }
    } catch (e) {
      message = '$e';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
    ref.invalidate(pageProvider(_path));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(pageProvider(_path));
    return Scaffold(
      appBar: AppBar(title: Text(t('Bütçeler'))),
      floatingActionButton: data.hasValue
          ? FloatingActionButton.extended(
              backgroundColor: brand,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: Text(t('Bütçe ekle')),
              onPressed: () => _edit(data.requireValue),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(pageProvider(_totalPath));
          return ref.refresh(pageProvider(_path).future);
        },
        child: data.when(
          skipLoadingOnRefresh: true,
          loading: () => const LoadingList(),
          error: (e, _) => ErrorRetry(
            message: '$e',
            onRetry: () => ref.invalidate(pageProvider(_path)),
          ),
          data: (d) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
            children: [_months(context), _total(context), ..._list(context, d)],
          ),
        ),
      ),
    );
  }

  Widget _months(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: tx('Önceki ay', 'Previous month', 'Vorheriger Monat'),
        icon: const Icon(Icons.chevron_left),
        onPressed: () => setState(() => _month = shiftMonth(_month, -1)),
      ),
      Expanded(
        child: Text(
          _monthName,
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700, color: context.ink),
        ),
      ),
      IconButton(
        tooltip: tx('Sonraki ay', 'Next month', 'Nächster Monat'),
        icon: const Icon(Icons.chevron_right),
        onPressed: () => setState(() => _month = shiftMonth(_month, 1)),
      ),
    ],
  );

  Widget _total(BuildContext context) {
    final d = ref.watch(pageProvider(_totalPath)).value;
    // Optional: the category budgets work without it.
    if (d == null || d['available'] != true) return const SizedBox();
    final currency = '${d['currency']}';
    String cash(num v) => money(v, currency);
    final spent = asNum(d['spent']), earned = asNum(d['income']);
    final limit = d['limit'] == null ? null : asNum(d['limit']);
    final pace = budgetPace(limit ?? 0, spent, _month, DateTime.now());
    final left = (limit ?? 0) - spent;
    Widget fact(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: context.muted, fontSize: 13)),
        Text(
          value,
          style: TextStyle(color: context.ink, fontWeight: FontWeight.w700),
        ),
      ],
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 12,
              children: [
                IconTile(
                  child: Icon(
                    Icons.account_balance_wallet_outlined,
                    color: context.accent,
                  ),
                ),
                Expanded(
                  child: Text(
                    tx(
                      'Genel aylık bütçe',
                      'Overall monthly budget',
                      'Monatliches Gesamtbudget',
                    ),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.ink,
                    ),
                  ),
                ),
                if (limit != null)
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_horiz, color: context.muted),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'edit', child: Text(t('Düzenle'))),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          t('Kaldır'),
                          style: TextStyle(color: context.expense),
                        ),
                      ),
                    ],
                    onSelected: (action) async {
                      if (action == 'edit') return _editTotal(limit, earned);
                      if (!await confirmDelete(
                            context,
                            tx(
                              'Genel aylık bütçe',
                              'Overall monthly budget',
                              'Monatliches Gesamtbudget',
                            ),
                          ) ||
                          !context.mounted) {
                        return;
                      }
                      await runAction(
                        context,
                        ref,
                        _totalPath,
                        (api) => api.delete('budgets/total', {'month': _month}),
                      );
                    },
                  ),
              ],
            ),
            if (limit == null) ...[
              Text(
                tx(
                  'Bu ay tüm harcamaların için tek bir üst sınır koy.',
                  'Set one limit for all spending this month.',
                  'Lege ein Limit für alle Ausgaben dieses Monats fest.',
                ),
                style: TextStyle(color: context.muted),
              ),
              Wrap(
                spacing: 28,
                runSpacing: 8,
                children: [
                  fact(t('Gelir'), cash(earned)),
                  fact(t('Gider'), cash(spent)),
                ],
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  side: BorderSide(color: context.line),
                ),
                onPressed: () => _editTotal(null, earned),
                child: Text(
                  tx(
                    'Genel bütçe belirle',
                    'Set an overall budget',
                    'Gesamtbudget festlegen',
                  ),
                ),
              ),
            ] else ...[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                spacing: 8,
                children: [
                  Text(
                    cash(left.abs()),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: left < 0 ? context.expense : context.ink,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      left < 0
                          ? tx('aşıldı', 'over the limit', 'über dem Limit')
                          : tx('kaldı', 'left', 'übrig'),
                      style: TextStyle(color: context.muted),
                    ),
                  ),
                ],
              ),
              BudgetBar(
                usage: asNum(d['usage']),
                status: '${d['status']}',
                elapsed: _current ? pace.elapsed : null,
              ),
              Wrap(
                spacing: 28,
                runSpacing: 8,
                children: [
                  fact(
                    tx('Harcanan', 'Spent', 'Ausgegeben'),
                    '${cash(spent)} / ${cash(limit)}',
                  ),
                  if (_current && pace.perDay != null)
                    fact(
                      tx(
                        'Kalan ${pace.daysLeft} gün için',
                        'For the next ${pace.daysLeft} days',
                        'Für ${pace.daysLeft} Tage',
                      ),
                      tx(
                        'günde ${cash(pace.perDay!)}',
                        '${cash(pace.perDay!)} a day',
                        '${cash(pace.perDay!)} pro Tag',
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _list(BuildContext context, Map<String, dynamic> d) {
    final items = [...rows(d['budgets'])]
      ..sort((a, b) => asNum(b['usage']).compareTo(asNum(a['usage'])));
    final currency = '${d['currency']}';
    final heading = PlanHeading(
      tx('Kategori bütçeleri', 'Category budgets', 'Kategoriebudgets'),
    );
    if (items.isEmpty) {
      return [
        heading,
        EmptyNote(
          tx(
            '$_monthName için bütçe yok. Market, ulaşım gibi kategorilere aylık sınır koy.',
            'No budgets for $_monthName. Set monthly limits for your categories.',
            'Keine Budgets für $_monthName. Lege Monatslimits für Kategorien fest.',
          ),
        ),
        const Gap(),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            side: BorderSide(color: context.line),
          ),
          onPressed: _busy ? null : _copyPrevious,
          icon: const Icon(Icons.copy_all_outlined),
          label: Text(
            tx(
              'Önceki ayı kopyala',
              'Copy previous month',
              'Vormonat kopieren',
            ),
          ),
        ),
      ];
    }
    final limit = items.fold<num>(0, (s, b) => s + asNum(b['limit']));
    final spent = items.fold<num>(0, (s, b) => s + asNum(b['spent']));
    final over = items.where((b) => b['status'] == 'exceeded').length;
    return [
      heading,
      SummaryCards([
        (
          label: tx('Toplam sınır', 'Total limit', 'Gesamtlimit'),
          value: money(limit, currency),
          note: tx(
            '${items.length} kategori',
            '${items.length} categories',
            '${items.length} Kategorien',
          ),
          color: null,
        ),
        (
          label: tx('Harcanan', 'Spent', 'Ausgegeben'),
          value: money(spent, currency),
          note: tx(
            '${_percent(limit > 0 ? spent / limit * 100 : 0)} kullanıldı',
            '${_percent(limit > 0 ? spent / limit * 100 : 0)} used',
            '${_percent(limit > 0 ? spent / limit * 100 : 0)} genutzt',
          ),
          color: null,
        ),
        (
          label: spent > limit
              ? tx('Aşılan', 'Over', 'Überschritten')
              : tx('Kalan', 'Left', 'Übrig'),
          value: money((limit - spent).abs(), currency),
          note: over > 0
              ? tx(
                  '$over kategoride sınır aşıldı',
                  '$over over the limit',
                  '$over über dem Limit',
                )
              : tx(
                  'Tüm kategoriler sınırın içinde',
                  'All categories are within their limits',
                  'Alle Kategorien liegen im Limit',
                ),
          color: spent > limit ? context.expense : null,
        ),
      ]),
      const Gap(),
      Card(
        child: Column(
          children: [
            for (final (i, b) in items.indexed) ...[
              if (i > 0) Divider(height: 1, color: context.line),
              _row(context, d, b, currency),
            ],
          ],
        ),
      ),
      if (_current)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(
            tx(
              'Çubuktaki ince çizgi ayın neresinde olduğunu gösterir.',
              'The thin line on a bar shows how far the month has gone.',
              'Der dünne Strich zeigt, wie weit der Monat fortgeschritten ist.',
            ),
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
        ),
    ];
  }

  Widget _row(
    BuildContext context,
    Map<String, dynamic> d,
    Item b,
    String currency,
  ) {
    final limit = asNum(b['limit']), spent = asNum(b['spent']);
    final left = limit - spent;
    final pace = budgetPace(limit, spent, _month, DateTime.now());
    final status = '${b['status']}';
    final ahead = status == 'safe' && pace.ahead;
    final name = categoryLabel('${b['categoryName']}');
    final color = status == 'exceeded'
        ? context.expense
        : status == 'safe' && !ahead
        ? context.income
        : PlanBadge.soon(context);
    final state = switch (status) {
      'exceeded' => tx('Limit aşıldı', 'Limit exceeded', 'Limit überschritten'),
      'critical' => tx('Neredeyse bitti', 'Nearly used', 'Fast aufgebraucht'),
      'approaching' => tx('Limite yaklaşıyor', 'Approaching', 'Bald am Limit'),
      _ =>
        ahead
            ? tx('Hızlı gidiyor', 'Going fast', 'Geht schnell')
            : tx('Yolunda', 'On track', 'Im Plan'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
      child: Row(
        children: [
          IconTile(
            child: Icon(
              _categoryIcons['${b['categoryName']}'] ?? Icons.category_outlined,
              size: 21,
              color: status == 'exceeded' ? context.expense : context.accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.ink,
                      ),
                    ),
                    Text(
                      '${money(spent, currency)} / ${money(limit, currency)}',
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  ],
                ),
                BudgetBar(
                  usage: asNum(b['usage']),
                  status: status,
                  elapsed: _current ? pace.elapsed : null,
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    Text(
                      '${_percent(asNum(b['usage']))} · $state',
                      style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      left >= 0
                          ? tx(
                              '${money(left, currency)} kaldı',
                              '${money(left, currency)} left',
                              '${money(left, currency)} übrig',
                            )
                          : tx(
                              '${money(-left, currency)} aşıldı',
                              '${money(-left, currency)} over',
                              '${money(-left, currency)} überschritten',
                            ),
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: context.muted),
            tooltip: name,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'edit', child: Text(t('Düzenle'))),
              PopupMenuItem(
                value: 'delete',
                child: Text(t('Sil'), style: TextStyle(color: context.expense)),
              ),
            ],
            onSelected: (action) async {
              if (action == 'edit') return _edit(d, b);
              if (!await confirmDelete(context, name) || !context.mounted) {
                return;
              }
              await runAction(
                context,
                ref,
                _path,
                (api) => api.delete('budgets/${b['id']}'),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Progress with a thin mark for how much of the month has passed.
class BudgetBar extends StatelessWidget {
  const BudgetBar({
    super.key,
    required this.usage,
    required this.status,
    this.elapsed,
  });

  final num usage;
  final String status;
  final double? elapsed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 15,
    child: LayoutBuilder(
      builder: (context, box) => Stack(
        alignment: Alignment.centerLeft,
        children: [
          LinearProgressIndicator(
            value: (usage / 100).clamp(0, 1).toDouble(),
            minHeight: 9,
            borderRadius: BorderRadius.circular(4),
            color: switch (status) {
              'exceeded' => context.expense,
              'safe' => context.accent,
              _ => const Color(0xFFD98B1F),
            },
            backgroundColor: context.soft,
          ),
          if (elapsed != null)
            Positioned(
              left: (box.maxWidth * elapsed! - 1).clamp(0, box.maxWidth - 2),
              child: Container(
                width: 2,
                height: 15,
                color: context.ink.withValues(alpha: .55),
              ),
            ),
        ],
      ),
    ),
  );
}

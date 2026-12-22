import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import 'brand_badge.dart';
import 'category_chips.dart';
import 'common.dart';
import 'data.dart';
import 'plan_math.dart';
import 'plan_widgets.dart';
import 'side_scroll.dart';

const _path = 'recurring';

Map<String, String> get _frequencies => {
  'weekly': t('Haftalık'),
  'monthly': t('Aylık'),
  'yearly': t('Yıllık'),
};

/// The usual choices; anything else is "custom".
const _common = ['weekly:1', 'monthly:1', 'monthly:3', 'monthly:6', 'yearly:1'];

Map<String, String> get _units => {
  'weekly': tx('hafta', 'weeks', 'Wochen'),
  'monthly': tx('ay', 'months', 'Monate'),
  'yearly': tx('yıl', 'years', 'Jahre'),
};

String _frequencyText(Object? frequency, int interval) {
  if (interval == 1) return _frequencies[frequency] ?? '$frequency';
  final suffix = switch (frequency) {
    'weekly' => 'haftada',
    'yearly' => 'yılda',
    _ => 'ayda',
  };
  return tx(
    '$interval $suffix bir',
    'Every $interval ${_units[frequency]}',
    'Alle $interval ${_units[frequency]}',
  );
}

int _intervalOf(Item? item) => asNum(item?['interval'] ?? 1).toInt();

/// What the add form starts with.
enum RecurringPreset { subscription, bill, income }

Map<String, String> get _reminders => {
  '': tx(
    'Hatırlatma yok (otomatik kaydedilir)',
    'No reminder (recorded automatically)',
    'Keine Erinnerung (automatisch erfasst)',
  ),
  '0': tx('Ödeme günü hatırlat', 'Remind on the day', 'Am Tag erinnern'),
  for (final days in ['1', '3'])
    days: tx(
      '$days gün önce hatırlat',
      'Remind $days ${days == '1' ? 'day' : 'days'} before',
      '$days ${days == '1' ? 'Tag' : 'Tage'} vorher erinnern',
    ),
  '7': tx(
    '1 hafta önce hatırlat',
    'Remind 1 week before',
    '1 Woche vorher erinnern',
  ),
};

const _categoryIcons = {
  'Housing': Icons.home_outlined,
  'Utilities': Icons.bolt_outlined,
  'Transport': Icons.directions_car_outlined,
  'Health': Icons.favorite_border,
  'Education': Icons.school_outlined,
  'Insurance': Icons.verified_user_outlined,
  'Salary': Icons.work_outline,
  'Freelance income': Icons.laptop_mac,
  'Investment income': Icons.trending_up,
};

/// A suggestion that fills the name and the category.
class QuickPick {
  const QuickPick(this.title, this.kind, this.type, this.category, [this.icon]);

  final String title;
  final String kind;
  final String type;
  final String category;
  final IconData? icon;
}

/// Rent and the brands not on the list yet, then the usual kinds of income.
List<QuickPick> quickPicks(List<Item> items) {
  final used = {for (final i in items) brandFor('${i['title']}')};
  return [
    QuickPick(
      tx('Kira', 'Rent', 'Miete'),
      'regular',
      'expense',
      'Housing',
      Icons.home_outlined,
    ),
    for (final name in subscriptionBrands.keys)
      if (!used.contains(name))
        QuickPick(name, 'subscription', 'expense', 'Subscriptions'),
    QuickPick(
      tx('Maaş', 'Salary', 'Gehalt'),
      'regular',
      'income',
      'Salary',
      Icons.work_outline,
    ),
    QuickPick(
      tx('Kira geliri', 'Rental income', 'Mieteinnahmen'),
      'regular',
      'income',
      'Other income',
      Icons.home_outlined,
    ),
    QuickPick(
      tx('Serbest çalışma', 'Freelance work', 'Freiberufliche Arbeit'),
      'regular',
      'income',
      'Freelance income',
      Icons.laptop_mac,
    ),
    QuickPick(
      tx('Yatırım geliri', 'Investment income', 'Kapitalerträge'),
      'regular',
      'income',
      'Investment income',
      Icons.trending_up,
    ),
  ];
}

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> data, {
    Item? item,
    RecurringPreset preset = RecurringPreset.bill,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => RecurringForm(
      data: data,
      item: item,
      preset: preset,
      onSubmit: (body) async {
        final api = ref.read(apiProvider);
        item == null
            ? await api.post(_path, body)
            : await api.patch('$_path/${item['id']}', body);
        ref.invalidate(pageProvider(_path));
      },
    ),
  );

  @override
  Widget build(BuildContext context) => ApiPage(
    title: t('Düzenli Ödemeler'),
    path: _path,
    builder: (context, ref, d) {
      if (d['available'] == false) {
        return [EmptyNote(t('Bu özellik şu an kullanılamıyor.'))];
      }
      final items = rows(d['items']);
      final currency = '${d['currency']}';
      final add = _addCard(context, ref, d);
      if (items.isEmpty) {
        return [
          add,
          const Gap(),
          EmptyNote(
            tx(
              'Netflix, kira, maaş gibi tekrarlananları bir kez ekle; tarihi gelince biz hatırlayalım.',
              'Add Netflix, rent or your salary once; we keep track of the dates.',
              'Füge Netflix, Miete oder Gehalt einmal hinzu; wir behalten die Termine im Blick.',
            ),
          ),
        ];
      }
      final summary = summarizeRecurring(items);
      final subscriptions = items.where(isSubscriptionItem).toList();
      final regular = items.where((i) => !isSubscriptionItem(i)).toList();
      final monthly = summarizeRecurring(subscriptions).expense;
      final next = summary.next;
      String active(int count) =>
          tx('$count aktif kayıt', '$count active', '$count aktiv');
      return [
        add,
        const SizedBox(height: 16),
        SummaryCards([
          (
            label: tx('Aylık gider', 'Monthly expenses', 'Monatliche Ausgaben'),
            value: money(summary.expense, currency),
            note: active(summary.expenseCount),
            color: summary.expense > 0 ? context.expense : null,
          ),
          (
            label: tx('Aylık gelir', 'Monthly income', 'Monatl. Einnahmen'),
            value: money(summary.income, currency),
            note: active(summary.incomeCount),
            color: summary.income > 0 ? context.income : null,
          ),
          (
            label: tx('Sıradaki ödeme', 'Next payment', 'Nächste Zahlung'),
            value: next == null ? '—' : money(asNum(next['amount']), currency),
            note: next == null
                ? tx(
                    'Yaklaşan ödeme yok',
                    'No upcoming payments',
                    'Keine anstehenden Zahlungen',
                  )
                : '${next['title']} · ${shortDate('${next['nextDate']}')}',
            color: null,
          ),
        ]),
        if (subscriptions.isNotEmpty) ...[
          PlanHeading(
            t('Abonelikler'),
            trailing: '${t('Aylık')} ${money(monthly, currency)}',
          ),
          _list(context, ref, d, subscriptions, currency),
        ],
        if (regular.isNotEmpty) ...[
          PlanHeading(
            tx(
              'Düzenli gelir ve giderler',
              'Regular income and expenses',
              'Regelmäßige Einnahmen und Ausgaben',
            ),
          ),
          _list(context, ref, d, regular, currency),
        ],
      ];
    },
  );

  /// The page's main action, in plain sight: what do you want to add?
  Widget _addCard(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> data,
  ) => Row(
    spacing: 12,
    children: [
      for (final (preset, label, icon) in [
        (
          RecurringPreset.subscription,
          tx('Abonelik', 'Subscription', 'Abo'),
          Icons.subscriptions_outlined,
        ),
        (
          RecurringPreset.bill,
          tx('Fatura / kira', 'Bill / rent', 'Rechnung / Miete'),
          Icons.receipt_long_outlined,
        ),
        (
          RecurringPreset.income,
          tx('Gelir', 'Income', 'Einnahme'),
          Icons.payments_outlined,
        ),
      ])
        Expanded(
          child: Card(
            clipBehavior: Clip.antiAlias,
            color: preset == RecurringPreset.subscription ? brand : null,
            child: Semantics(
              button: true,
              label: tx('$label ekle', 'Add $label', '$label hinzufügen'),
              excludeSemantics: true,
              onTap: () => _open(context, ref, data, preset: preset),
              child: InkWell(
                onTap: () => _open(context, ref, data, preset: preset),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 8,
                  ),
                  child: Column(
                    spacing: 8,
                    children: [
                      Icon(
                        icon,
                        color: preset == RecurringPreset.subscription
                            ? Colors.white
                            : context.accent,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '+ $label',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: preset == RecurringPreset.subscription
                                ? Colors.white
                                : context.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _list(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> data,
    List<Item> items,
    String currency,
  ) => Card(
    child: Column(
      children: [
        for (final (index, item) in items.indexed) ...[
          if (index > 0) Divider(height: 1, color: context.line),
          _row(context, ref, data, item, currency),
        ],
      ],
    ),
  );

  Widget? _due(BuildContext context, Item item) {
    if (item['active'] != true) {
      return PlanBadge(tx('Duraklatıldı', 'Paused', 'Pausiert'));
    }
    final days = daysLeft(item['nextDate'], DateTime.now());
    if (days == null || days > 7) return null;
    return PlanBadge(
      days < 0
          ? tx(
              'Onay bekliyor',
              'Waiting for confirmation',
              'Wartet auf Bestätigung',
            )
          : days == 0
          ? tx('Bugün', 'Today', 'Heute')
          : tx(
              '$days gün kaldı',
              days == 1 ? '1 day left' : '$days days left',
              days == 1 ? 'Noch 1 Tag' : 'Noch $days Tage',
            ),
      color: PlanBadge.soon(context),
    );
  }

  Widget _row(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> data,
    Item item,
    String currency,
  ) {
    final active = item['active'] == true;
    final isIncome = item['type'] == 'income';
    final brandName = brandFor('${item['title']}');
    final category = '${item['categoryName'] ?? ''}';
    final muted = TextStyle(color: context.muted, fontSize: 13);
    final badge = _due(context, item);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(
        children: [
          Opacity(
            opacity: active ? 1 : .5,
            child: IconTile(
              child: brandName != null
                  ? BrandBadge(brandName)
                  : Icon(
                      _categoryIcons[category] ??
                          (isIncome ? Icons.south_west : Icons.repeat),
                      size: 21,
                      color: isIncome ? context.income : context.muted,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item['title']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: active ? context.ink : context.muted,
                  ),
                ),
                Text(
                  [
                    _frequencyText(item['frequency'], _intervalOf(item)),
                    if (category.isNotEmpty) categoryLabel(category),
                  ].join(' · '),
                  style: muted,
                ),
                if (item['reminderDays'] != null)
                  Text(
                    _reminders['${item['reminderDays']}'] ?? '',
                    style: muted,
                  ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (active)
                      Text(
                        shortDate('${item['nextDate']}'),
                        style: TextStyle(color: context.ink, fontSize: 13),
                      ),
                    ?badge,
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isIncome ? '+' : '−'}${money(asNum(item['amount']), currency)}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: !active
                      ? context.muted
                      : isIncome
                      ? context.income
                      : context.expense,
                ),
              ),
              if (item['frequency'] != 'monthly' || _intervalOf(item) != 1)
                Text(
                  tx(
                    'aylık ${money(asNum(item['monthlyAmount']), currency)}',
                    '${money(asNum(item['monthlyAmount']), currency)} a month',
                    'mtl. ${money(asNum(item['monthlyAmount']), currency)}',
                  ),
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
            ],
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: context.muted),
            tooltip: tx(
              '${item['title']}: diğer işlemler',
              '${item['title']}: more actions',
              '${item['title']}: weitere Aktionen',
            ),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'toggle',
                child: Text(
                  active
                      ? tx('Duraklat', 'Pause', 'Pausieren')
                      : tx('Devam ettir', 'Resume', 'Fortsetzen'),
                ),
              ),
              PopupMenuItem(value: 'edit', child: Text(t('Düzenle'))),
              PopupMenuItem(
                value: 'delete',
                child: Text(t('Sil'), style: TextStyle(color: context.expense)),
              ),
            ],
            onSelected: (action) async {
              if (action == 'edit') {
                return _open(context, ref, data, item: item);
              }
              if (action == 'delete' &&
                  (!await confirmDelete(context, '${item['title']}') ||
                      !context.mounted)) {
                return;
              }
              await runAction(
                context,
                ref,
                _path,
                (api) async => action == 'delete'
                    ? await api.delete('$_path/${item['id']}')
                    : await api.patch('$_path/${item['id']}', {
                        'active': !active,
                      }),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Adds or edits one recurring item.
class RecurringForm extends StatefulWidget {
  const RecurringForm({
    super.key,
    required this.data,
    required this.onSubmit,
    this.item,
    this.preset = RecurringPreset.bill,
  });

  final RecurringPreset preset;
  final Map<String, dynamic> data;
  final Item? item;
  final Future<void> Function(Map<String, dynamic> body) onSubmit;

  @override
  State<RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<RecurringForm> {
  final _form = GlobalKey<FormState>();
  bool get _subscribing => widget.preset == RecurringPreset.subscription;
  String get _subscriptionCategory => _categoryId(
    const QuickPick('', 'subscription', 'expense', 'Subscriptions'),
  );
  late final _title = TextEditingController(text: _text('title'));
  late final _amount = TextEditingController(text: _text('amount'));
  late String _kind = _text('kind', _subscribing ? 'subscription' : 'regular');
  late String _type = _text(
    'type',
    widget.preset == RecurringPreset.income ? 'income' : 'expense',
  );
  late String _category = _text(
    'categoryId',
    _subscribing ? _subscriptionCategory : '',
  );
  late String _account = _text('accountId');
  late String _frequency = _text('frequency', 'monthly');
  late final _interval = TextEditingController(text: _text('interval', '1'));
  late bool _custom = !_common.contains('$_frequency:${_interval.text}');
  late String _start = _text('startDate', isoDate(DateTime.now()));
  late String _end = _text('endDate');
  late String _reminder = _text('reminderDays');
  late String _group = _text('sharedFamilyGroupId');
  bool? _recordPast;

  /// Payment dates already behind us for a new item that starts in the past.
  List<String> get _pastDates => widget.item != null
      ? const []
      : pastOccurrences(
          _start,
          _frequency,
          DateTime.now(),
          interval: int.tryParse(_interval.text) ?? 1,
          end: _end,
        );
  bool get _recordsPast => _recordPast ?? _pastDates.length == 1;
  late final _picks = quickPicks(rows(widget.data['items']));
  bool _busy = false;
  String? _error;

  String _text(String key, [String fallback = '']) =>
      widget.item?[key]?.toString() ?? fallback;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _interval.dispose();
    super.dispose();
  }

  bool _picked(QuickPick pick) =>
      pick.kind == _kind && pick.type == _type && pick.title == _title.text;

  String _categoryId(QuickPick pick) {
    for (final c in rows(widget.data['categories'])) {
      if (c['type'] == pick.type && c['name'] == pick.category) {
        return '${c['id']}';
      }
    }
    return '';
  }

  void _pick(QuickPick pick) => setState(() {
    if (_picked(pick)) {
      _kind = _subscribing ? 'subscription' : 'regular';
      _title.clear();
      _category = _subscribing ? _subscriptionCategory : '';
    } else {
      _kind = pick.kind;
      _title.text = pick.title;
      _category = _categoryId(pick);
    }
  });

  /// Income is never a subscription; a suggested name does not carry over.
  void _changeType(String type) {
    if (type == _type) return;
    setState(() {
      if (widget.item == null && _picks.any(_picked)) _title.clear();
      _type = type;
      _kind = 'regular';
      _category = '';
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onSubmit({
        'kind': _kind,
        'type': _type,
        'title': _title.text.trim(),
        'amount': parseAmount(_amount.text),
        'category': _category,
        'account': _account,
        'frequency': _frequency,
        'interval': int.parse(_interval.text),
        'startDate': _start,
        'endDate': _end,
        'reminderDays': _reminder,
        'sharedFamilyGroupId': _group,
        if (_pastDates.isNotEmpty) 'recordPast': _recordsPast,
      });
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.outcomeUnknown) {
        Navigator.pop(context);
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
      setState(() {
        _error = e.message;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = t('Bir sorun oluştu. Lütfen tekrar deneyin.');
        _busy = false;
      });
    }
  }

  Widget _choice(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    isExpanded: true,
    initialValue: options.containsKey(value) ? value : null,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final o in options.entries)
        DropdownMenuItem(
          value: o.key,
          child: Text(o.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => onChanged(v ?? ''),
  );

  Widget _pastPayments() {
    final dates = _pastDates;
    final income = _type == 'income';
    final currency = '${widget.data['currency'] ?? 'TRY'}';
    final amount = parseAmount(_amount.text) ?? 0;
    final note = dates.length == 1
        ? tx(
            '${shortDate(dates.first)} tarihli ödeme işlemlerine eklenir.',
            'The payment on ${shortDate(dates.first)} is added to your transactions.',
            'Die Zahlung vom ${shortDate(dates.first)} wird zu deinen Transaktionen hinzugefügt.',
          )
        : tx(
            '${dates.length} ödeme, toplam ${money(amount * dates.length, currency)}, işlemlerine eklenir.',
            '${dates.length} payments, ${money(amount * dates.length, currency)} in total, are added to your transactions.',
            '${dates.length} Zahlungen, insgesamt ${money(amount * dates.length, currency)}, werden zu deinen Transaktionen hinzugefügt.',
          );
    return CheckboxListTile(
      key: const Key('record-past'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: _recordsPast,
      onChanged: (v) => setState(() => _recordPast = v ?? false),
      title: Text(
        income
            ? tx(
                'Başlangıç tarihinden beri bu gelir geldi',
                'This income already arrived since the start date',
                'Seit dem Startdatum bereits eingegangen',
              )
            : tx(
                'Başlangıç tarihinden beri bu ödeme yapıldı',
                'This was already paid since the start date',
                'Seit dem Startdatum bereits bezahlt',
              ),
      ),
      subtitle: Text(note),
    );
  }

  Widget _date(
    String label,
    String value,
    ValueChanged<String> onChanged, {
    bool optional = false,
  }) => InkWell(
    onTap: () async {
      final first = optional
          ? DateTime.tryParse(_start) ?? DateTime(2015)
          : DateTime(2015);
      var initial = DateTime.tryParse(value) ?? DateTime.now();
      if (initial.isBefore(first)) initial = first;
      final picked = await showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: first,
        lastDate: DateTime(2100),
      );
      if (picked != null && mounted) setState(() => onChanged(isoDate(picked)));
    },
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: optional && value.isNotEmpty
            ? IconButton(
                tooltip: tx('Temizle', 'Clear', 'Löschen'),
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => onChanged('')),
              )
            : const Icon(Icons.calendar_today, size: 18),
      ),
      child: Text(value.isEmpty ? t('Seçilmedi') : shortDate(value)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final groups = rows(widget.data['familyGroups']);
    final none = tx('Varsayılan hesap', 'Default account', 'Standardkonto');
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Text(
                      widget.item != null
                          ? t('Düzenle')
                          : switch (widget.preset) {
                              RecurringPreset.subscription => tx(
                                'Abonelik ekle',
                                'Add subscription',
                                'Abo hinzufügen',
                              ),
                              RecurringPreset.bill => tx(
                                'Düzenli gider ekle',
                                'Add recurring expense',
                                'Regelmäßige Ausgabe hinzufügen',
                              ),
                              RecurringPreset.income => tx(
                                'Düzenli gelir ekle',
                                'Add recurring income',
                                'Regelmäßige Einnahme hinzufügen',
                              ),
                            },
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    if (!_subscribing) ...[
                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment(
                            value: 'expense',
                            icon: const Icon(Icons.remove),
                            label: Text(t('Gider')),
                          ),
                          ButtonSegment(
                            value: 'income',
                            icon: const Icon(Icons.add),
                            label: Text(t('Gelir')),
                          ),
                        ],
                        selected: {_type},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) => _changeType(v.first),
                      ),
                    ],
                    if (widget.item == null)
                      SideScroll(
                        key: ValueKey(_type),
                        children: [
                          for (final pick in _picks.where(
                            (p) =>
                                p.type == _type &&
                                (p.kind == 'subscription') == _subscribing,
                          ))
                            ChoiceChip(
                              showCheckmark: false,
                              avatar: pick.icon != null
                                  ? Icon(pick.icon, color: context.accent)
                                  : BrandBadge(pick.title, size: 18),
                              label: Text(pick.title),
                              selected: _picked(pick),
                              onSelected: (_) => _pick(pick),
                            ),
                        ],
                      ),
                    TextFormField(
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: tx('Ad', 'Name', 'Name'),
                        counterText: '',
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (v) => (v ?? '').trim().length < 2
                          ? t('En az 2 karakter girin.')
                          : null,
                    ),
                    TextFormField(
                      controller: _amount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: InputDecoration(labelText: t('Tutar')),
                      validator: (v) => (parseAmount(v ?? '') ?? 0) > 0
                          ? null
                          : t('Geçerli bir tutar girin.'),
                    ),
                    CategoryChips(
                      key: ValueKey('category-$_type-$_category'),
                      options: {
                        for (final c in rows(widget.data['categories']))
                          if (c['type'] == _type)
                            '${c['id']}': categoryLabel('${c['name']}'),
                      },
                      value: _category.isEmpty ? null : _category,
                      onChanged: (v) => setState(() => _category = v),
                    ),
                    _choice(
                      t('Sıklık'),
                      _custom ? 'custom' : '$_frequency:${_interval.text}',
                      {
                        for (final value in _common)
                          value: _frequencyText(
                            value.split(':').first,
                            int.parse(value.split(':').last),
                          ),
                        'custom': tx('Özel…', 'Custom…', 'Eigene…'),
                      },
                      (v) => setState(() {
                        _custom = v == 'custom';
                        _frequency = _custom ? 'monthly' : v.split(':').first;
                        _interval.text = _custom ? '2' : v.split(':').last;
                      }),
                    ),
                    if (_custom)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _interval,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: InputDecoration(
                                labelText: tx('Kaçta bir?', 'Every', 'Alle'),
                              ),
                              validator: (v) {
                                final n = int.tryParse(v ?? '') ?? 0;
                                return n >= 1 && n <= 60 ? null : '1–60';
                              },
                            ),
                          ),
                          Expanded(
                            child: _choice(
                              tx('Birim', 'Unit', 'Einheit'),
                              _frequency,
                              _units,
                              (v) => _frequency = v,
                            ),
                          ),
                        ],
                      ),
                    _date(
                      tx(
                        'İlk / sonraki ödeme tarihi',
                        'First / next payment date',
                        'Erstes / nächstes Zahlungsdatum',
                      ),
                      _start,
                      (v) => _start = v,
                    ),
                    if (_pastDates.isNotEmpty) _pastPayments(),
                    _date(
                      tx(
                        'Bitiş tarihi (isteğe bağlı)',
                        'End date (optional)',
                        'Enddatum (optional)',
                      ),
                      _end,
                      (v) => _end = v,
                      optional: true,
                    ),
                    _choice(
                      tx('Hatırlatma', 'Reminder', 'Erinnerung'),
                      _reminder,
                      _reminders,
                      (v) => _reminder = v,
                    ),
                    _choice(t('Hesap'), _account, {
                      '': none,
                      for (final a in rows(widget.data['accounts']))
                        '${a['id']}': '${a['name']}',
                    }, (v) => _account = v),
                    if (groups.isNotEmpty)
                      _choice(
                        tx(
                          'Aileyle paylaş',
                          'Share with family',
                          'Mit Familie teilen',
                        ),
                        _group,
                        {
                          '': tx(
                            'Paylaşma (yalnızca sen görürsün)',
                            "Don't share (only you)",
                            'Nicht teilen (nur du)',
                          ),
                          for (final g in groups) '${g['id']}': '${g['name']}',
                        },
                        (v) => _group = v,
                      ),
                  ],
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(color: context.expense)),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? t('Kaydediliyor…') : t('Kaydet')),
            ),
          ],
        ),
      ),
    );
  }
}

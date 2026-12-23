import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'chart_zoom.dart';
import 'common.dart';
import 'sticky_touch.dart';
import 'plan_math.dart';
import 'plan_widgets.dart';

/// `yyyy-MM`, [by] months away from [month].
String shiftMonth(String month, int by) {
  final date = DateTime.parse('$month-01');
  final moved = DateTime(date.year, date.month + by);
  return '${moved.year}-${'${moved.month}'.padLeft(2, '0')}';
}

/// Relative change, or null when there is too little before to compare with.
double? changeFrom(num now, num before) =>
    before > 0 && now <= before * 10 ? (now - before) / before : null;

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  static String get _now => isoDate(DateTime.now()).substring(0, 7);
  int _period = 1;
  String _month = _now;
  String _show = 'all';
  bool _allCategories = false;
  String _scope = 'personal';
  String _account = 'all';

  /// Null until one is chosen: the server starts with the user's currency.
  String? _currency;
  Map<String, dynamic>? _last;

  String get _path =>
      'analytics?${Uri(queryParameters: {'period': '$_period', 'month': _month, 'scope': _scope, 'account': _account, 'currency': ?_currency}).query}';

  String _monthName(String month) =>
      DateFormat('MMMM yyyy', I18n.locale).format(DateTime.parse('$month-01'));

  String _percent(num value, [int digits = 0]) => (NumberFormat.percentPattern(
    I18n.locale,
  )..maximumFractionDigits = digits).format(value);

  String _compact(num value) =>
      NumberFormat.compact(locale: I18n.locale).format(value);

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(pageProvider(_path));
    if (async.hasValue) _last = async.value;
    // The previous period stays on screen while the next one loads.
    final data = async.value ?? (async.hasError ? null : _last);
    return Scaffold(
      appBar: AppBar(title: Text(t('Analiz'))),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(pageProvider(_path).future),
        child: async.hasError && data == null
            ? ErrorRetry(
                message: '${async.error}',
                onRetry: () => ref.invalidate(pageProvider(_path)),
              )
            : data == null
            ? const LoadingList()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                children: [
                  _controls(context),
                  _viewBar(context, data),
                  const Gap(),
                  if (async.isLoading)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                  ..._body(context, data),
                ],
              ),
      ),
    );
  }

  /// What the figures cover, and a button to change it.
  Widget _viewBar(BuildContext context, Map<String, dynamic> data) {
    final filters = data['filters'] as Map<String, dynamic>;
    final accounts = rows(filters['accounts']);
    final groups = rows(filters['familyGroups']);
    String name(List<Map<String, dynamic>> list, String id, String fallback) {
      for (final i in list) {
        if ('${i['id']}' == id) return '${i['name']}';
      }
      return fallback;
    }

    final scope = _scope == 'personal'
        ? tx('Kişisel', 'Personal', 'Persönlich')
        : name(groups, _scope.replaceFirst('family:', ''), t('Aile Grubu'));
    final account = _account == 'all'
        ? tx('Tüm hesaplar', 'All accounts', 'Alle Konten')
        : name(accounts, _account, t('Hesap'));
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          backgroundColor: context.surface,
          side: BorderSide(color: context.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: () => _pickView(accounts, groups, filters),
        icon: const Icon(Icons.tune, size: 19),
        label: Text(
          '$scope · $account · ${filters['currency']}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Future<void> _pickView(
    List<Map<String, dynamic>> accounts,
    List<Map<String, dynamic>> groups,
    Map<String, dynamic> filters,
  ) async {
    var scope = _scope, account = _account;
    var currency = _currency ?? '${filters['currency']}';
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, update) {
          Widget section(
            String title,
            List<(String, String)> options,
            String value,
            void Function(String)? pick,
          ) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(title, style: TextStyle(color: sheet.muted)),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (id, label) in options)
                    ChoiceChip(
                      label: Text(label),
                      selected: id == value,
                      onSelected: pick == null
                          ? null
                          : (_) => update(() => pick(id)),
                    ),
                ],
              ),
            ],
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                Text(
                  tx('Görünüm', 'View', 'Ansicht'),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: sheet.ink,
                  ),
                ),
                section(
                  tx('Kapsam', 'Scope', 'Bereich'),
                  [
                    ('personal', tx('Kişisel', 'Personal', 'Persönlich')),
                    for (final g in groups)
                      ('family:${g['id']}', '${g['name']}'),
                  ],
                  scope,
                  (id) {
                    if (id != scope) account = 'all';
                    scope = id;
                  },
                ),
                // Another scope has its own accounts, known after it is applied.
                if (scope == _scope)
                  section(
                    t('Hesap'),
                    [
                      (
                        'all',
                        tx('Tüm hesaplar', 'All accounts', 'Alle Konten'),
                      ),
                      for (final a in accounts)
                        ('${a['id']}', '${a['name']} · ${a['currency']}'),
                    ],
                    account,
                    (id) {
                      account = id;
                      for (final a in accounts) {
                        if ('${a['id']}' == id) currency = '${a['currency']}';
                      }
                    },
                  ),
                section(
                  t('Para birimi'),
                  [
                    for (final c
                        in (filters['currencies'] as List?) ??
                            const ['TRY', 'EUR', 'USD', 'GBP'])
                      ('$c', '$c'),
                  ],
                  currency,
                  account == 'all' ? (id) => currency = id : null,
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(sheet, true),
                  child: Text(tx('Uygula', 'Apply', 'Anwenden')),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (apply != true || !mounted) return;
    setState(() {
      _scope = scope;
      _account = account;
      _currency = currency;
    });
  }

  Widget _controls(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final p in const [1, 3, 6, 12])
                  ButtonSegment(
                    value: p,
                    label: FittedBox(
                      child: Text(
                        tx(
                          '$p ay',
                          p == 1 ? '1 month' : '$p mo',
                          p == 1 ? '1 Mon.' : '$p Mon.',
                        ),
                      ),
                    ),
                  ),
              ],
              selected: {_period},
              onSelectionChanged: (v) => setState(() => _period = v.first),
            ),
          ),
          Row(
            children: [
              IconButton(
                tooltip: tx('Önceki ay', 'Previous month', 'Vorheriger Monat'),
                icon: const Icon(Icons.chevron_left),
                onPressed: () =>
                    setState(() => _month = shiftMonth(_month, -1)),
              ),
              Expanded(
                child: Text(
                  _monthName(_month),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: context.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: tx('Sonraki ay', 'Next month', 'Nächster Monat'),
                icon: const Icon(Icons.chevron_right),
                onPressed: _month.compareTo(_now) >= 0
                    ? null
                    : () => setState(() => _month = shiftMonth(_month, 1)),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  List<Widget> _body(BuildContext context, Map<String, dynamic> d) {
    final overview = d['overview'] as Map<String, dynamic>?;
    final currency = '${(d['filters'] as Map)['currency']}';
    if (overview == null) {
      return [
        EmptyNote(
          tx(
            'Analiz sunucuda güncelleniyor. Biraz sonra tekrar dene.',
            'Analytics is being updated on the server. Try again soon.',
            'Die Analyse wird auf dem Server aktualisiert. Versuche es bald erneut.',
          ),
        ),
      ];
    }
    final period = asNum((d['filters'] as Map)['period']).toInt();
    final series = d['series'] as Map<String, dynamic>;
    final points = rows(series['points']);
    final granularity = '${series['granularity']}';
    String cash(Object? v) => money(asNum(v), currency);
    final rate = overview['savingsRate'] as num?;
    return [
      _kpis(context, overview, period, cash, rate),
      if (asNum(overview['transactions']) == 0) ...[
        const Gap(),
        EmptyNote(
          tx(
            'Bu dönemde işlem yok. Başka bir ay ya da dönem seç.',
            'No transactions in this period. Choose another one.',
            'Keine Transaktionen in diesem Zeitraum. Wähle einen anderen.',
          ),
        ),
      ] else ...[
        const Gap(),
        _flow(context, points, granularity, overview, cash),
        const Gap(),
        _categories(context, rows(overview['categories']), cash),
        const Gap(),
        _pace(context, overview, points, granularity, cash),
        const Gap(),
        _weekdays(context, rows(overview['weekdays'])),
        PlanHeading(t('En büyük giderler')),
        if (rows(overview['topExpenses']).isEmpty)
          EmptyNote(
            tx(
              'Bu dönemde gider yok.',
              'No expenses in this period.',
              'Keine Ausgaben in diesem Zeitraum.',
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final e in rows(overview['topExpenses']).take(6))
                  TransactionTile(
                    title: '${e['title']}',
                    subtitle:
                        '${categoryLabel('${e['category']}')} · ${shortDate('${e['date']}')}',
                    amount: asNum(e['amount']),
                    isIncome: false,
                    currency: currency,
                  ),
              ],
            ),
          ),
      ],
    ];
  }

  Widget _kpis(
    BuildContext context,
    Map<String, dynamic> o,
    int period,
    String Function(Object?) cash,
    num? rate,
  ) {
    final now = o['toDate'] as Map, before = o['previous'] as Map;
    Widget delta(String key, bool upIsGood) {
      final value = changeFrom(asNum(now[key]), asNum(before[key]));
      if (value == null) {
        return Text(
          tx('karşılaştırılamıyor', 'no comparison', 'kein Vergleich'),
          style: TextStyle(color: context.muted, fontSize: 12),
        );
      }
      final flat = (value * 100).round() == 0;
      final color = flat
          ? context.muted
          : (value > 0) == upIsGood
          ? context.income
          : context.expense;
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${value > 0 ? '+' : ''}${_percent(value)} ',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: period == 1
                  ? tx('geçen aya göre', 'vs last month', 'ggü. Vormonat')
                  : tx('önceki döneme göre', 'vs before', 'ggü. vorher'),
            ),
          ],
        ),
        style: TextStyle(color: context.muted, fontSize: 12),
      );
    }

    Widget card(
      IconData icon,
      Color color,
      String label,
      String value,
      Widget note,
    ) => Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(icon, size: 17, color: color),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.muted),
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ),
              note,
            ],
          ),
        ),
      ),
    );
    Text note(String text) =>
        Text(text, style: TextStyle(color: context.muted, fontSize: 12));
    return Column(
      spacing: 12,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              card(
                Icons.south_west,
                context.income,
                t('Gelir'),
                cash(o['income']),
                delta('income', true),
              ),
              card(
                Icons.north_east,
                context.expense,
                t('Gider'),
                cash(o['expense']),
                delta('expense', false),
              ),
            ],
          ),
        ),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              card(
                Icons.account_balance_wallet_outlined,
                context.accent,
                tx('Kalan', 'Left over', 'Übrig'),
                cash(o['net']),
                note(
                  tx(
                    'Günde ortalama ${cash(o['dailyExpense'])} gider',
                    '${cash(o['dailyExpense'])} spent per day',
                    '${cash(o['dailyExpense'])} Ausgaben pro Tag',
                  ),
                ),
              ),
              card(
                Icons.savings_outlined,
                context.accent,
                t('Tasarruf oranı'),
                rate == null ? '—' : _percent(rate, 1),
                note(
                  rate == null
                      ? tx(
                          'Hesap için gelir ekle',
                          'Add income to calculate',
                          'Füge Einnahmen hinzu',
                        )
                      : tx(
                          'Gelirinden harcanmayan pay',
                          'Share of income not spent',
                          'Nicht ausgegebener Anteil',
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    String note,
    List<Widget> children,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.ink,
            ),
          ),
          Text(note, style: TextStyle(color: context.muted, fontSize: 13)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );

  /// The names of a chart's lines, and the button that enlarges it.
  Widget _legend(
    BuildContext context,
    List<(String, Color)> items,
    ZoomChart zoom,
  ) => Row(
    children: [
      Expanded(
        child: Wrap(
          spacing: 16,
          children: [
            for (final (name, color) in items)
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Text(
                    name,
                    style: TextStyle(color: context.muted, fontSize: 13),
                  ),
                ],
              ),
          ],
        ),
      ),
      ChartZoomButton(zoom),
    ],
  );

  String _label(Map<String, dynamic> p, String granularity, int count) {
    final start = DateTime.parse('${p['start']}');
    // One date a week, so the labels never crowd each other.
    if (granularity == 'day') return weekTickLabel('${p['start']}');
    return DateFormat(
      granularity == 'month' ? (count == 12 ? 'MMM yy' : 'MMM') : 'd MMM',
      I18n.locale,
    ).format(start);
  }

  String _title(Map<String, dynamic> p, String granularity) {
    final start = DateTime.parse('${p['start']}');
    if (granularity == 'month') {
      return _monthName('${p['start']}'.substring(0, 7));
    }
    final day = DateFormat('d MMM', I18n.locale);
    return granularity == 'day'
        ? DateFormat('d MMMM EEEE', I18n.locale).format(start)
        : '${day.format(start)} – ${day.format(DateTime.parse('${p['end']}'))}';
  }

  AxisTitles _bottom(
    BuildContext context,
    String Function(int) label,
    int count,
  ) => AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 26,
      interval: 1,
      getTitlesWidget: (value, _) {
        final i = value.toInt();
        if (i < 0 || i >= count || value != i) return const SizedBox();
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            label(i),
            maxLines: 1,
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
        );
      },
    ),
  );

  AxisTitles _left(BuildContext context) => AxisTitles(
    sideTitles: SideTitles(
      showTitles: true,
      reservedSize: 46,
      getTitlesWidget: (value, meta) => value == meta.max
          ? const SizedBox()
          : Text(
              _compact(value),
              style: TextStyle(fontSize: 12, color: context.muted),
            ),
    ),
  );

  FlGridData _grid(BuildContext context) => FlGridData(
    drawVerticalLine: false,
    getDrawingHorizontalLine: (_) =>
        FlLine(color: context.line, strokeWidth: 1),
  );

  Widget _flow(
    BuildContext context,
    List<Map<String, dynamic>> points,
    String granularity,
    Map<String, dynamic> o,
    String Function(Object?) cash,
  ) {
    final both = _show == 'all';
    final keys = [
      if (_show != 'expense') 'income',
      if (_show != 'income') 'expense',
    ];
    final top = points.fold<num>(
      0,
      (m, p) => keys.fold(m, (n, k) => max(n, asNum(p[k]))),
    );
    final slot = granularity == 'day'
        ? (both ? 30.0 : 24.0)
        : granularity == 'week'
        ? 44.0
        : 46.0;
    final highest = o['highest'] as Map?;
    final names = {'income': t('Gelir'), 'expense': t('Gider')};
    final colors = {'income': context.income, 'expense': context.expense};
    final title = tx(
      'Gelir ve gider',
      'Income and expenses',
      'Einnahmen und Ausgaben',
    );
    final note = granularity == 'day'
        ? tx('Gün gün', 'Day by day', 'Tag für Tag')
        : granularity == 'week'
        ? t('Haftalık')
        : t('Aylık');
    List<ZoomDetail> details(int i) => [
      for (final k in const ['income', 'expense'])
        (name: names[k]!, value: cash(points[i][k]), color: colors[k]),
      (
        name: tx('Net', 'Net', 'Netto'),
        value: cash(asNum(points[i]['income']) - asNum(points[i]['expense'])),
        color: null,
      ),
    ];
    final zoom = ZoomChart(
      title: title,
      note: note,
      points: [
        for (final p in points)
          (
            label: granularity == 'day'
                ? DateFormat(
                    'd MMM',
                    I18n.locale,
                  ).format(DateTime.parse('${p['start']}'))
                : _label(p, granularity, points.length),
            title: _title(p, granularity),
          ),
      ],
      series: [
        for (final k in keys)
          ZoomSeries(names[k]!, colors[k]!, [
            for (final p in points) asNum(p[k]),
          ]),
      ],
      details: details,
    );
    return _section(context, title, note, [
      SegmentedButton<String>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [
          ButtonSegment(
            value: 'all',
            label: FittedBox(child: Text(tx('Tümü', 'All', 'Alle'))),
          ),
          for (final k in const ['expense', 'income'])
            ButtonSegment(
              value: k,
              label: FittedBox(child: Text(names[k]!)),
            ),
        ],
        selected: {_show},
        onSelectionChanged: (v) => setState(() => _show = v.first),
      ),
      const SizedBox(height: 12),
      _legend(context, [for (final k in keys) (names[k]!, colors[k]!)], zoom),
      const SizedBox(height: 4),
      ChartPinch(
        zoom,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: max(box.maxWidth, points.length * slot + 46),
              height: 240,
              child: StickyTouch(
                builder: (context, selected, onTouch) {
                  final bars = [
                    for (final k in keys)
                      LineChartBarData(
                        spots: [
                          for (final (i, p) in points.indexed)
                            FlSpot(i.toDouble(), asNum(p[k]).toDouble()),
                        ],
                        color: k == 'income' ? context.income : context.expense,
                        barWidth: 2.5,
                        dotData: FlDotData(show: points.length <= 12),
                      ),
                  ];
                  return LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: top == 0 ? 1 : top * 1.15,
                      // Half a step of room on each side, so the first and
                      // last labels are not cut off.
                      minX: -0.5,
                      maxX: points.isEmpty ? 0.5 : points.length - 0.5,
                      showingTooltipIndicators: lineTooltipAt(bars, selected),
                      gridData: _grid(context),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(),
                        rightTitles: const AxisTitles(),
                        leftTitles: _left(context),
                        bottomTitles: _bottom(
                          context,
                          (i) => _label(points[i], granularity, points.length),
                          points.length,
                        ),
                      ),
                      lineTouchData: LineTouchData(
                        handleBuiltInTouches: false,
                        touchSpotThreshold: 24,
                        touchCallback: (event, response) => onTouch(
                          event,
                          response?.lineBarSpots?.firstOrNull?.spotIndex,
                        ),
                        touchTooltipData: LineTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          getTooltipColor: (_) => context.tooltip,
                          // One tooltip for both lines, on the first line's spot.
                          getTooltipItems: (touched) => [
                            for (final (n, s) in touched.indexed)
                              n > 0
                                  ? null
                                  : LineTooltipItem(
                                      [
                                        _title(
                                          points[s.spotIndex],
                                          granularity,
                                        ),
                                        for (final row in details(s.spotIndex))
                                          '${row.name}: ${row.value}',
                                      ].join('\n'),
                                      const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        height: 1.45,
                                      ),
                                    ),
                          ],
                        ),
                      ),
                      lineBarsData: bars,
                    ),
                    duration: Duration.zero,
                  );
                },
              ),
            ),
          ),
        ),
      ),
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            tx(
              'Tablo olarak göster',
              'Show as a table',
              'Als Tabelle anzeigen',
            ),
            style: TextStyle(
              color: context.accent,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          children: [
            for (final p in points)
              if (asNum(p['income']) != 0 || asNum(p['expense']) != 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          _title(p, granularity),
                          style: TextStyle(color: context.ink, fontSize: 13),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (asNum(p['income']) != 0)
                            Text(
                              '+${cash(p['income'])}',
                              style: TextStyle(
                                color: context.income,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (asNum(p['expense']) != 0)
                            Text(
                              '−${cash(p['expense'])}',
                              style: TextStyle(
                                color: context.expense,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
      if (highest != null) ...[
        const SizedBox(height: 4),
        Text(
          tx(
            'En çok harcadığın gün ${shortDate('${highest['date']}')}: ${cash(highest['amount'])}',
            'Highest spending on ${shortDate('${highest['date']}')}: ${cash(highest['amount'])}',
            'Höchste Ausgaben am ${shortDate('${highest['date']}')}: ${cash(highest['amount'])}',
          ),
          style: TextStyle(color: context.muted, fontSize: 14),
        ),
      ],
    ]);
  }

  Widget _categories(
    BuildContext context,
    List<Map<String, dynamic>> all,
    String Function(Object?) cash,
  ) {
    final shown = _allCategories ? all : all.take(6).toList();
    final largest = all.isEmpty ? 1 : max<num>(1, asNum(all.first['amount']));
    return _section(
      context,
      tx(
        'Kategorilere göre gider',
        'Spending by category',
        'Ausgaben nach Kategorie',
      ),
      tx(
        'Değişim önceki döneme göre',
        'Change compared with the previous period',
        'Veränderung zum vorherigen Zeitraum',
      ),
      [
        for (final c in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        categoryLabel('${c['name']}'),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      cash(c['amount']),
                      style: TextStyle(
                        color: context.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                LinearProgressIndicator(
                  value: (asNum(c['amount']) / largest).toDouble(),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  color: context.accent,
                  backgroundColor: context.soft,
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_percent(asNum(c['share']))} · ${tx('${c['count']} işlem', '${c['count']} transactions', '${c['count']} Transaktionen')}',
                        style: TextStyle(color: context.muted, fontSize: 12),
                      ),
                    ),
                    _change(context, c),
                  ],
                ),
              ],
            ),
          ),
        if (all.length > 6)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _allCategories = !_allCategories),
              child: Text(
                _allCategories
                    ? tx('Daha az göster', 'Show less', 'Weniger anzeigen')
                    : tx(
                        'Tüm kategoriler',
                        'All categories',
                        'Alle Kategorien',
                      ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _change(BuildContext context, Map<String, dynamic> c) {
    final value = changeFrom(asNum(c['amount']), asNum(c['previous']));
    if (value == null || (value * 100).round() == 0) return const SizedBox();
    return Text(
      '${value > 0 ? '+' : ''}${_percent(value)}',
      style: TextStyle(
        color: value > 0 ? context.expense : context.income,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  Widget _pace(
    BuildContext context,
    Map<String, dynamic> o,
    List<Map<String, dynamic>> points,
    String granularity,
    String Function(Object?) cash,
  ) {
    final pace = rows(o['pace']);
    List<FlSpot> spots(String key) => [
      for (final (i, p) in pace.indexed)
        if (p[key] != null) FlSpot(i.toDouble(), asNum(p[key]).toDouble()),
    ];
    final current = spots('current'), previous = spots('previous');
    final names = [
      tx('Bu dönem', 'This period', 'Dieser Zeitraum'),
      tx('Önceki dönem', 'Previous period', 'Vorheriger Zeitraum'),
    ];
    final step = max(1, (pace.length / 6).ceil());
    LineChartBarData line(List<FlSpot> s, Color color, {bool dashed = false}) =>
        LineChartBarData(
          spots: s,
          color: color,
          barWidth: dashed ? 2 : 2.5,
          dashArray: dashed ? const [5, 5] : null,
          dotData: FlDotData(show: !dashed && s.length <= 6),
        );
    num? gap;
    if (current.isNotEmpty) {
      final at = current.last.x.toInt();
      if (pace[at]['previous'] != null) {
        gap = current.last.y - asNum(pace[at]['previous']);
      }
    }
    final title = tx('Harcama hızı', 'Spending pace', 'Ausgabentempo');
    final note = tx(
      'Dönem boyunca biriken gider',
      'Expenses adding up over the period',
      'Ausgaben im Verlauf des Zeitraums',
    );
    num? at(int i, String key) =>
        pace[i][key] == null ? null : asNum(pace[i][key]);
    String shown(num? value) => value == null ? '—' : cash(value);
    final zoom = ZoomChart(
      title: title,
      note: note,
      points: [
        for (var i = 0; i < pace.length; i++)
          if (granularity == 'month' && i < points.length)
            (
              label: _label(points[i], granularity, points.length),
              title: _title(points[i], granularity),
            )
          else
            (
              label: '${i + 1}',
              title: granularity == 'week'
                  ? tx('${i + 1}. hafta', 'Week ${i + 1}', 'Woche ${i + 1}')
                  : tx('${i + 1}. gün', 'Day ${i + 1}', 'Tag ${i + 1}'),
            ),
      ],
      series: [
        ZoomSeries(names[0], context.accent, [
          for (var i = 0; i < pace.length; i++) at(i, 'current'),
        ]),
        ZoomSeries(names[1], context.muted, [
          for (var i = 0; i < pace.length; i++) at(i, 'previous'),
        ], dashed: true),
      ],
      details: (i) {
        final now = at(i, 'current'), before = at(i, 'previous');
        return [
          (name: names[0], value: shown(now), color: context.accent),
          (name: names[1], value: shown(before), color: context.muted),
          (
            name: tx('Fark', 'Difference', 'Differenz'),
            value: shown(now == null || before == null ? null : now - before),
            color: null,
          ),
        ];
      },
    );
    return _section(context, title, note, [
      _legend(context, [
        (names[0], context.accent),
        (names[1], context.muted),
      ], zoom),
      const SizedBox(height: 4),
      ChartPinch(
        zoom,
        child: SizedBox(
          height: 200,
          child: StickyTouch(
            builder: (context, selected, onTouch) {
              final bars = [
                if (current.isNotEmpty) line(current, context.accent),
                if (previous.isNotEmpty)
                  line(previous, context.muted, dashed: true),
              ];
              return LineChart(
                LineChartData(
                  minY: 0,
                  showingTooltipIndicators: lineTooltipAt(bars, selected),
                  gridData: _grid(context),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: _left(context),
                    bottomTitles: _bottom(
                      context,
                      (i) => i % step != 0
                          ? ''
                          : granularity == 'month' && i < points.length
                          ? _label(points[i], granularity, points.length)
                          : '${i + 1}',
                      pace.length,
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    handleBuiltInTouches: false,
                    touchCallback: (event, response) => onTouch(
                      event,
                      response?.lineBarSpots?.firstOrNull?.spotIndex,
                    ),
                    touchTooltipData: LineTouchTooltipData(
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipColor: (_) => context.tooltip,
                      getTooltipItems: (touched) => [
                        for (final s in touched)
                          LineTooltipItem(
                            '${names[s.barIndex == 1 || current.isEmpty ? 1 : 0]}: ${cash(s.y)}',
                            const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  lineBarsData: bars,
                ),
                duration: Duration.zero,
              );
            },
          ),
        ),
      ),
      if (gap != null && gap.round() != 0) ...[
        const SizedBox(height: 12),
        Text(
          gap > 0
              ? tx(
                  'Önceki dönemin aynı noktasına göre ${cash(gap)} fazla harcadın.',
                  '${cash(gap)} more than at the same point before.',
                  '${cash(gap)} mehr als zum gleichen Zeitpunkt zuvor.',
                )
              : tx(
                  'Önceki dönemin aynı noktasına göre ${cash(-gap)} az harcadın.',
                  '${cash(-gap)} less than at the same point before.',
                  '${cash(-gap)} weniger als zum gleichen Zeitpunkt zuvor.',
                ),
          style: TextStyle(color: context.muted, fontSize: 14),
        ),
      ],
    ]);
  }

  Widget _weekdays(BuildContext context, List<Map<String, dynamic>> days) {
    final top = days.fold<num>(0, (m, d) => max(m, asNum(d['average'])));
    return _section(
      context,
      tx('Haftanın günleri', 'Days of the week', 'Wochentage'),
      tx(
        'Güne göre ortalama gider',
        'Average spending per day',
        'Durchschnittliche Ausgaben pro Tag',
      ),
      [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 8,
          children: [
            for (final (i, d) in days.indexed)
              Expanded(
                child: Column(
                  spacing: 4,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _compact(asNum(d['average']).round()),
                        style: TextStyle(color: context.muted, fontSize: 12),
                      ),
                    ),
                    Container(
                      height: top == 0
                          ? 2
                          : max(2, 100 * asNum(d['average']) / top),
                      decoration: BoxDecoration(
                        color: top > 0 && asNum(d['average']) == top
                            ? context.accent
                            : context.accent.withValues(alpha: .38),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        // 1 January 2024 is a Monday.
                        DateFormat(
                          'E',
                          I18n.locale,
                        ).format(DateTime(2024, 1, 1 + i)),
                        style: TextStyle(
                          color: context.ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

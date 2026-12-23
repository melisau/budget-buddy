import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import 'app_version.dart';
import 'chart_scale.dart';
import 'chart_zoom.dart';
import 'common.dart';
import 'data.dart';
import 'plan_math.dart';
import 'plan_widgets.dart';
import 'reminders.dart';
import 'sticky_touch.dart';
import '../core/i18n.dart';

class OverviewScreen extends ConsumerWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dashboardProvider);
    final cached = ref.watch(cachedDashboardProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(t('Genel Bakış'))),
      body: RefreshIndicator(
        onRefresh: () {
          ref.invalidate(pageProvider(remindersPath));
          return ref.refresh(dashboardProvider.future);
        },
        child: data.when(
          skipLoadingOnRefresh: true,
          // The previous visit's numbers appear at once; a thin bar shows the
          // fresh ones are still loading.
          loading: () => cached == null
              ? const LoadingList()
              : Column(
                  children: [
                    const LinearProgressIndicator(minHeight: 2),
                    Expanded(child: _Content(cached)),
                  ],
                ),
          error: (e, _) => ErrorRetry(
            message: '$e',
            onRetry: () => ref.invalidate(dashboardProvider),
          ),
          data: (d) => _Content(d),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content(this.data);

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final summary = data['summary'] as Map<String, dynamic>;
    final currency = (data['filters'] as Map)['currency'] as String? ?? 'TRY';
    final recent = rows(data['recent']);
    final flow = rows(data['cashFlow']);
    final categories = rows(data['categories']);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 112),
      children: [
        const DueReminders(),
        const UpdateNotice(),
        _Balance(summary, currency),
        const SizedBox(height: 16),
        const _Shortcuts(),
        const SizedBox(height: 16),
        _FlowSection(
          months: flow,
          days: data['dailyFlow'] == null ? null : rows(data['dailyFlow']),
          currency: currency,
        ),
        if (categories.isNotEmpty) ...[
          const Gap(),
          _Section(
            title: tx(
              'Bu ay nereye gitti?',
              'Where it went this month',
              'Wofür diesen Monat',
            ),
            note: tx(
              'En çok harcanan kategoriler',
              'Top spending categories',
              'Größte Ausgabenkategorien',
            ),
            child: _Categories(
              categories,
              asNum(summary['expenses']),
              currency,
            ),
          ),
        ],
        Row(
          children: [
            Expanded(child: PlanHeading(t('Son işlemler'))),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextButton(
                onPressed: () => context.go('/transactions'),
                child: Text(tx('Tümü', 'All', 'Alle')),
              ),
            ),
          ],
        ),
        if (recent.isEmpty)
          EmptyNote(t('Bu ay henüz işlem yok.'))
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (n, r) in recent.indexed) ...[
                  if (n > 0) Divider(height: 1, color: context.line),
                  TransactionTile(
                    title: '${r['title']}',
                    subtitle: shortDate('${r['transaction_date']}'),
                    amount: asNum(r['amount']),
                    isIncome: r['type'] == 'income',
                    currency: currency,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Balance with this month's income, expenses and savings rate in one card.
class _Balance extends StatelessWidget {
  const _Balance(this.summary, this.currency);

  final Map<String, dynamic> summary;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final rate = asNum(summary['savingsRate']);
    Widget part(IconData icon, String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            spacing: 4,
            children: [
              Icon(icon, size: 14, color: const Color(0xFFC7CEE2)),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFC7CEE2),
                    fontSize: TypeScale.body,
                  ),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: TypeScale.bodyLarge,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: heroGradient,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t('Toplam bakiye'),
            style: const TextStyle(color: Color(0xFFC7CEE2)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              money(asNum(summary['balance']), currency),
              style: const TextStyle(
                color: Colors.white,
                fontSize: TypeScale.display,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Color(0x33FFFFFF)),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              part(
                Icons.south_west,
                t('Aylık gelir'),
                money(asNum(summary['income']), currency),
              ),
              part(
                Icons.north_east,
                t('Aylık gider'),
                money(asNum(summary['expenses']), currency),
              ),
              part(
                Icons.savings_outlined,
                tx('Tasarruf', 'Savings', 'Sparquote'),
                asNum(summary['income']) > 0
                    ? (NumberFormat.percentPattern(I18n.locale))
                          .format(rate / 100)
                    : '—',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      for (final (path, label, icon) in [
        ('budgets', t('Bütçeler'), Icons.pie_chart_outline),
        ('goals', t('Hedefler'), Icons.track_changes),
        (
          'recurring',
          tx('Ödemeler', 'Recurring', 'Zahlungen'),
          Icons.event_repeat_outlined,
        ),
        ('analytics', t('Analiz'), Icons.insights),
      ])
        Expanded(
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => context.go('/more/$path'),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 4,
                ),
                child: Column(
                  spacing: 8,
                  children: [
                    Icon(icon, color: context.accent),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: TextStyle(
                          color: context.ink,
                          fontSize: TypeScale.body,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Cash flow of this month day by day, or of the last six months.
class _FlowSection extends StatefulWidget {
  const _FlowSection({
    required this.months,
    required this.days,
    required this.currency,
  });

  final List<Map<String, dynamic>> months;

  /// Every day of this month; null while an older server answers.
  final List<Map<String, dynamic>>? days;
  final String currency;

  @override
  State<_FlowSection> createState() => _FlowSectionState();
}

class _FlowSectionState extends State<_FlowSection> {
  bool _daily = true;

  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    final daily = _daily && days != null;
    final note = daily
        ? tx(
            'Bu ay, gün gün',
            'This month, day by day',
            'Diesen Monat, Tag für Tag',
          )
        : tx('Son 6 ay', 'Last 6 months', 'Letzte 6 Monate');
    return _Section(
      title: t('Nakit akışı'),
      note: note,
      action: days == null
          ? null
          : SegmentedButton<bool>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: [
                ButtonSegment(
                  value: true,
                  label: Text(tx('1 ay', '1 month', '1 Monat')),
                ),
                ButtonSegment(
                  value: false,
                  label: Text(tx('6 ay', '6 months', '6 Monate')),
                ),
              ],
              selected: {_daily},
              onSelectionChanged: (v) => setState(() => _daily = v.first),
            ),
      child: CashFlowChart(
        daily ? days : widget.months,
        currency: widget.currency,
        daily: daily,
        note: note,
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.note,
    required this.child,
    this.action,
  });

  final String title;
  final String note;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: TypeScale.bodyLarge,
                        fontWeight: FontWeight.w700,
                        color: context.ink,
                      ),
                    ),
                    Text(
                      note,
                      style: TextStyle(
                        color: context.muted,
                        fontSize: TypeScale.body,
                      ),
                    ),
                  ],
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}

class _Categories extends StatelessWidget {
  const _Categories(this.items, this.total, this.currency);

  final List<Map<String, dynamic>> items;
  final num total;
  final String currency;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (final c in items.take(4))
        Column(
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
                  money(asNum(c['value']), currency),
                  style: TextStyle(
                    color: context.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            LinearProgressIndicator(
              value: total > 0
                  ? (asNum(c['value']) / total).clamp(0, 1).toDouble()
                  : 0,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              color: context.accent,
              backgroundColor: context.soft,
            ),
          ],
        ),
    ],
  );
}

/// Income and expenses as lines over a soft filled area, with the number of
/// entries each day as thin bars along the bottom against a second axis on
/// the right. When one day dwarfs the rest the amount axis is compressed
/// (see chart_scale.dart); the tooltip always shows the real amounts.
class CashFlowChart extends StatelessWidget {
  const CashFlowChart(
    this.flow, {
    super.key,
    this.currency = 'TRY',
    this.daily = false,
    this.note = '',
  });

  /// Months (`month`), or with [daily] the days of one month (`date`, and
  /// `count` from newer servers).
  final List<Map<String, dynamic>> flow;
  final String currency;
  final bool daily;

  /// What the chart covers, shown under its title while enlarged.
  final String note;

  String _label(int i) => daily
      ? weekTickLabel('${flow[i]['date']}')
      : monthLabel('${flow[i]['month']}');

  static String _compact(num value) =>
      NumberFormat.compact(locale: I18n.locale).format(value);

  /// Width of the amount axis on the left.
  static const _axisWidth = 46.0;

  /// Width of the entry-count axis on the right.
  static const _countWidth = 26.0;

  /// Room for the date labels under the chart.
  static const _bottomHeight = 26.0;

  /// Room for a rotated axis title.
  static const _nameSize = 16.0;

  String _title(int i) => daily
      ? shortDate('${flow[i]['date']}')
      : monthLabel('${flow[i]['month']}');

  @override
  Widget build(BuildContext context) {
    final amounts = [
      for (final f in flow) ...[asNum(f['income']), asNum(f['expense'])],
    ];
    final top = amounts.fold<num>(0, max);
    final compressed = shouldCompress(amounts);
    final axis = compressed ? compressedTicks(top) : null;
    final tickAt = {for (final tick in axis?.ticks ?? <ScaleTick>[]) tick.at};
    final counts = [for (final f in flow) asNum(f['count']).toInt()];
    final maxCount = counts.fold<int>(0, max);
    final showCount = flow.any((f) => f['count'] != null) && maxCount > 0;
    // Bars stay in the bottom third, under the lines, like volume under a
    // price.
    final countTop = max(3, maxCount * 3).toDouble();
    final names = [
      t('Gelir'),
      t('Gider'),
      tx('İşlem sayısı', 'Entries', 'Buchungen'),
    ];
    final muted = TextStyle(fontSize: TypeScale.caption, color: context.muted);
    final count = context.accent.withValues(alpha: .35);

    Widget axisName(String text, Color color) =>
        Text(text, style: TextStyle(fontSize: 11, color: color));

    List<ZoomDetail> details(int i) {
      final inflow = asNum(flow[i]['income']), out = asNum(flow[i]['expense']);
      return [
        (name: names[0], value: money(inflow, currency), color: context.income),
        (name: names[1], value: money(out, currency), color: context.expense),
        (
          name: tx('Net', 'Net', 'Netto'),
          value: money(inflow - out, currency),
          color: null,
        ),
        if (showCount) (name: names[2], value: '${counts[i]}', color: null),
      ];
    }

    String zoomDate(int i, String day, String month) => daily
        ? DateFormat(
            day,
            I18n.locale,
          ).format(DateTime.parse('${flow[i]['date']}'))
        : DateFormat(
            month,
            I18n.locale,
          ).format(DateTime.parse('${flow[i]['month']}-01'));
    final compressedNote = tx(
      'Küçük tutarlar da görünsün diye ölçek sıkıştırıldı. Tam tutarı görmek için bir güne dokun.',
      'The scale is compressed so small amounts stay visible. Tap a day to see the exact amount.',
      'Die Skala ist gestaucht, damit auch kleine Beträge sichtbar bleiben. Tippe auf einen Tag, um den genauen Betrag zu sehen.',
    );
    final zoom = ZoomChart(
      title: t('Nakit akışı'),
      note: note,
      points: [
        for (var i = 0; i < flow.length; i++)
          (
            label: zoomDate(i, 'd MMM', 'MMM'),
            title: zoomDate(i, 'd MMMM', 'MMMM yyyy'),
          ),
      ],
      series: [
        for (final (n, key, color) in [
          (names[0], 'income', context.income),
          (names[1], 'expense', context.expense),
        ])
          ZoomSeries(n, color, [
            for (final f in flow) asNum(f[key]),
          ], area: true),
      ],
      counts: showCount ? counts : null,
      compress: true,
      details: details,
    );

    final rightNameSize = showCount ? _nameSize : 0.0;
    final rightWidth = showCount ? _countWidth : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  for (final (n, color, width) in [
                    (names[0], context.income, 10.0),
                    (names[1], context.expense, 10.0),
                    if (showCount) (names[2], count, 4.0),
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        Container(
                          width: width,
                          height: 10,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        Text(
                          n,
                          style: TextStyle(
                            color: context.muted,
                            fontSize: TypeScale.body,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            ChartZoomButton(zoom),
          ],
        ),
        ChartPinch(
          zoom,
          child: SizedBox(
            height: 180,
            child: Stack(
              children: [
                if (showCount)
                  // Under the lines and out of the way of their touch.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: BarChart(
                        BarChartData(
                          minY: 0,
                          maxY: countTop,
                          alignment: BarChartAlignment.spaceAround,
                          borderData: FlBorderData(show: false),
                          gridData: const FlGridData(show: false),
                          barTouchData: BarTouchData(enabled: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(),
                            bottomTitles: const AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: _bottomHeight,
                                getTitlesWidget: _empty,
                              ),
                            ),
                            leftTitles: const AxisTitles(
                              axisNameSize: _nameSize,
                              axisNameWidget: SizedBox(),
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: _axisWidth,
                                getTitlesWidget: _empty,
                              ),
                            ),
                            rightTitles: AxisTitles(
                              axisNameSize: _nameSize,
                              axisNameWidget: axisName(
                                names[2],
                                context.accent,
                              ),
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: _countWidth,
                                interval: maxCount.toDouble(),
                                getTitlesWidget: (value, meta) =>
                                    value > maxCount
                                    ? const SizedBox()
                                    : Padding(
                                        padding: const EdgeInsets.only(left: 6),
                                        child: Text(
                                          '${value.toInt()}',
                                          style: muted,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          barGroups: [
                            for (final (i, c) in counts.indexed)
                              BarChartGroupData(
                                x: i,
                                barRods: [
                                  BarChartRodData(
                                    toY: c.toDouble(),
                                    width: 3,
                                    color: count,
                                    borderRadius: BorderRadius.zero,
                                  ),
                                ],
                              ),
                          ],
                        ),
                        duration: Duration.zero,
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: StickyTouch(
                    builder: (context, selected, onTouch) {
                      final bars = [
                        for (final (key, color) in [
                          ('income', income),
                          ('expense', expense),
                        ])
                          LineChartBarData(
                            spots: [
                              for (final (i, f) in flow.indexed)
                                FlSpot(
                                  i.toDouble(),
                                  scaled(asNum(f[key]), compressed),
                                ),
                            ],
                            color: color,
                            barWidth: 2,
                            dotData: FlDotData(show: flow.length <= 12),
                            belowBarData: BarAreaData(
                              show: true,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  color.withValues(alpha: .28),
                                  color.withValues(alpha: .02),
                                ],
                              ),
                            ),
                          ),
                      ];
                      return LineChart(
                        LineChartData(
                          minY: 0,
                          maxY: axis != null
                              ? axis.top.toDouble()
                              : top == 0
                              ? 1
                              : top * 1.12,
                          // Half a step of room on each side, so the first and
                          // last dates are not cut off at the card's edge, and
                          // each day sits over its entry-count bar.
                          minX: -0.5,
                          maxX: flow.isEmpty ? 0.5 : flow.length - 0.5,
                          showingTooltipIndicators: lineTooltipAt(
                            bars,
                            selected,
                          ),
                          borderData: FlBorderData(show: false),
                          gridData: FlGridData(
                            // A faint line at each labeled week.
                            drawVerticalLine: daily,
                            verticalInterval: 1,
                            checkToShowVerticalLine: (value) {
                              final i = value.round();
                              return value == i &&
                                  i >= 0 &&
                                  i < flow.length &&
                                  _label(i).isNotEmpty;
                            },
                            getDrawingVerticalLine: (_) => FlLine(
                              color: context.line,
                              strokeWidth: 1,
                              dashArray: const [3, 4],
                            ),
                            horizontalInterval: axis == null ? null : 1,
                            checkToShowHorizontalLine: axis == null
                                ? showAllGrids
                                : (value) => tickAt.contains(value),
                            getDrawingHorizontalLine: (_) => FlLine(
                              color: context.line,
                              strokeWidth: 1,
                              dashArray: const [3, 4],
                            ),
                          ),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(),
                            rightTitles: AxisTitles(
                              axisNameSize: rightNameSize,
                              axisNameWidget: showCount
                                  ? const SizedBox()
                                  : null,
                              sideTitles: SideTitles(
                                showTitles: showCount,
                                reservedSize: rightWidth,
                                getTitlesWidget: _empty,
                              ),
                            ),
                            leftTitles: AxisTitles(
                              axisNameSize: _nameSize,
                              axisNameWidget: axisName(
                                tx('Tutar', 'Amount', 'Betrag'),
                                context.muted,
                              ),
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: _axisWidth,
                                interval: axis == null ? null : 1,
                                getTitlesWidget: (value, meta) {
                                  if (axis != null) {
                                    final tick = axis.ticks
                                        .where((tick) => tick.at == value)
                                        .firstOrNull;
                                    return tick == null
                                        ? const SizedBox()
                                        : Text(
                                            _compact(tick.value),
                                            style: muted,
                                          );
                                  }
                                  return value == meta.max
                                      ? const SizedBox()
                                      : Text(_compact(value), style: muted);
                                },
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: _bottomHeight,
                                interval: 1,
                                getTitlesWidget: (value, _) {
                                  final i = value.toInt();
                                  if (i < 0 || i >= flow.length || value != i) {
                                    return const SizedBox();
                                  }
                                  final label = _label(i);
                                  if (label.isEmpty) return const SizedBox();
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.visible,
                                      style: muted,
                                    ),
                                  );
                                },
                              ),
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
                              // One tooltip for both lines, on the first line's
                              // spot, with the real amounts.
                              getTooltipItems: (touched) => [
                                for (final (n, s) in touched.indexed)
                                  n > 0
                                      ? null
                                      : LineTooltipItem(
                                          [
                                            _title(s.spotIndex),
                                            for (final row in details(
                                              s.spotIndex,
                                            ))
                                              '${row.name}: ${row.value}',
                                          ].join('\n'),
                                          const TextStyle(
                                            color: Colors.white,
                                            fontSize: TypeScale.caption,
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
              ],
            ),
          ),
        ),
        if (compressed) Text(compressedNote, style: muted),
      ],
    );
  }

  static Widget _empty(double value, TitleMeta meta) => const SizedBox();
}

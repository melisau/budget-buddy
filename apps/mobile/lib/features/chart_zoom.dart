import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import 'chart_scale.dart';
import 'chart_window.dart';

/// One line of an enlarged chart; a null value leaves the line out there.
class ZoomSeries {
  const ZoomSeries(
    this.name,
    this.color,
    this.values, {
    this.dashed = false,
    this.area = false,
  });

  final String name;
  final Color color;
  final List<num?> values;
  final bool dashed;
  final bool area;
}

typedef ZoomDetail = ({String name, String value, Color? color});

/// Everything the enlarged view shows, the same shape as on the web
/// (components/dashboard/chart-zoom.tsx).
class ZoomChart {
  const ZoomChart({
    required this.title,
    required this.note,
    required this.points,
    required this.series,
    required this.details,
    this.counts,
    this.compress = false,
  });

  final String title;
  final String note;

  /// `label` goes on the axis, `title` over the amounts.
  final List<({String label, String title})> points;
  final List<ZoomSeries> series;

  /// The amounts of one point.
  final List<ZoomDetail> Function(int index) details;

  /// Entries per point, as thin bars against an axis of their own.
  final List<int>? counts;

  /// Whether one huge amount may compress the axis (see chart_scale.dart).
  final bool compress;
}

/// Opens [chart] full screen. A phone turns on its side for it, so a whole
/// month has room, and back to how it was once the chart closes.
Future<void> openChartZoom(BuildContext context, ZoomChart chart) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final phone = MediaQuery.sizeOf(context).shortestSide < 600;
  if (phone) {
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
  try {
    await navigator.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ChartZoomScreen(chart),
      ),
    );
  } finally {
    if (phone) SystemChrome.setPreferredOrientations(const []);
  }
}

/// The button in a chart's corner that opens it full screen.
class ChartZoomButton extends StatelessWidget {
  const ChartZoomButton(this.chart, {super.key});

  final ZoomChart chart;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip:
        '${tx('Grafiği büyüt', 'Enlarge chart', 'Diagramm vergrößern')}: ${chart.title}',
    icon: Icon(Icons.open_in_full, size: 18, color: context.muted),
    onPressed: () => openChartZoom(context, chart),
  );
}

/// Opens the enlarged view when two fingers spread on the small chart. It
/// only watches the fingers, so scrolling the page and tapping the chart work
/// as before.
class ChartPinch extends StatefulWidget {
  const ChartPinch(this.chart, {super.key, required this.child});

  final ZoomChart chart;
  final Widget child;

  @override
  State<ChartPinch> createState() => _ChartPinchState();
}

class _ChartPinchState extends State<ChartPinch> {
  final _fingers = <int, Offset>{};
  double? _start;

  double get _distance {
    final [a, b] = _fingers.values.take(2).toList();
    return (a - b).distance;
  }

  void _lift(PointerEvent event) {
    _fingers.remove(event.pointer);
    _start = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) {
      _fingers[event.pointer] = event.position;
      _start = _fingers.length == 2 ? _distance : null;
    },
    onPointerMove: (event) {
      if (!_fingers.containsKey(event.pointer)) return;
      _fingers[event.pointer] = event.position;
      final start = _start;
      if (start == null || _distance - start < 24) return;
      _start = null;
      openChartZoom(context, widget.chart);
    },
    onPointerUp: _lift,
    onPointerCancel: _lift,
    child: widget.child,
  );
}

/// A chart over the whole screen: pinch to zoom, drag to move, tap a point
/// for its amounts. The phone's back button closes it.
class ChartZoomScreen extends StatefulWidget {
  const ChartZoomScreen(this.chart, {super.key});

  final ZoomChart chart;

  @override
  State<ChartZoomScreen> createState() => _ChartZoomScreenState();
}

class _ChartZoomScreenState extends State<ChartZoomScreen> {
  // Room around the plot, needed to know which point is under the finger.
  static const _left = 52.0;
  static const _bottom = 30.0;
  static const _countAxis = 30.0;
  static const _noAxis = 12.0;

  ZoomChart get _chart => widget.chart;
  int get _count => _chart.points.length;

  late ChartWindow _window = fullWindow(_count);
  late int _selected = _firstSelection();

  late ChartWindow _startWindow;
  double _anchor = 0.5;

  /// The latest point with an amount, so the view opens on real numbers;
  /// one that every line reaches, if there is any.
  int _firstSelection() {
    bool some(int i) => _chart.series.any((s) => (s.values[i] ?? 0) > 0);
    bool all(int i) => _chart.series.every((s) => s.values[i] != null);
    final filled = [
      for (var i = 0; i < _count; i++)
        if (some(i)) i,
    ];
    return filled.where(all).lastOrNull ?? filled.lastOrNull ?? 0;
  }

  void _select(int index) => setState(() {
    _selected = index.clamp(0, max(_count - 1, 0));
    _window = revealIndex(_window, _count, _selected);
  });

  void _zoom(double scale) => setState(() {
    // Around the selected point while it is on screen.
    final at = (_selected - _window.from) / (_window.to - _window.from);
    _window = moveWindow(
      _window,
      _count,
      scale: scale,
      anchor: at >= 0 && at <= 1 ? at : 0.5,
    );
  });

  /// A phone on its side: the amounts beside the day, and the zoom buttons in
  /// the bar, so the chart gets the height.
  bool get _short => MediaQuery.sizeOf(context).height < 500;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.surface,
    appBar: AppBar(
      backgroundColor: context.surface,
      title: _short
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_chart.title, style: const TextStyle(fontSize: 18)),
                Text(
                  _compressed ? _compressedNote : _chart.note,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.muted,
                    fontSize: TypeScale.caption,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            )
          : Text(_chart.title),
      actions: _short ? [_controls(context), const SizedBox(width: 8)] : null,
      leading: IconButton(
        tooltip: t('Kapat'),
        icon: const Icon(Icons.close),
        onPressed: () => Navigator.of(context).pop(),
      ),
    ),
    body: SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, box) {
          const padding = EdgeInsets.fromLTRB(16, 0, 16, 12);
          if (_short) {
            return SingleChildScrollView(
              padding: padding,
              child: Column(
                spacing: 8,
                children: [
                  _details(context, beside: true),
                  SizedBox(
                    height: max(160, box.maxHeight - 76),
                    child: _plot(context),
                  ),
                ],
              ),
            );
          }
          return Padding(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  _chart.note,
                  style: TextStyle(
                    color: context.muted,
                    fontSize: TypeScale.body,
                  ),
                ),
                _details(context),
                Expanded(child: _plot(context)),
                _hint(context),
                _controls(context),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _details(BuildContext context, {bool beside = false}) {
    final details = _count == 0
        ? const <ZoomDetail>[]
        : _chart.details(_selected);
    final day = Row(
      children: [
        IconButton(
          tooltip: tx('Önceki nokta', 'Previous point', 'Vorheriger Punkt'),
          icon: const Icon(Icons.chevron_left),
          onPressed: _selected <= 0 ? null : () => _select(_selected - 1),
        ),
        Expanded(
          child: Text(
            _count == 0 ? '' : _chart.points[_selected].title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          tooltip: tx('Sonraki nokta', 'Next point', 'Nächster Punkt'),
          icon: const Icon(Icons.chevron_right),
          onPressed: _selected >= _count - 1
              ? null
              : () => _select(_selected + 1),
        ),
      ],
    );
    Widget cell(ZoomDetail row) => Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          spacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (row.color != null)
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: row.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                Text(
                  row.name,
                  style: TextStyle(color: context.muted, fontSize: 13),
                ),
              ],
            ),
            Text(
              row.value,
              style: TextStyle(
                color: context.ink,
                fontSize: TypeScale.bodyLarge,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
    // Four amounts side by side are too small to read on a phone.
    final perRow = !beside && details.length == 4 ? 2 : max(1, details.length);
    final amounts = Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          for (var i = 0; i < details.length; i += perRow)
            Row(
              spacing: 8,
              children: [
                for (final row in details.skip(i).take(perRow)) cell(row),
              ],
            ),
        ],
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: context.page,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: beside
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
          : const EdgeInsets.fromLTRB(8, 4, 8, 12),
      child: beside
          ? Row(
              spacing: 8,
              children: [
                Expanded(child: day),
                Expanded(flex: 2, child: amounts),
              ],
            )
          : Column(spacing: 4, children: [day, amounts]),
    );
  }

  String get _compressedNote => tx(
    'Küçük tutarlar görünsün diye ölçek sıkıştırıldı.',
    'The scale is compressed so small amounts stay visible.',
    'Die Skala ist gestaucht, damit kleine Beträge sichtbar bleiben.',
  );

  Widget _hint(BuildContext context) => Text(
    [
      tx(
        'Yakınlaştırmak için iki parmağını aç, gezinmek için kaydır, tutar için dokun.',
        'Spread two fingers to zoom, drag to move, tap to see the amounts.',
        'Zum Zoomen zwei Finger spreizen, zum Verschieben ziehen, für Beträge tippen.',
      ),
      if (_compressed) _compressedNote,
    ].join(' '),
    textAlign: TextAlign.center,
    style: TextStyle(color: context.muted, fontSize: 13),
  );

  Widget _controls(BuildContext context) {
    final zoomed = isZoomed(_window, _count);
    return Row(
      mainAxisSize: _short ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        IconButton.outlined(
          tooltip: tx('Uzaklaştır', 'Zoom out', 'Verkleinern'),
          icon: const Icon(Icons.remove),
          onPressed: zoomed ? () => _zoom(1 / zoomStep) : null,
        ),
        IconButton.outlined(
          tooltip: tx('Yakınlaştır', 'Zoom in', 'Vergrößern'),
          icon: const Icon(Icons.add),
          onPressed: canZoomIn(_window, _count) ? () => _zoom(zoomStep) : null,
        ),
        TextButton(
          onPressed: zoomed
              ? () => setState(() => _window = fullWindow(_count))
              : null,
          child: Text(tx('Tümünü göster', 'Show all', 'Alles anzeigen')),
        ),
      ],
    );
  }

  Iterable<num> get _visibleAmounts {
    final (:first, :last) = visibleRange(_window, _count);
    return [
      for (final s in _chart.series)
        ...s.values.skip(first).take(last - first + 1).nonNulls,
    ];
  }

  bool get _compressed => _chart.compress && shouldCompress(_visibleAmounts);

  Widget _plot(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final counts = _chart.counts;
      final showCounts = counts != null && counts.any((c) => c > 0);
      final right = showCounts ? _countAxis : _noAxis;
      final width = max(1.0, box.maxWidth - _left - right);
      double ratio(Offset at) => (at.dx - _left) / width;
      return Semantics(
        label: _chart.title,
        value: _count == 0 ? null : _chart.points[_selected].title,
        increasedValue: _selected < _count - 1
            ? _chart.points[_selected + 1].title
            : null,
        decreasedValue: _selected > 0
            ? _chart.points[_selected - 1].title
            : null,
        onIncrease: _selected < _count - 1
            ? () => _select(_selected + 1)
            : null,
        onDecrease: _selected > 0 ? () => _select(_selected - 1) : null,
        child: ExcludeSemantics(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) =>
                _select(indexAt(_window, _count, ratio(details.localPosition))),
            onScaleStart: (details) {
              _startWindow = _window;
              _anchor = ratio(details.localFocalPoint);
            },
            onScaleUpdate: (details) => setState(
              () => _window = moveWindow(
                _startWindow,
                _count,
                scale: details.scale,
                anchor: _anchor,
                focal: ratio(details.localFocalPoint),
              ),
            ),
            child: IgnorePointer(
              child: _drawing(context, width, showCounts ? counts : null),
            ),
          ),
        ),
      );
    },
  );

  Widget _drawing(BuildContext context, double width, List<int>? counts) {
    final (:first, :last) = visibleRange(_window, _count);
    // The amount axis fits what is on screen, so quiet days get the full
    // height.
    final top = _visibleAmounts.fold<num>(0, max);
    final compressed = _compressed;
    final log = compressed ? compressedTicks(top) : null;
    final linear = linearTicks(top);
    final step = labelStep(_window, width / 56);
    final dots = _window.to - _window.from <= 12;
    final maxCount = counts == null
        ? 1
        : counts.skip(first).take(last - first + 1).fold<int>(1, max);
    final muted = TextStyle(fontSize: TypeScale.caption, color: context.muted);
    String compact(num value) =>
        NumberFormat.compact(locale: I18n.locale).format(value);
    Widget empty(double value, TitleMeta meta) => const SizedBox();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Stack(
        children: [
          if (counts != null)
            Positioned.fill(
              left: _left,
              right: _countAxis,
              bottom: _bottom,
              child: CustomPaint(
                painter: _CountBars(
                  counts,
                  window: _window,
                  // Bars stay in the bottom third, under the lines.
                  top: maxCount * 3,
                  width: dots ? 10 : 4,
                  color: context.accent.withValues(alpha: .35),
                ),
              ),
            ),
          Positioned.fill(
            child: LineChart(
              LineChartData(
                minX: _window.from,
                maxX: _window.to,
                minY: 0,
                maxY: log?.top.toDouble() ?? linear.top,
                clipData: const FlClipData.all(),
                borderData: FlBorderData(show: false),
                lineTouchData: const LineTouchData(enabled: false),
                extraLinesData: ExtraLinesData(
                  verticalLines: [
                    if (_selected >= first && _selected <= last)
                      VerticalLine(
                        x: _selected.toDouble(),
                        color: context.muted,
                        strokeWidth: 1,
                        dashArray: const [3, 3],
                      ),
                  ],
                ),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: log == null ? linear.step : 1,
                  checkToShowHorizontalLine: log == null
                      ? showAllGrids
                      : (value) => log.ticks.any((tick) => tick.at == value),
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: context.line,
                    strokeWidth: 1,
                    dashArray: const [3, 4],
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: counts == null ? _noAxis : _countAxis,
                      getTitlesWidget: empty,
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: _left,
                      interval: log == null ? linear.step : 1,
                      getTitlesWidget: (value, _) {
                        if (log == null) {
                          return Text(compact(value), style: muted);
                        }
                        final tick = log.ticks
                            .where((tick) => tick.at == value)
                            .firstOrNull;
                        return tick == null
                            ? const SizedBox()
                            : Text(compact(tick.value), style: muted);
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: _bottom,
                      interval: 1,
                      getTitlesWidget: (value, _) {
                        final i = value.round();
                        if ((value - i).abs() > 1e-6 ||
                            i < 0 ||
                            i >= _count ||
                            i % step != 0) {
                          return const SizedBox();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _chart.points[i].label,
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
                lineBarsData: [
                  for (final s in _chart.series)
                    if (s.values.nonNulls.isNotEmpty)
                      LineChartBarData(
                        spots: [
                          for (final (i, value) in s.values.indexed)
                            if (value != null)
                              FlSpot(i.toDouble(), scaled(value, compressed)),
                        ],
                        color: s.color,
                        barWidth: s.dashed ? 2 : 2.5,
                        dashArray: s.dashed ? const [5, 5] : null,
                        dotData: FlDotData(
                          checkToShowDot: (spot, _) =>
                              spot.x == _selected || (dots && !s.dashed),
                          getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                            radius: spot.x == _selected ? 5 : 3.5,
                            color: s.color,
                            strokeWidth: spot.x == _selected ? 2 : 0,
                            strokeColor: context.surface,
                          ),
                        ),
                        belowBarData: BarAreaData(
                          show: s.area,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              s.color.withValues(alpha: .3),
                              s.color.withValues(alpha: .02),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
              duration: Duration.zero,
            ),
          ),
          if (counts != null)
            Positioned.fill(
              left: null,
              bottom: _bottom,
              child: SizedBox(
                width: _countAxis - 6,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Align(
                      // A third of the way up, where the tallest bar ends.
                      alignment: const Alignment(-1, 1 / 3),
                      child: Text('$maxCount', style: muted),
                    ),
                    // Centered on the line, like the amounts on the left.
                    Positioned(
                      left: 0,
                      bottom: -8,
                      child: Text('0', style: muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// How many entries each point has, along the bottom of the plot.
class _CountBars extends CustomPainter {
  const _CountBars(
    this.counts, {
    required this.window,
    required this.top,
    required this.width,
    required this.color,
  });

  final List<int> counts;
  final ChartWindow window;
  final int top;
  final double width;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()..color = color;
    for (final (i, count) in counts.indexed) {
      if (count <= 0) continue;
      final x = (i - window.from) / (window.to - window.from) * size.width;
      final height = count / top * size.height;
      canvas.drawRect(
        Rect.fromLTWH(x - width / 2, size.height - height, width, height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_CountBars old) =>
      old.window != window ||
      old.counts != counts ||
      old.top != top ||
      old.width != width ||
      old.color != color;
}

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/widgets.dart';

/// Keeps a chart's tooltip on screen after the finger lifts.
///
/// fl_chart's built-in touch shows the tooltip only while the finger is
/// down, right under the finger, so it is hard to read on a phone. Here a
/// tap selects a point (bar group or line spot index) and its tooltip stays
/// until the same point is tapped again or empty space is tapped.
class StickyTouch extends StatefulWidget {
  const StickyTouch({super.key, required this.builder});

  /// Builds the chart with the selected index (or null) and a tap handler
  /// to pass on as the chart's `touchCallback`.
  final Widget Function(
    BuildContext context,
    int? selected,
    void Function(FlTouchEvent event, int? index) onTouch,
  )
  builder;

  @override
  State<StickyTouch> createState() => _StickyTouchState();
}

class _StickyTouchState extends State<StickyTouch> {
  int? _selected;

  void _onTouch(FlTouchEvent event, int? index) {
    if (event is! FlTapUpEvent) return;
    setState(() => _selected = index == _selected ? null : index);
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _selected, _onTouch);
}

/// The line spots to show a tooltip for when [index] is selected.
List<ShowingTooltipIndicators> lineTooltipAt(
  List<LineChartBarData> bars,
  int? index,
) {
  if (index == null) return const [];
  final spots = [
    for (final (i, bar) in bars.indexed)
      if (index < bar.spots.length) LineBarSpot(bar, i, bar.spots[index]),
  ];
  return spots.isEmpty ? const [] : [ShowingTooltipIndicators(spots)];
}

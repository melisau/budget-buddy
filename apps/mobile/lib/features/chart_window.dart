import 'dart:math';

// Which part of a chart is on screen while it is enlarged, the same rules as
// the web's lib/finance/chart-zoom.ts.
//
// A window is measured in point indexes, with half a step of room on each
// side: ten points fill -0.5 to 9.5. Zooming and panning only move the
// window; the amount axis then fits what is inside it, so a quiet week gets
// the full height.

typedef ChartWindow = ({double from, double to});

/// The closest zoom still shows this many points.
const minPoints = 4;

/// One press of + or -.
const zoomStep = 1.6;

double _span(ChartWindow window) => window.to - window.from;

ChartWindow fullWindow(int count) => (from: -0.5, to: max(count, 1) - 0.5);

ChartWindow _placed(double from, double size, int count) {
  final full = fullWindow(count);
  final start = min(max(from, full.from), max(full.from, full.to - size));
  return (from: start, to: start + size);
}

/// The window after a pinch or a drag. The point that was at [anchor] (0 =
/// left edge, 1 = right edge) when the gesture began is now at [focal], and
/// everything is [scale] times as wide.
ChartWindow moveWindow(
  ChartWindow start,
  int count, {
  double scale = 1,
  double anchor = 0.5,
  double? focal,
}) {
  final all = max(count, 1);
  final size = (_span(start) / max(scale, 0.01)).clamp(
    min(minPoints, all).toDouble(),
    all.toDouble(),
  );
  return _placed(
    start.from + anchor * _span(start) - (focal ?? anchor) * size,
    size,
    count,
  );
}

/// Moves the window just enough to show the point at [index].
ChartWindow revealIndex(ChartWindow window, int count, int index) {
  if (index - 0.5 < window.from) {
    return _placed(index - 0.5, _span(window), count);
  }
  if (index + 0.5 > window.to) {
    return _placed(index + 0.5 - _span(window), _span(window), count);
  }
  return window;
}

/// The point closest to [ratio] of the way across the window.
int indexAt(ChartWindow window, int count, double ratio) =>
    // Rounds halves up, like the web.
    (window.from + ratio.clamp(0, 1) * _span(window) + 0.5).floor().clamp(
      0,
      max(count - 1, 0),
    );

/// The first and last point inside the window.
({int first, int last}) visibleRange(ChartWindow window, int count) {
  final last = min(max(window.to.floor(), 0), max(count - 1, 0));
  return (first: min(max(window.from.ceil(), 0), last), last: last);
}

bool isZoomed(ChartWindow window, int count) =>
    _span(window) < max(count, 1) - 0.01;

bool canZoomIn(ChartWindow window, int count) =>
    _span(window) > min(minPoints, max(count, 1)) + 0.01;

/// Label every how many points, so at most about [room] labels show. Days
/// fall back to one a week.
int labelStep(ChartWindow window, double room) => const [
  1,
  2,
  3,
  7,
  14,
  28,
].firstWhere((step) => _span(window) / step <= max(room, 1), orElse: () => 28);

/// A linear axis from zero with round steps.
({double top, double step}) linearTicks(num maxValue) {
  if (maxValue <= 0) return (top: 1, step: 1);
  final rough = maxValue / 4;
  final power = pow(10, (log(rough) / ln10).floor()).toDouble();
  final step =
      const [
        1.0,
        2.0,
        2.5,
        5.0,
        10.0,
      ].firstWhere((size) => size * power >= rough, orElse: () => 10) *
      power;
  return (top: (maxValue / step).ceil() * step, step: step);
}

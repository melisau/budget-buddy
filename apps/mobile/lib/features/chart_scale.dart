import 'dart:math';

// Value axis for the cash flow chart, the same rule as the web's
// lib/finance/chart-scale.ts.
//
// One very large day (a salary, a sale) makes every other day a flat line on
// a linear axis. When the largest amount is far above the typical one, the
// axis switches to a log scale (log10(1 + amount)) so small days stay
// readable; the tooltip still shows the real amounts.

/// How many times the typical amount the largest one may be before the axis
/// is compressed.
const compressRatio = 20;

/// True when a linear axis would flatten most of [values].
bool shouldCompress(Iterable<num> values) {
  final nonZero = values.where((v) => v > 0).toList()..sort();
  if (nonZero.length < 2) return false;
  final n = nonZero.length;
  final median = n.isOdd
      ? nonZero[n ~/ 2]
      : (nonZero[n ~/ 2 - 1] + nonZero[n ~/ 2]) / 2;
  return nonZero.last > median * compressRatio;
}

double _log10(num v) => log(v) / ln10;

/// Where [value] sits on the axis.
double scaled(num value, bool compressed) =>
    compressed ? _log10(1 + max(0, value)) : value.toDouble();

/// One labeled line of the compressed axis: the real amount and its place.
typedef ScaleTick = ({num value, double at});

/// The compressed axis for amounts up to [maxValue]: its top (a power of
/// ten) and up to five ticks.
({int top, List<ScaleTick> ticks}) compressedTicks(num maxValue) {
  final top = max(1, _log10(1 + max(0, maxValue)).ceil());
  final step = max(1, (top / 4).ceil());
  // Below 100 the amounts hardly matter once the axis reaches the thousands.
  final lowest = top >= 4 ? 2 : 1;
  final powers = [for (var p = top; p >= lowest; p -= step) p].reversed;
  return (
    top: top,
    ticks: [
      (value: 0, at: 0.0),
      for (final p in powers) (value: pow(10, p), at: p.toDouble()),
    ],
  );
}

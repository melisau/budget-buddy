import 'package:budgetbuddy/features/chart_scale.dart';
import 'package:flutter_test/flutter_test.dart';

// The same cases as the web's tests/chart-scale.test.ts.
void main() {
  test('one huge day among small ones compresses the axis', () {
    expect(shouldCompress([0, 300000, 0, 7000000, 450, 800, 1200, 0]), isTrue);
  });

  test('amounts of a similar size keep a linear axis', () {
    expect(shouldCompress([0, 1200, 900, 2000, 0, 1500]), isFalse);
    expect(shouldCompress([0, 0, 7000000]), isFalse);
    expect(shouldCompress([]), isFalse);
  });

  test('the compressed axis places amounts by their number of digits', () {
    expect(scaled(0, true), 0);
    expect(scaled(999, true), closeTo(3, 1e-9));
    expect(scaled(999, false), 999);
    final axis = compressedTicks(7000000);
    expect(axis.top, 7);
    expect(
      [for (final tick in axis.ticks) tick.value],
      [0, 1000, 100000, 10000000],
    );
    expect([for (final tick in compressedTicks(0).ticks) tick.value], [0, 10]);
  });
}

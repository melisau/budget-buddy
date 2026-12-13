import 'package:budgetbuddy/features/sticky_touch.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a tap keeps a point selected until it is tapped again', (
    tester,
  ) async {
    int? shown;
    late void Function(FlTouchEvent, int?) touch;
    await tester.pumpWidget(
      StickyTouch(
        builder: (context, selected, onTouch) {
          shown = selected;
          touch = onTouch;
          return const SizedBox();
        },
      ),
    );
    final up = FlTapUpEvent(TapUpDetails(kind: PointerDeviceKind.touch));
    final down = FlTapDownEvent(TapDownDetails());

    touch(down, 2);
    await tester.pump();
    expect(shown, isNull, reason: 'only a finished tap selects');

    touch(up, 2);
    await tester.pump();
    expect(shown, 2, reason: 'stays after the finger lifts');

    touch(up, 4);
    await tester.pump();
    expect(shown, 4);

    touch(up, 4);
    await tester.pump();
    expect(shown, isNull, reason: 'tapping it again hides it');

    touch(up, 1);
    await tester.pump();
    touch(up, null);
    await tester.pump();
    expect(shown, isNull, reason: 'tapping empty space hides it');
  });

  test('line tooltips cover every line that has the selected point', () {
    final a = LineChartBarData(spots: const [FlSpot(0, 1), FlSpot(1, 2)]);
    final b = LineChartBarData(spots: const [FlSpot(0, 3)]);
    expect(lineTooltipAt([a, b], null), isEmpty);
    expect(lineTooltipAt([a, b], 0).single.showingSpots, hasLength(2));
    expect(lineTooltipAt([a, b], 1).single.showingSpots, hasLength(1));
    expect(lineTooltipAt([a, b], 5), isEmpty);
  });
}

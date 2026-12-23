import 'package:budgetbuddy/features/chart_window.dart';
import 'package:flutter_test/flutter_test.dart';

// The web's tests/chart-zoom.test.ts checks the same numbers.
void main() {
  final month = fullWindow(31);

  test('a chart opens with every point on screen', () {
    expect(month, (from: -0.5, to: 30.5));
    expect(visibleRange(month, 31), (first: 0, last: 30));
    expect(isZoomed(month, 31), isFalse);
    expect(fullWindow(0), (from: -0.5, to: 0.5));
  });

  test('a pinch keeps the point under the fingers in place', () {
    final zoomed = moveWindow(month, 31, scale: 2);
    expect(zoomed, (from: 7.25, to: 22.75));
    expect(indexAt(zoomed, 31, 0.5), 15);
    expect(isZoomed(zoomed, 31), isTrue);
    expect(moveWindow(zoomed, 31, scale: 0.1), month);
  });

  test('zooming in stops while a few points are still visible', () {
    var view = month;
    for (var press = 0; press < 20; press++) {
      view = moveWindow(view, 31, scale: zoomStep);
    }
    expect(view.to - view.from, 4);
    expect(canZoomIn(view, 31), isFalse);
    expect(canZoomIn(fullWindow(3), 3), isFalse);
  });

  test('a drag moves the window and stops at the edges', () {
    const view = (from: 9.5, to: 19.5);
    expect(moveWindow(view, 31, focal: 0.2), (from: 12.5, to: 22.5));
    expect(moveWindow(view, 31, anchor: 0, focal: 5), (from: -0.5, to: 9.5));
    expect(moveWindow(view, 31, anchor: 1, focal: -5), (from: 20.5, to: 30.5));
    expect(moveWindow(month, 31, anchor: 0, focal: 0.4), month);
  });

  test('choosing a point off screen brings it in', () {
    const view = (from: 9.5, to: 19.5);
    expect(revealIndex(view, 31, 12), view);
    expect(revealIndex(view, 31, 9), (from: 8.5, to: 18.5));
    expect(revealIndex(view, 31, 20), (from: 10.5, to: 20.5));
  });

  test('a tap picks the closest point', () {
    expect(indexAt(month, 31, 0), 0);
    expect(indexAt(month, 31, 1), 30);
    expect(indexAt(month, 31, -3), 0);
    expect(indexAt(fullWindow(0), 0, 0.5), 0);
  });

  test('labels appear as there is room for them', () {
    expect(labelStep(month, 5), 7);
    expect(labelStep(month, 12), 3);
    expect(labelStep((from: 3, to: 8), 5), 1);
    expect(labelStep(month, 0), 28);
  });

  test('the amount axis has round steps from zero', () {
    expect(linearTicks(900), (top: 1000.0, step: 250.0));
    expect(linearTicks(42000), (top: 60000.0, step: 20000.0));
    expect(linearTicks(0), (top: 1.0, step: 1.0));
  });
}

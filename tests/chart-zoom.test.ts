import assert from "node:assert/strict";
import test from "node:test";
import { canZoomIn, fullWindow, indexAt, isZoomed, labelStep, linearTicks, moveWindow, revealIndex, visibleRange, ZOOM_STEP } from "../lib/finance/chart-zoom.ts";

// apps/mobile/test/chart_window_test.dart checks the same numbers.
const month = fullWindow(31);

test("a chart opens with every point on screen", () => {
  assert.deepEqual(month, { from: -0.5, to: 30.5 });
  assert.deepEqual(visibleRange(month, 31), { first: 0, last: 30 });
  assert.equal(isZoomed(month, 31), false);
  assert.deepEqual(fullWindow(0), { from: -0.5, to: 0.5 });
});

test("a pinch keeps the point under the fingers in place", () => {
  const zoomed = moveWindow(month, 31, { scale: 2, anchor: 0.5 });
  assert.deepEqual(zoomed, { from: 7.25, to: 22.75 });
  assert.equal(indexAt(zoomed, 31, 0.5), 15);
  assert.equal(isZoomed(zoomed, 31), true);
  assert.deepEqual(moveWindow(zoomed, 31, { scale: 0.1 }), month, "zooming out stops at the whole chart");
});

test("zooming in stops while a few points are still visible", () => {
  let view = month;
  for (let press = 0; press < 20; press++) view = moveWindow(view, 31, { scale: ZOOM_STEP });
  assert.equal(view.to - view.from, 4);
  assert.equal(canZoomIn(view, 31), false);
  assert.equal(canZoomIn(fullWindow(3), 3), false, "a short chart has nothing to zoom into");
});

test("a drag moves the window and stops at the edges", () => {
  const view = { from: 9.5, to: 19.5 };
  assert.deepEqual(moveWindow(view, 31, { anchor: 0.5, focal: 0.2 }), { from: 12.5, to: 22.5 });
  assert.deepEqual(moveWindow(view, 31, { anchor: 0, focal: 5 }), { from: -0.5, to: 9.5 });
  assert.deepEqual(moveWindow(view, 31, { anchor: 1, focal: -5 }), { from: 20.5, to: 30.5 });
  assert.deepEqual(moveWindow(month, 31, { anchor: 0, focal: 0.4 }), month, "the whole chart does not move");
});

test("choosing a point off screen brings it in", () => {
  const view = { from: 9.5, to: 19.5 };
  assert.deepEqual(revealIndex(view, 31, 12), view);
  assert.deepEqual(revealIndex(view, 31, 9), { from: 8.5, to: 18.5 });
  assert.deepEqual(revealIndex(view, 31, 20), { from: 10.5, to: 20.5 });
});

test("a tap picks the closest point", () => {
  assert.equal(indexAt(month, 31, 0), 0);
  assert.equal(indexAt(month, 31, 1), 30);
  assert.equal(indexAt(month, 31, -3), 0);
  assert.equal(indexAt(fullWindow(0), 0, 0.5), 0);
});

test("labels appear as there is room for them", () => {
  assert.equal(labelStep(month, 5), 7);
  assert.equal(labelStep(month, 12), 3);
  assert.equal(labelStep({ from: 3, to: 8 }, 5), 1);
  assert.equal(labelStep(month, 0), 28);
});

test("the amount axis has round steps from zero", () => {
  assert.deepEqual(linearTicks(900), { top: 1000, ticks: [0, 250, 500, 750, 1000] });
  assert.deepEqual(linearTicks(42_000), { top: 60_000, ticks: [0, 20_000, 40_000, 60_000] });
  assert.deepEqual(linearTicks(0), { top: 1, ticks: [0] });
});

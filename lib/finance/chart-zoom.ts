// Which part of a chart is on screen while it is enlarged.
//
// A window is measured in point indexes, with half a step of room on each side:
// ten points fill -0.5 to 9.5. Zooming and panning only move the window; the
// amount axis then fits what is inside it, so a quiet week gets the full
// height. The mobile app uses the same rules in
// apps/mobile/lib/features/chart_window.dart.

export type ChartWindow = { from: number; to: number };

/** The closest zoom still shows this many points. */
export const MIN_POINTS = 4;

/** One press of + or -. */
export const ZOOM_STEP = 1.6;

const span = (window: ChartWindow) => window.to - window.from;
const clamp = (value: number, low: number, high: number) => Math.min(Math.max(value, low), high);

export function fullWindow(count: number): ChartWindow {
  return { from: -0.5, to: Math.max(count, 1) - 0.5 };
}

function placed(from: number, size: number, count: number): ChartWindow {
  const full = fullWindow(count);
  const start = clamp(from, full.from, full.to - size);
  return { from: start, to: start + size };
}

/**
 * The window after a pinch, a drag or a turn of the wheel. The point that was
 * at `anchor` (0 = left edge, 1 = right edge) when the gesture began is now at
 * `focal`, and everything is `scale` times as wide.
 */
export function moveWindow(start: ChartWindow, count: number, { scale = 1, anchor = 0.5, focal = anchor }: { scale?: number; anchor?: number; focal?: number }): ChartWindow {
  const all = Math.max(count, 1);
  const size = clamp(span(start) / Math.max(scale, 0.01), Math.min(MIN_POINTS, all), all);
  return placed(start.from + anchor * span(start) - focal * size, size, count);
}

/** Moves the window just enough to show the point at `index`. */
export function revealIndex(window: ChartWindow, count: number, index: number): ChartWindow {
  if (index - 0.5 < window.from) return placed(index - 0.5, span(window), count);
  if (index + 0.5 > window.to) return placed(index + 0.5 - span(window), span(window), count);
  return window;
}

/** The point closest to `ratio` of the way across the window. */
export function indexAt(window: ChartWindow, count: number, ratio: number): number {
  return clamp(Math.round(window.from + clamp(ratio, 0, 1) * span(window)), 0, Math.max(count - 1, 0));
}

/** The first and last point inside the window. */
export function visibleRange(window: ChartWindow, count: number): { first: number; last: number } {
  const last = clamp(Math.floor(window.to), 0, Math.max(count - 1, 0));
  return { first: clamp(Math.ceil(window.from), 0, last), last };
}

export const isZoomed = (window: ChartWindow, count: number) => span(window) < Math.max(count, 1) - 0.01;
export const canZoomIn = (window: ChartWindow, count: number) => span(window) > Math.min(MIN_POINTS, Math.max(count, 1)) + 0.01;

/** Label every how many points, so at most about `room` labels show. Days fall back to one a week. */
export function labelStep(window: ChartWindow, room: number): number {
  const steps = [1, 2, 3, 7, 14, 28];
  return steps.find((step) => span(window) / step <= Math.max(room, 1)) ?? steps[steps.length - 1];
}

/** A linear axis from zero with round steps: its top and the labeled amounts. */
export function linearTicks(max: number): { top: number; ticks: number[] } {
  if (!(max > 0)) return { top: 1, ticks: [0] };
  const rough = max / 4;
  const power = 10 ** Math.floor(Math.log10(rough));
  const step = ([1, 2, 2.5, 5, 10].find((size) => size * power >= rough) ?? 10) * power;
  const count = Math.ceil(max / step);
  return { top: count * step, ticks: Array.from({ length: count + 1 }, (_, index) => index * step) };
}

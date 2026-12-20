// Value axis for the cash flow chart.
//
// One very large day (a salary, a sale) makes every other day a flat line on a
// linear axis. When the largest amount is far above the typical one, the axis
// switches to a log scale (log10(1 + amount)) so small days stay readable; the
// tooltip still shows the real amounts. The mobile app uses the same rule in
// apps/mobile/lib/features/chart_scale.dart.

/** How many times the typical amount the largest one may be before the axis is compressed. */
export const COMPRESS_RATIO = 20;

/** True when a linear axis would flatten most of `values`. */
export function shouldCompress(values: readonly number[]): boolean {
  const nonZero = values.filter((value) => value > 0).sort((a, b) => a - b);
  if (nonZero.length < 2) return false;
  const middle = nonZero.length / 2;
  const median = nonZero.length % 2 ? nonZero[Math.floor(middle)] : (nonZero[middle - 1] + nonZero[middle]) / 2;
  return nonZero[nonZero.length - 1] > median * COMPRESS_RATIO;
}

/** Where `value` sits on the axis. */
export function scaled(value: number, compressed: boolean): number {
  return compressed ? Math.log10(1 + Math.max(0, value)) : value;
}

/**
 * The compressed axis: its top (a power of ten) and up to five ticks, each as
 * the real amount it stands for and its place on the axis.
 */
export function compressedTicks(max: number): { top: number; ticks: { value: number; at: number }[] } {
  const top = Math.max(1, Math.ceil(Math.log10(1 + Math.max(0, max))));
  const step = Math.max(1, Math.ceil(top / 4));
  const ticks = [{ value: 0, at: 0 }];
  const powers: number[] = [];
  // Below 100 the amounts hardly matter once the axis reaches the thousands.
  const lowest = top >= 4 ? 2 : 1;
  for (let power = top; power >= lowest; power -= step) powers.push(power);
  for (const power of powers.reverse()) ticks.push({ value: 10 ** power, at: power });
  return { top, ticks };
}

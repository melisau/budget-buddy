"use client";

import { useEffect, useId, useRef, useState, type KeyboardEvent, type PointerEvent, type ReactNode } from "react";
import { ChevronLeft, ChevronRight, Maximize2, Minus, Plus, X } from "lucide-react";
import { Area, Bar, CartesianGrid, ComposedChart, Line, ReferenceDot, ReferenceLine, ResponsiveContainer, XAxis, YAxis } from "recharts";
import { FitText } from "@/components/budgetbuddy/fit-text";
import { useT } from "@/components/providers/language-provider";
import { Dialog, DialogClose, DialogContent, DialogDescription, DialogTitle } from "@/components/ui/dialog";
import { compressedTicks, scaled, shouldCompress } from "@/lib/finance/chart-scale";
import { canZoomIn, fullWindow, indexAt, isZoomed, labelStep, linearTicks, moveWindow, revealIndex, visibleRange, ZOOM_STEP, type ChartWindow } from "@/lib/finance/chart-zoom";

export type ZoomSeries = { name: string; color: string; values: (number | null)[]; dashed?: boolean; area?: boolean };

export type ZoomChart = {
  title: string;
  note: string;
  /** `label` goes on the axis, `title` over the amounts. */
  points: { label: string; title: string }[];
  series: ZoomSeries[];
  /** Entries per point, as thin bars against an axis of their own. */
  counts?: { name: string; values: number[] };
  /** Whether one huge amount may compress the axis (see lib/finance/chart-scale.ts). */
  compress?: boolean;
  /** The amounts of one point. */
  details: (index: number) => { name: string; value: string; color?: string }[];
  compact: (value: number) => string;
};

// Room around the plot, needed to know which point is under the pointer.
const LEFT = 56, RIGHT = 12, COUNT_AXIS = 36, BOTTOM = 30;
/** Less movement than this is a tap. */
const TAP = 6;

/**
 * A phone held upright shows the enlarged chart on its side, as the mobile app
 * does. Browsers cannot turn the screen, so app/globals.css turns the dialog
 * under the same condition, and "along the chart" is then down the screen.
 */
const turned = () => window.matchMedia("(max-width: 767px) and (orientation: portrait)").matches;
const along = (point: { clientX: number; clientY: number }) => turned() ? point.clientY : point.clientX;
const across = (point: { clientX: number; clientY: number }) => turned() ? point.clientX : point.clientY;
/** Where the chart starts on the screen and how long it is. */
const extent = (element: HTMLElement) => {
  const box = element.getBoundingClientRect();
  return turned() ? { start: box.top, length: box.height } : { start: box.left, length: box.width };
};

/** How far apart two fingers are. */
const distance = (touches: { clientX: number; clientY: number }[]) => Math.hypot(touches[0].clientX - touches[1].clientX, touches[0].clientY - touches[1].clientY);

/**
 * A small chart with a button that opens it full screen. Double-clicking the
 * chart or spreading two fingers on it opens it too. The mobile app has the
 * same view in apps/mobile/lib/features/chart_zoom.dart.
 */
export function ZoomableChart({ chart, legend, children }: { chart: ZoomChart; legend: ReactNode; children: ReactNode }) {
  const t = useT();
  const [open, setOpen] = useState(false);
  const pinch = useRef(0);
  const button = useRef<HTMLButtonElement>(null);
  return (
    <>
      <div className="chart-top">
        {legend}
        <button ref={button} type="button" className="chart-enlarge" aria-label={`${t("Enlarge chart")}: ${chart.title}`} title={t("Enlarge chart")} onClick={() => setOpen(true)}><Maximize2 aria-hidden="true" /></button>
      </div>
      <div
        className="chart-zoomable"
        onDoubleClick={() => setOpen(true)}
        onTouchStart={(event) => { pinch.current = event.touches.length === 2 ? distance([event.touches[0], event.touches[1]]) : 0; }}
        onTouchMove={(event) => {
          if (!pinch.current || event.touches.length !== 2) return;
          if (distance([event.touches[0], event.touches[1]]) - pinch.current < 24) return;
          pinch.current = 0;
          setOpen(true);
        }}
      >
        {children}
      </div>
      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent
          showCloseButton={false}
          className="chart-zoom"
          onOpenAutoFocus={(event) => {
            event.preventDefault();
            const dialog = event.currentTarget as HTMLElement;
            // The chart itself, so the arrow keys work at once; on a phone that would only draw a ring around it.
            const target = window.matchMedia("(pointer: coarse)").matches ? dialog : dialog.querySelector<HTMLElement>(".chart-zoom-surface");
            target?.focus({ preventScroll: true });
          }}
          onCloseAutoFocus={(event) => { event.preventDefault(); button.current?.focus({ preventScroll: true }); }}
        >
          <ZoomView key={chart.points.length} chart={chart} />
        </DialogContent>
      </Dialog>
    </>
  );
}

/** The latest point with an amount, so the view opens on real numbers; one that every line reaches, if there is any. */
function firstSelection({ points, series }: ZoomChart): number {
  const filled = points.map((_, index) => index).filter((index) => series.some((item) => (item.values[index] ?? 0) > 0));
  return filled.findLast((index) => series.every((item) => typeof item.values[index] === "number")) ?? filled.at(-1) ?? 0;
}

function ZoomView({ chart }: { chart: ZoomChart }) {
  const t = useT();
  const id = useId().replace(/:/g, "");
  const { points, series, counts } = chart;
  const count = points.length;
  const [view, setView] = useState<ChartWindow>(() => fullWindow(count));
  const [chosen, setSelected] = useState(() => firstSelection(chart));
  const [width, setWidth] = useState(320);
  const surface = useRef<HTMLDivElement>(null);
  const gesture = useRef<{ view: ChartWindow; anchor: number; size: number; x: number; y: number; moved: boolean } | null>(null);
  const pointers = useRef(new Map<number, { clientX: number; clientY: number }>());

  const selected = Math.min(chosen, Math.max(count - 1, 0));
  const showCounts = counts?.values.some((value) => value > 0) ?? false;
  const right = showCounts ? COUNT_AXIS : RIGHT;

  /** Where a place along the chart is between the edges of the plot: 0 to 1. */
  const ratioAt = (at: number) => {
    if (!surface.current) return 0;
    const { start, length } = extent(surface.current);
    return (at - start - LEFT) / Math.max(1, length - LEFT - right);
  };

  useEffect(() => {
    const element = surface.current;
    if (!element) return;
    const observer = new ResizeObserver(() => setWidth(element.clientWidth));
    observer.observe(element);
    // React listens to the wheel passively, which could not stop the page behind from moving.
    const onWheel = (event: WheelEvent) => {
      event.preventDefault();
      const { start, length } = extent(element);
      const plot = Math.max(1, length - LEFT - right);
      const unit = event.deltaMode === 1 ? 16 : event.deltaMode === 2 ? 400 : 1;
      if (Math.abs(event.deltaX) > Math.abs(event.deltaY)) {
        setView((previous) => moveWindow(previous, count, { anchor: 0, focal: -(event.deltaX * unit) / plot }));
        return;
      }
      const anchor = Math.min(1, Math.max(0, (along(event) - start - LEFT) / plot));
      // A trackpad pinch arrives as a wheel with ctrl and much smaller steps.
      const scale = Math.exp(-event.deltaY * unit * (event.ctrlKey ? 0.01 : 0.002));
      setView((previous) => moveWindow(previous, count, { scale, anchor }));
    };
    element.addEventListener("wheel", onWheel, { passive: false });
    return () => { observer.disconnect(); element.removeEventListener("wheel", onWheel); };
  }, [count, right]);

  const zoom = (scale: number) => setView((previous) => {
    // Around the selected point while it is on screen.
    const at = (selected - previous.from) / (previous.to - previous.from);
    return moveWindow(previous, count, { scale, anchor: at >= 0 && at <= 1 ? at : 0.5 });
  });
  const select = (index: number) => {
    const next = Math.min(Math.max(index, 0), Math.max(count - 1, 0));
    setSelected(next);
    setView((previous) => revealIndex(previous, count, next));
  };

  /** Starts over from the fingers that are down now. */
  const begin = (moved: boolean) => {
    const held = [...pointers.current.values()];
    if (!held.length) { gesture.current = null; return; }
    const x = held.reduce((sum, point) => sum + along(point), 0) / held.length;
    gesture.current = { view, anchor: ratioAt(x), size: held.length > 1 ? distance(held) : 0, x, y: across(held[0]), moved };
  };
  const onPointerDown = (event: PointerEvent<HTMLDivElement>) => {
    if (event.pointerType === "mouse" && event.button !== 0) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    pointers.current.set(event.pointerId, event);
    begin(pointers.current.size > 1);
  };
  const onPointerMove = (event: PointerEvent<HTMLDivElement>) => {
    if (!pointers.current.has(event.pointerId)) {
      if (event.pointerType === "mouse") setSelected(indexAt(view, count, ratioAt(along(event))));
      return;
    }
    pointers.current.set(event.pointerId, event);
    const start = gesture.current;
    if (!start) return;
    const held = [...pointers.current.values()];
    const x = held.reduce((sum, point) => sum + along(point), 0) / held.length;
    if (!start.moved && Math.hypot(x - start.x, across(event) - start.y) < TAP) return;
    start.moved = true;
    const scale = held.length > 1 && start.size > 0 ? distance(held) / start.size : 1;
    setView(moveWindow(start.view, count, { scale, anchor: start.anchor, focal: ratioAt(x) }));
  };
  const onPointerEnd = (event: PointerEvent<HTMLDivElement>) => {
    if (!pointers.current.delete(event.pointerId)) return;
    if (event.type === "pointerup" && gesture.current && !gesture.current.moved) setSelected(indexAt(view, count, ratioAt(along(event))));
    begin(true);
  };
  const onKeyDown = (event: KeyboardEvent<HTMLDivElement>) => {
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    const act = {
      ArrowLeft: () => select(selected - 1), ArrowRight: () => select(selected + 1),
      ArrowDown: () => select(selected - 1), ArrowUp: () => select(selected + 1),
      Home: () => select(0), End: () => select(count - 1),
      "+": () => zoom(ZOOM_STEP), "=": () => zoom(ZOOM_STEP), "-": () => zoom(1 / ZOOM_STEP), "0": () => setView(fullWindow(count)),
    }[event.key];
    if (!act) return;
    event.preventDefault();
    act();
  };

  // The amount axis fits what is on screen, so quiet days get the full height.
  const { first, last } = visibleRange(view, count);
  const amounts = series.flatMap((item) => item.values.slice(first, last + 1)).filter((value) => value !== null);
  const top = Math.max(0, ...amounts);
  const compressed = Boolean(chart.compress) && shouldCompress(amounts);
  const linear = linearTicks(top);
  const axis = compressed ? compressedTicks(top) : { top: linear.top, ticks: linear.ticks.map((value) => ({ value, at: value })) };
  const maxCount = Math.max(1, ...(counts?.values.slice(first, last + 1) ?? []));
  const step = labelStep(view, (width - LEFT - right) / 56);
  const ticks = points.map((_, index) => index).filter((index) => index % step === 0 && index >= first && index <= last);
  const rows = points.map((_, index) => ({
    index, count: counts?.values[index] ?? 0,
    ...Object.fromEntries(series.map((item, at) => { const value = item.values[index]; return [`s${at}`, value === null || value === undefined ? null : scaled(value, compressed)]; })),
  }));
  const dots = view.to - view.from <= 12;
  const details = count ? chart.details(selected) : [];

  return (
    <>
      <header>
        <div><DialogTitle>{chart.title}</DialogTitle><DialogDescription>{chart.note}</DialogDescription></div>
        <DialogClose className="chart-zoom-button" aria-label={t("Close")}><X aria-hidden="true" /></DialogClose>
      </header>
      <section className="chart-zoom-details">
        <div>
          <button type="button" className="chart-zoom-button" aria-label={t("Previous point")} disabled={selected <= 0} onClick={() => select(selected - 1)}><ChevronLeft aria-hidden="true" /></button>
          <b>{points[selected]?.title}</b>
          <button type="button" className="chart-zoom-button" aria-label={t("Next point")} disabled={selected >= count - 1} onClick={() => select(selected + 1)}><ChevronRight aria-hidden="true" /></button>
        </div>
        <dl aria-live="polite">{details.map((row) => <div key={row.name}><dt>{row.color && <i style={{ background: row.color }} />}{row.name}</dt><dd><FitText>{row.value}</FitText></dd></div>)}</dl>
      </section>
      <div
        ref={surface}
        className={`chart-zoom-surface ${isZoomed(view, count) ? "zoomed" : ""}`}
        role="slider"
        tabIndex={0}
        aria-label={chart.title}
        aria-valuemin={1}
        aria-valuemax={Math.max(count, 1)}
        aria-valuenow={selected + 1}
        aria-valuetext={points[selected]?.title}
        onPointerDown={onPointerDown}
        onPointerMove={onPointerMove}
        onPointerUp={onPointerEnd}
        onPointerCancel={onPointerEnd}
        onKeyDown={onKeyDown}
      >
        <ResponsiveContainer minWidth={0} initialDimension={{ width: 320, height: 320 }}>
          <ComposedChart data={rows} margin={{ top: 12, right: showCounts ? 0 : RIGHT, bottom: 0, left: 0 }} accessibilityLayer={false}>
            <defs>
              {series.map((item, at) => <linearGradient key={item.name} id={`${id}-${at}`} x1="0" y1="0" x2="0" y2="1"><stop offset="0%" style={{ stopColor: item.color, stopOpacity: 0.3 }} /><stop offset="100%" style={{ stopColor: item.color, stopOpacity: 0.02 }} /></linearGradient>)}
            </defs>
            <CartesianGrid yAxisId="amount" vertical={false} stroke="var(--c-s-dfe3ed)" strokeDasharray="3 4" />
            <XAxis type="number" dataKey="index" height={BOTTOM} domain={[view.from, view.to]} allowDataOverflow ticks={ticks} interval={0} tickFormatter={(index: number) => points[index]?.label ?? ""} tickLine={false} tickMargin={8} />
            <YAxis yAxisId="amount" width={LEFT} domain={[0, axis.top]} allowDataOverflow ticks={axis.ticks.map((tick) => tick.at)} interval={0} tickFormatter={(at: number) => chart.compact(axis.ticks.find((tick) => tick.at === at)?.value ?? 0)} tickLine={false} axisLine={false} />
            {/* Bars stay in the bottom third, under the lines. */}
            {showCounts && <YAxis yAxisId="count" orientation="right" width={COUNT_AXIS} domain={[0, maxCount * 3]} allowDataOverflow ticks={[0, maxCount]} interval={0} tickLine={false} axisLine={false} />}
            {showCounts && <Bar yAxisId="count" dataKey="count" fill="var(--chart-current)" fillOpacity={0.35} barSize={dots ? 10 : 4} isAnimationActive={false} />}
            {series.map((item, at) => item.area
              ? <Area key={item.name} yAxisId="amount" type="linear" dataKey={`s${at}`} stroke={item.color} strokeWidth={2.5} fill={`url(#${id}-${at})`} dot={dots ? { r: 3.5, fill: item.color, fillOpacity: 1, strokeWidth: 0 } : false} isAnimationActive={false} />
              : <Line key={item.name} yAxisId="amount" type="linear" dataKey={`s${at}`} stroke={item.color} strokeWidth={item.dashed ? 2 : 2.5} strokeDasharray={item.dashed ? "5 5" : undefined} dot={dots && !item.dashed ? { r: 3.5, fill: item.color, strokeWidth: 0 } : false} isAnimationActive={false} />)}
            {selected >= first && selected <= last && <ReferenceLine yAxisId="amount" x={selected} stroke="var(--c-t-66708b)" strokeDasharray="3 3" />}
            {selected >= first && selected <= last && series.map((item) => { const value = item.values[selected]; return value === null || value === undefined ? null : <ReferenceDot key={item.name} yAxisId="amount" x={selected} y={scaled(value, compressed)} r={5} fill={item.color} stroke="var(--c-s-ffffff)" strokeWidth={2} />; })}
          </ComposedChart>
        </ResponsiveContainer>
      </div>
      <footer>
        <p><span className="for-touch">{t("Spread two fingers to zoom, drag to move, tap to see the amounts.")}</span><span className="for-mouse">{t("Turn the wheel to zoom, drag to move, point to see the amounts.")}</span>{compressed && ` ${t("The scale is compressed so small amounts stay visible.")}`}</p>
        <div role="group" aria-label={t("Zoom")}>
          <button type="button" className="chart-zoom-button" aria-label={t("Zoom out")} disabled={!isZoomed(view, count)} onClick={() => zoom(1 / ZOOM_STEP)}><Minus aria-hidden="true" /></button>
          <button type="button" className="chart-zoom-button" aria-label={t("Zoom in")} disabled={!canZoomIn(view, count)} onClick={() => zoom(ZOOM_STEP)}><Plus aria-hidden="true" /></button>
          <button type="button" className="chart-zoom-button wide" disabled={!isZoomed(view, count)} onClick={() => setView(fullWindow(count))}>{t("Show all")}</button>
        </div>
      </footer>
    </>
  );
}

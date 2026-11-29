"use client";

import { Bar, BarChart, CartesianGrid, Line, LineChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";

// Colors come from CSS so light and dark use their own validated steps.
const INCOME = "var(--chart-income)", EXPENSE = "var(--chart-expense)", CURRENT = "var(--chart-current)", PREVIOUS = "var(--chart-previous)";
const tick = { fontSize: 11, fill: "var(--c-t-66708b)" };
const initial = { width: 320, height: 220 };

type Format = (value: number) => string;
type Row = { name: string; value: string; color?: string };

function Tip({ title, rows }: { title: string; rows: Row[] }) {
  return <div className="chart-tip"><b>{title}</b>{rows.map((row) => <span key={row.name}>{row.color && <i style={{ background: row.color }} />}{row.name}<strong>{row.value}</strong></span>)}</div>;
}

export function ChartLegend({ items }: { items: { name: string; color: string; dashed?: boolean }[] }) {
  return <ul className="chart-legend">{items.map((item) => <li key={item.name}><i className={item.dashed ? "dashed" : ""} style={item.dashed ? { borderColor: item.color } : { background: item.color }} />{item.name}</li>)}</ul>;
}

export type FlowShow = "all" | "expense" | "income";
export type FlowPoint = { label: string; title: string; income: number; expense: number };

export function FlowChart({ points, money, compact, names, daily, show }: { points: FlowPoint[]; money: Format; compact: Format; names: { income: string; expense: string; net: string }; daily: boolean; show: FlowShow }) {
  return <ResponsiveContainer minWidth={0} initialDimension={initial}>
    <BarChart data={points} barGap={2} barCategoryGap={daily ? "14%" : "24%"} margin={{ top: 8, right: 4, left: 0, bottom: 0 }}>
      <CartesianGrid vertical={false} stroke="var(--c-s-e6e9f2)" />
      <XAxis dataKey="label" interval={daily ? 0 : "preserveStartEnd"} minTickGap={daily ? 0 : 10} tick={daily ? { ...tick, fontSize: 10 } : tick} axisLine={{ stroke: "var(--c-s-dfe3ed)" }} tickLine={false} />
      <YAxis width={52} tickFormatter={compact} tick={tick} axisLine={false} tickLine={false} />
      <Tooltip cursor={{ fill: "var(--c-s-f5f7fb)" }} content={({ active, payload }) => {
        const point = payload?.[0]?.payload as FlowPoint | undefined;
        if (!active || !point) return null;
        return <Tip title={point.title} rows={[{ name: names.income, value: money(point.income), color: INCOME }, { name: names.expense, value: money(point.expense), color: EXPENSE }, { name: names.net, value: money(point.income - point.expense) }]} />;
      }} />
      <Bar hide={show === "expense"} dataKey="income" name={names.income} fill={INCOME} radius={[4, 4, 0, 0]} maxBarSize={22} isAnimationActive={false} />
      <Bar hide={show === "income"} dataKey="expense" name={names.expense} fill={EXPENSE} radius={[4, 4, 0, 0]} maxBarSize={22} isAnimationActive={false} />
    </BarChart>
  </ResponsiveContainer>;
}

export type PacePoint = { label: string; current: number | null; previous: number | null };

export function PaceChart({ points, money, compact, names }: { points: PacePoint[]; money: Format; compact: Format; names: { current: string; previous: string } }) {
  return <ResponsiveContainer minWidth={0} initialDimension={initial}>
    <LineChart data={points} margin={{ top: 8, right: 8, left: 0, bottom: 0 }}>
      <CartesianGrid vertical={false} stroke="var(--c-s-e6e9f2)" />
      <XAxis dataKey="label" interval="preserveStartEnd" minTickGap={18} tick={tick} axisLine={{ stroke: "var(--c-s-dfe3ed)" }} tickLine={false} />
      <YAxis width={52} tickFormatter={compact} tick={tick} axisLine={false} tickLine={false} />
      <Tooltip cursor={{ stroke: "var(--c-t-66708b)", strokeDasharray: "3 3" }} content={({ active, payload }) => {
        const point = payload?.[0]?.payload as PacePoint | undefined;
        if (!active || !point) return null;
        const rows: Row[] = [];
        if (point.current !== null) rows.push({ name: names.current, value: money(point.current), color: CURRENT });
        if (point.previous !== null) rows.push({ name: names.previous, value: money(point.previous), color: PREVIOUS });
        return <Tip title={point.label} rows={rows} />;
      }} />
      <Line dataKey="previous" name={names.previous} stroke={PREVIOUS} strokeWidth={2} strokeDasharray="5 5" dot={false} isAnimationActive={false} />
      <Line dataKey="current" name={names.current} stroke={CURRENT} strokeWidth={2.5} dot={points.length <= 6 ? { r: 4, fill: CURRENT, stroke: "var(--c-s-ffffff)", strokeWidth: 2 } : false} activeDot={{ r: 5, stroke: "var(--c-s-ffffff)", strokeWidth: 2 }} isAnimationActive={false} />
    </LineChart>
  </ResponsiveContainer>;
}

/** Horizontal bars in one hue; every row carries its own numbers, so color is not needed to read it. */
export function CategoryBars({ rows }: { rows: { name: string; value: string; note: string; share: string; width: number; change: { text: string; worse: boolean } | null }[] }) {
  return <ul className="category-bars">{rows.map((row) => <li key={row.name}>
    <div><b>{row.name}</b><strong>{row.value}</strong></div>
    <span className="track"><i style={{ width: `${Math.max(1.5, row.width * 100)}%` }} /></span>
    <small><span>{row.share} · {row.note}</span>{row.change && <span className={row.change.worse ? "worse" : "better"}>{row.change.text}</span>}</small>
  </li>)}</ul>;
}

export function WeekdayBars({ days }: { days: { label: string; title: string; value: string; height: number; top: boolean }[] }) {
  return <ul className="weekday-bars">{days.map((day) => <li key={day.label} className={day.top ? "top" : ""} title={`${day.title}: ${day.value}`}>
    <small>{day.value}</small><span><i style={{ height: `${day.height * 100}%` }} /></span><b>{day.label}</b>
  </li>)}</ul>;
}

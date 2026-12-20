"use client";

import { useId } from "react";
import { Area, Bar, CartesianGrid, ComposedChart, ResponsiveContainer, Tooltip, XAxis, YAxis } from "recharts";
import { compressedTicks, scaled, shouldCompress } from "@/lib/finance/chart-scale";

export type CashFlowPoint = {
  key: string;
  /** Axis label; empty on days that get no label. */
  label: string;
  /** Tooltip title, such as "8 Aralık" or "Aralık 2026". */
  title: string;
  income: number;
  expense: number;
  /** Income and expense entries that day; missing for months and older servers. */
  count?: number;
};

type Props = {
  data: CashFlowPoint[];
  locale: string;
  money: (amount: number) => string;
  names: { income: string; expense: string; count: string; amount: string; compressed: string };
  ariaLabel: string;
};

const INCOME = "var(--chart-income)";
const EXPENSE = "var(--chart-expense)";
const COUNT = "var(--chart-current)";

/**
 * Income and expenses as lines over a soft filled area, with the number of
 * entries as thin bars along the bottom against a second axis on the right.
 * When one day dwarfs the rest the amount axis is compressed (see
 * lib/finance/chart-scale.ts); the tooltip always shows the real amounts.
 */
export function CashFlowChart({ data, locale, money, names, ariaLabel }: Props) {
  const id = useId().replace(/:/g, "");
  const compressed = shouldCompress(data.flatMap((item) => [item.income, item.expense]));
  const max = data.reduce((top, item) => Math.max(top, item.income, item.expense), 0);
  const axis = compressed ? compressedTicks(max) : null;
  const showCount = data.some((item) => typeof item.count === "number") && data.some((item) => (item.count ?? 0) > 0);
  const maxCount = data.reduce((top, item) => Math.max(top, item.count ?? 0), 0);
  const compact = new Intl.NumberFormat(locale, { notation: "compact", maximumFractionDigits: 1 });
  const rows = data.map((item) => ({ ...item, incomeAt: scaled(item.income, compressed), expenseAt: scaled(item.expense, compressed) }));
  const labeled = data.filter((item) => item.label).map((item) => item.key);
  const labelFor = new Map(data.map((item) => [item.key, item.label]));
  // Bars stay in the bottom third, under the lines, like volume under a price.
  const countTop = Math.max(3, maxCount * 3);

  return (
    <>
      <ul className="chart-legend cashflow-legend" aria-hidden="true">
        <li><i className="income" />{names.income}</li>
        <li><i className="expense" />{names.expense}</li>
        {showCount && <li><i className="count" />{names.count}</li>}
      </ul>
      <div className="chart cashflow-chart" role="img" aria-label={ariaLabel}>
        <ResponsiveContainer minWidth={0} initialDimension={{ width: 320, height: 220 }}>
          <ComposedChart data={rows} margin={{ top: 8, right: showCount ? 0 : 8, bottom: 0, left: 0 }}>
            <defs>
              <linearGradient id={`${id}-income`} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" style={{ stopColor: INCOME, stopOpacity: 0.32 }} />
                <stop offset="100%" style={{ stopColor: INCOME, stopOpacity: 0.02 }} />
              </linearGradient>
              <linearGradient id={`${id}-expense`} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" style={{ stopColor: EXPENSE, stopOpacity: 0.28 }} />
                <stop offset="100%" style={{ stopColor: EXPENSE, stopOpacity: 0.02 }} />
              </linearGradient>
            </defs>
            <CartesianGrid yAxisId="amount" strokeDasharray="3 4" strokeOpacity={0.6} vertical={labeled.length > 0 && labeled.length < data.length} />
            <XAxis dataKey="key" ticks={labeled} interval={0} tickFormatter={(key: string) => labelFor.get(key) ?? ""} tickLine={false} minTickGap={4} />
            <YAxis
              yAxisId="amount"
              width={56}
              domain={axis ? [0, axis.top] : [0, "auto"]}
              ticks={axis?.ticks.map((tick) => tick.at)}
              interval={axis ? 0 : "preserveEnd"}
              tickFormatter={(value: number) => compact.format(axis ? axis.ticks.find((tick) => tick.at === value)?.value ?? 0 : value)}
              label={{ value: names.amount, angle: -90, position: "insideLeft", offset: 4, className: "cashflow-axis-title income" }}
              tickLine={false}
              axisLine={false}
            />
            {showCount && (
              <YAxis
                yAxisId="count"
                orientation="right"
                width={40}
                domain={[0, countTop]}
                ticks={[0, countTop / 3]}
                interval={0}
                allowDecimals={false}
                label={{ value: names.count, angle: 90, position: "insideRight", offset: 4, className: "cashflow-axis-title count" }}
                tickLine={false}
                axisLine={false}
              />
            )}
            <Tooltip
              labelFormatter={(_, payload) => payload?.[0]?.payload?.title ?? ""}
              formatter={(_value, name, item) => {
                const point = item.payload as CashFlowPoint;
                if (item.dataKey === "count") return [String(point.count ?? 0), name];
                return [money(item.dataKey === "incomeAt" ? point.income : point.expense), name];
              }}
            />
            {showCount && <Bar yAxisId="count" dataKey="count" name={names.count} fill={COUNT} fillOpacity={0.35} maxBarSize={4} isAnimationActive={false} />}
            <Area yAxisId="amount" type="linear" dataKey="incomeAt" name={names.income} stroke={INCOME} strokeWidth={2} fill={`url(#${id}-income)`} dot={false} activeDot={{ r: 4 }} />
            <Area yAxisId="amount" type="linear" dataKey="expenseAt" name={names.expense} stroke={EXPENSE} strokeWidth={2} fill={`url(#${id}-expense)`} dot={false} activeDot={{ r: 4 }} />
          </ComposedChart>
        </ResponsiveContainer>
      </div>
      {compressed && <p className="cashflow-note">{names.compressed}</p>}
    </>
  );
}

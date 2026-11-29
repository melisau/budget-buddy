import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Small cards side by side with the page's main numbers; the last one is full width.
class SummaryCards extends StatelessWidget {
  const SummaryCards(this.items, {super.key});

  final List<({String label, String value, String? note, Color? color})> items;

  Widget _card(
    BuildContext context,
    ({String label, String value, String? note, Color? color}) item,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.label, style: TextStyle(color: context.muted)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.value,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: item.color ?? context.ink,
              ),
            ),
          ),
          if (item.note != null)
            Text(
              item.note!,
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _card(context, items[0])),
            const SizedBox(width: 10),
            Expanded(child: _card(context, items[1])),
          ],
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(width: double.infinity, child: _card(context, items[2])),
    ],
  );
}

class PlanHeading extends StatelessWidget {
  const PlanHeading(this.title, {super.key, this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 24, 2, 10),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: context.ink,
          ),
        ),
        if (trailing != null)
          Text(trailing!, style: TextStyle(color: context.muted, fontSize: 13)),
      ],
    ),
  );
}

/// A rounded box behind a list row's icon.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: context.soft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
}

class PlanBadge extends StatelessWidget {
  const PlanBadge(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  /// Readable amber in both modes.
  static Color soon(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFFE88030)
      : const Color(0xFFB45309);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(
      color: (color ?? context.muted).withValues(alpha: .13),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color ?? context.muted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

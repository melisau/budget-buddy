import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import 'brand_badge.dart';
import 'common.dart';
import 'plan_math.dart';

/// What members chose to show this group: goal progress and upcoming payments.
class FamilyShared extends ConsumerWidget {
  const FamilyShared({super.key, required this.group});

  final Item group;

  String _member(Object? userId) {
    for (final m in rows(group['members'])) {
      if ('${m['userId']}' == '$userId') {
        return '${m['name'] ?? m['email'] ?? t('Üye')}';
      }
    }
    return t('Üye');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = '${group['id']}';
    final goals = ref.watch(pageProvider('family/$id/shopping'));
    final upcoming = ref.watch(pageProvider('family/$id/upcoming'));
    return Column(
      children: [
        _section(
          context,
          tx('Paylaşılan hedefler', 'Shared goals', 'Geteilte Ziele'),
          tx(
            'Yalnızca ad ve ilerleme görünür, tutarlar görünmez.',
            'Only the name and progress are shown, not the amounts.',
            'Nur Name und Fortschritt sind sichtbar, keine Beträge.',
          ),
          goals,
          () => ref.invalidate(pageProvider('family/$id/shopping')),
          (d) => [
            for (final g in rows(d['sharedGoals'])) _goal(context, g),
            if (rows(d['sharedGoals']).isEmpty)
              _note(
                context,
                tx(
                  'Henüz paylaşılan hedef yok. Hedefler’de ⋯ menüsünden paylaşabilirsin.',
                  'No shared goals yet. Share one from its ⋯ menu in Goals.',
                  'Noch keine geteilten Ziele. Teile eines über das ⋯-Menü in Ziele.',
                ),
              ),
          ],
        ),
        const Gap(),
        _section(
          context,
          tx('Yaklaşan ödemeler', 'Upcoming payments', 'Anstehende Zahlungen'),
          tx(
            'Üyelerin paylaştığı ödemeler · 30 gün',
            'Payments members share · 30 days',
            'Von Mitgliedern geteilt · 30 Tage',
          ),
          upcoming,
          () => ref.invalidate(pageProvider('family/$id/upcoming')),
          (d) => [
            for (final p in rows(d['upcoming'])) _payment(context, p),
            if (rows(d['upcoming']).isEmpty)
              _note(
                context,
                tx(
                  'Paylaşılan yaklaşan ödeme yok.',
                  'No shared upcoming payments.',
                  'Keine geteilten anstehenden Zahlungen.',
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _note(BuildContext context, String text) =>
      Text(text, style: TextStyle(color: context.muted));

  Widget _section(
    BuildContext context,
    String title,
    String note,
    AsyncValue<Map<String, dynamic>> data,
    VoidCallback retry,
    List<Widget> Function(Map<String, dynamic>) children,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
              Text(note, style: TextStyle(color: context.muted, fontSize: 13)),
            ],
          ),
          ...data.when(
            loading: () => const [Center(child: CircularProgressIndicator())],
            error: (e, _) => [
              TextButton(
                onPressed: retry,
                child: Text('$e · ${t('Tekrar dene')}'),
              ),
            ],
            data: children,
          ),
        ],
      ),
    ),
  );

  Widget _goal(BuildContext context, Item goal) {
    final progress = asNum(goal['progress']).clamp(0, 100).toInt();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${goal['name']} · ${_member(goal['sharedByUserId'])}',
                style: TextStyle(color: context.ink),
              ),
            ),
            Text(
              tx('%$progress', '$progress%', '$progress %'),
              style: TextStyle(fontWeight: FontWeight.w700, color: context.ink),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: progress / 100,
          minHeight: 8,
          borderRadius: BorderRadius.circular(8),
          color: progress >= 100 ? context.income : context.accent,
          backgroundColor: context.soft,
        ),
      ],
    );
  }

  Widget _payment(BuildContext context, Item item) {
    final brandName = brandFor('${item['title']}');
    final isIncome = item['type'] == 'income';
    return Row(
      spacing: 12,
      children: [
        if (brandName != null)
          BrandBadge(brandName, size: 20)
        else
          Icon(Icons.event_outlined, size: 20, color: context.muted),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${item['title']}', style: TextStyle(color: context.ink)),
              Text(
                '${_member(item['ownerUserId'])} · ${shortDate('${item['nextDate']}')}',
                style: TextStyle(color: context.muted, fontSize: 13),
              ),
            ],
          ),
        ),
        Text(
          '${isIncome ? '+' : '−'}${money(asNum(item['amount']), '${group['currency'] ?? 'TRY'}')}',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: isIncome ? context.income : context.expense,
          ),
        ),
      ],
    );
  }
}

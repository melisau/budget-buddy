import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import 'allowance.dart';
import 'common.dart';
import 'data.dart';
import 'plan_math.dart';
import 'plan_widgets.dart';

const _path = 'goals';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [Item? goal]) =>
      showFormSheet(
        context,
        title: goal == null
            ? t('Hedef ekle')
            : tx('Hedefi düzenle', 'Edit goal', 'Ziel bearbeiten'),
        fields: [
          FieldSpec('name', t('Hedef adı'), initial: goal?['name']),
          FieldSpec(
            'targetAmount',
            t('Hedef tutar'),
            kind: FieldKind.amount,
            initial: goal?['target_amount'],
          ),
          FieldSpec(
            'deadline',
            t('Hedef tarihi'),
            kind: FieldKind.date,
            required: false,
            initial: goal?['deadline'],
          ),
        ],
        onSubmit: (v) async {
          final api = ref.read(apiProvider);
          final body = {...v, 'deadline': v['deadline'] ?? ''};
          goal == null
              ? await api.post(_path, body)
              : await api.patch('$_path/${goal['id']}', body);
          ref.invalidate(pageProvider(_path));
        },
      );

  Future<void> _addMoney(BuildContext context, WidgetRef ref, Item goal) =>
      showFormSheet(
        context,
        title: tx(
          '${goal['name']} için ekle',
          'Add to ${goal['name']}',
          'Zu ${goal['name']} hinzufügen',
        ),
        fields: [FieldSpec('addAmount', t('Tutar'), kind: FieldKind.amount)],
        onSubmit: (v) async {
          await ref.read(apiProvider).patch('$_path/${goal['id']}', v);
          ref.invalidate(pageProvider(_path));
        },
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Both are optional here: the goals show without them.
    final groups = rows(ref.watch(pageProvider('family')).value?['groups']);
    final plan = (ref.watch(pageProvider('allowance')).value?['plan'] as Map?)
        ?.cast<String, dynamic>();
    return ApiPage(
      title: t('Hedefler'),
      path: _path,
      refreshAlso: const ['family', 'allowance'],
      addLabel: t('Hedef ekle'),
      onAdd: (context, ref, _) => _edit(context, ref),
      builder: (context, ref, d) {
        final goals = rows(d['goals']);
        final currency = '${d['currency']}';
        final today = DateTime.now();
        final summary = summarizeGoals(goals, today);
        return [
          if (goals.isEmpty)
            EmptyNote(t('Henüz hedef yok.'))
          else ...[
            SummaryCards([
              (
                label: tx('Toplam biriken', 'Saved so far', 'Bisher gespart'),
                value: money(summary.saved, currency),
                note: null,
                color: null,
              ),
              (
                label: tx('Toplam kalan', 'Still to save', 'Noch zu sparen'),
                value: money(summary.remaining, currency),
                note: null,
                color: null,
              ),
              (
                label: tx(
                  'Aylık gereken',
                  'Needed per month',
                  'Monatlich nötig',
                ),
                value: summary.monthly > 0
                    ? money(summary.monthly, currency)
                    : '—',
                note: tx(
                  'Tarihi olan hedefler için',
                  'For goals with a target date',
                  'Für Ziele mit Zieldatum',
                ),
                color: null,
              ),
            ]),
            const Gap(),
            ?_compare(context, plan, summary.monthly, currency),
            for (final goal in sortGoals(goals)) ...[
              _card(context, ref, goal, currency, today, groups),
              const Gap(),
            ],
          ],
          const SizedBox(height: 12),
          _planCard(context, plan),
        ];
      },
    );
  }

  /// The income plan is kept in TRY, so it is only compared with TRY goals.
  Widget? _compare(
    BuildContext context,
    Item? plan,
    num monthly,
    String currency,
  ) {
    if (plan == null || monthly <= 0 || currency != 'TRY') return null;
    final saved = splitAllowance(
      asNum(plan['monthly_amount']),
      asNum(plan['savings_percent']),
    ).saved;
    if (saved <= 0) return null;
    final enough = saved >= monthly;
    final has = money(saved), needs = money(monthly);
    final color = enough ? context.income : PlanBadge.soon(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        enough
            ? tx(
                'Planın hedeflerine yetiyor: ayda $has ayırıyorsun, $needs gerekiyor.',
                'Your plan covers your goals: you set aside $has a month and need $needs.',
                'Dein Plan reicht: Du legst monatlich $has zurück, nötig sind $needs.',
              )
            : tx(
                'Planın ayda $has, hedeflerin ayda $needs gerektiriyor. Tarihleri uzatabilir ya da payı artırabilirsin.',
                'Your plan saves $has a month; your goals need $needs. You can move the dates or raise the share.',
                'Dein Plan spart monatlich $has, deine Ziele brauchen $needs. Verschiebe die Termine oder erhöhe den Anteil.',
              ),
        style: TextStyle(color: color),
      ),
    );
  }

  Widget _planCard(BuildContext context, Item? plan) {
    final split = plan == null
        ? null
        : splitAllowance(
            asNum(plan['monthly_amount']),
            asNum(plan['savings_percent']),
          );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: IconTile(
          child: Icon(Icons.savings_outlined, color: context.accent),
        ),
        title: Text(
          t('Gelir Planı'),
          style: TextStyle(fontWeight: FontWeight.w700, color: context.ink),
        ),
        subtitle: Text(
          split == null
              ? tx(
                  'Aylık gelirinin ne kadarını biriktireceğini belirle',
                  'Decide how much of your income to save',
                  'Lege fest, wie viel du monatlich sparst',
                )
              : tx(
                  'Her ay birikime ${money(split.saved)} · kullanıma kalan ${money(split.spendable)}',
                  'Save ${money(split.saved)} a month · ${money(split.spendable)} left to spend',
                  'Monatlich ${money(split.saved)} sparen · ${money(split.spendable)} übrig',
                ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AllowanceScreen()),
        ),
      ),
    );
  }

  Widget? _deadline(BuildContext context, Item goal, DateTime today) {
    final days = daysLeft(goal['deadline'], today);
    if (days == null || days > 60 || goalRemaining(goal) == 0) return null;
    if (days < 0) {
      return PlanBadge(
        tx('Süresi geçti', 'Past the target date', 'Zieldatum überschritten'),
        color: context.expense,
      );
    }
    return PlanBadge(
      days == 0
          ? tx('Son gün', 'Last day', 'Letzter Tag')
          : tx(
              '$days gün kaldı',
              days == 1 ? '1 day left' : '$days days left',
              days == 1 ? 'Noch 1 Tag' : 'Noch $days Tage',
            ),
      color: PlanBadge.soon(context),
    );
  }

  Widget _card(
    BuildContext context,
    WidgetRef ref,
    Item goal,
    String currency,
    DateTime today,
    List<Item> groups,
  ) {
    final current = asNum(goal['current_amount']);
    final target = asNum(goal['target_amount']);
    final remaining = goalRemaining(goal);
    final complete = remaining == 0;
    final ratio = target > 0 ? (current / target).clamp(0, 1).toDouble() : 0.0;
    final percent = NumberFormat.percentPattern(I18n.locale)
        .format((ratio * 100).floor() / 100);
    final needed = monthlyNeeded(goal, today);
    final shared = ((goal['sharedFamilyGroupIds'] as List?) ?? const []).map(
      (id) => '$id',
    );
    final sharedNames = [
      for (final g in groups)
        if (shared.contains('${g['id']}')) '${g['name']}',
    ];
    final badge = _deadline(context, goal, today);
    final muted = TextStyle(color: context.muted, fontSize: 13);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconTile(
                  child: Icon(
                    complete ? Icons.check_circle_outline : Icons.track_changes,
                    color: complete ? context.income : context.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${goal['name']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: context.ink,
                        ),
                      ),
                      Text(
                        goal['deadline'] == null
                            ? tx(
                                'Hedef tarih yok',
                                'No target date',
                                'Kein Zieldatum',
                              )
                            : shortDate('${goal['deadline']}'),
                        style: muted,
                      ),
                    ],
                  ),
                ),
                _menu(context, ref, goal, groups, shared.toSet()),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 8,
              children: [
                Text(
                  money(current, currency),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('/ ${money(target, currency)}', style: muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              color: complete ? context.income : context.accent,
              backgroundColor: context.soft,
              semanticsLabel: '${goal['name']}',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: [
                Text(
                  complete
                      ? tx('Tamamlandı', 'Completed', 'Erreicht')
                      : tx(
                          '$percent tamamlandı',
                          '$percent complete',
                          '$percent erreicht',
                        ),
                  style: muted,
                ),
                if (!complete)
                  Text(
                    tx(
                      '${money(remaining, currency)} kaldı',
                      '${money(remaining, currency)} to go',
                      'Noch ${money(remaining, currency)}',
                    ),
                    style: muted,
                  ),
              ],
            ),
            if (needed != null) ...[
              const SizedBox(height: 8),
              Text(
                tx(
                  'Yetişmek için ayda yaklaşık ${money(needed, currency)}',
                  'About ${money(needed, currency)} a month to make it',
                  'Etwa ${money(needed, currency)} im Monat, um es zu schaffen',
                ),
                style: TextStyle(color: context.ink, fontSize: 14),
              ),
            ],
            if (badge != null || sharedNames.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ?badge,
                  for (final name in sharedNames) PlanBadge(name),
                ],
              ),
            ],
            if (!complete) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  backgroundColor: context.soft,
                  foregroundColor: context.accent,
                ),
                onPressed: () => _addMoney(context, ref, goal),
                icon: const Icon(Icons.add),
                label: Text(t('Para ekle')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _menu(
    BuildContext context,
    WidgetRef ref,
    Item goal,
    List<Item> groups,
    Set<String> shared,
  ) => PopupMenuButton<String>(
    icon: Icon(Icons.more_horiz, color: context.muted),
    tooltip: tx(
      '${goal['name']}: diğer işlemler',
      '${goal['name']}: more options',
      '${goal['name']}: weitere Optionen',
    ),
    itemBuilder: (_) => [
      PopupMenuItem(value: 'edit', child: Text(t('Düzenle'))),
      for (final g in groups)
        PopupMenuItem(
          value: 'share:${g['id']}',
          child: Text(
            shared.contains('${g['id']}')
                ? tx(
                    '${g['name']} · paylaşımı kapat',
                    '${g['name']} · stop sharing',
                    '${g['name']} · Teilen beenden',
                  )
                : tx(
                    '${g['name']} ile paylaş (ad ve yüzde)',
                    'Share with ${g['name']} (name and percentage)',
                    'Mit ${g['name']} teilen (Name und Prozent)',
                  ),
          ),
        ),
      PopupMenuItem(
        value: 'delete',
        child: Text(t('Sil'), style: TextStyle(color: context.expense)),
      ),
    ],
    onSelected: (action) async {
      if (action == 'edit') return _edit(context, ref, goal);
      if (action == 'delete') {
        if (!await confirmDelete(context, '${goal['name']}') ||
            !context.mounted) {
          return;
        }
        return runAction(
          context,
          ref,
          _path,
          (api) => api.delete('$_path/${goal['id']}'),
        );
      }
      final group = action.substring('share:'.length);
      final sharing = !shared.contains(group);
      final messenger = ScaffoldMessenger.of(context);
      var saved = false;
      await runAction(context, ref, _path, (api) async {
        await api.put('$_path/${goal['id']}/share', {
          'familyGroupId': group,
          'shared': sharing,
        });
        saved = true;
      });
      ref.invalidate(pageProvider('family/$group/shopping'));
      if (saved) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              sharing
                  ? tx(
                      'Paylaşıldı. Üyeler Aile Grubu sayfasında hedefin adını ve yüzdesini görür; tutarları görmez.',
                      'Shared. Members see the goal’s name and percentage on the Family Group page, not the amounts.',
                      'Geteilt. Mitglieder sehen auf der Seite der Familiengruppe Name und Prozent, nicht die Beträge.',
                    )
                  : tx(
                      'Paylaşım kapatıldı.',
                      'Sharing stopped.',
                      'Teilen beendet.',
                    ),
            ),
          ),
        );
      }
    },
  );
}

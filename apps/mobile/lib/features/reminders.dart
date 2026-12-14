import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import 'brand_badge.dart';
import 'common.dart';
import 'plan_widgets.dart';
import 'data.dart';
import '../core/i18n.dart';

const remindersPath = 'recurring/reminders';

/// When the payment is due, in words.
String dueText(String date, DateTime today) {
  final due = DateTime.parse(date);
  final days = DateTime(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (days < 0) {
    return tx(
      '${-days} gün gecikti',
      '${-days} days overdue',
      '${-days} Tage überfällig',
    );
  }
  if (days == 0) return t('bugün');
  if (days == 1) return t('yarın');
  return tx('$days gün sonra', 'in $days days', 'in $days Tagen');
}

/// Whether to ask "paid or not this time?" yet: only from the payment date
/// on, because nothing has been charged before it.
bool canSettleNow(String date, DateTime today) =>
    !DateTime.parse(
      date,
    ).isAfter(DateTime(today.year, today.month, today.day));

/// Recurring payments with an open reminder, like the web's reminder window.
/// Before the payment date a card only says that it is coming; from that date
/// on it asks "paid" or "not this time", and each answer needs a second,
/// summarized confirmation.
class DueReminders extends ConsumerWidget {
  const DueReminders({super.key});

  Future<void> _settle(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> item,
    bool paid,
  ) async {
    final income = item['type'] == 'income';
    final amount = money(
      num.tryParse('${item['amount']}') ?? 0,
      '${item['currency'] ?? 'TRY'}',
    );
    final date = DateFormat(
      'd MMMM',
      I18n.locale,
    ).format(DateTime.parse('${item['nextDate']}'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          paid
              ? (income
                    ? tx(
                        'Gelir kaydedilsin mi?',
                        'Record this income?',
                        'Diese Einnahme erfassen?',
                      )
                    : t('Ödendi olarak kaydedilsin mi?'))
              : t('Bu dönem atlansın mı?'),
        ),
        content: Text(
          paid
              ? tx(
                  '“${item['title']}” · $amount · $date. ${income ? 'Gelir' : 'Gider'} olarak işlemlerine eklenecek.',
                  '“${item['title']}” · $amount · $date. It will be added to your transactions as ${income ? 'income' : 'an expense'}.',
                  '„${item['title']}“ · $amount · $date. Sie wird als ${income ? 'Einnahme' : 'Ausgabe'} zu deinen Transaktionen hinzugefügt.',
                )
              : tx(
                  '“${item['title']}” · $amount · $date. Bu dönem için işlem eklenmeyecek; sonraki ödeme yine hatırlatılacak.',
                  '“${item['title']}” · $amount · $date. No transaction is added this time; the next payment is reminded as usual.',
                  '„${item['title']}“ · $amount · $date. Diesmal wird keine Transaktion hinzugefügt; an die nächste Zahlung wird wie gewohnt erinnert.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t('Geri dön')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(paid ? t('Evet, kaydet') : t('Evet, atla')),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(apiProvider).post('recurring/${item['id']}/settle', {
        'date': item['nextDate'],
        'paid': paid,
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            paid
                ? tx(
                    '${item['title']} kaydedildi.',
                    '${item['title']} recorded.',
                    '${item['title']} erfasst.',
                  )
                : tx(
                    '${item['title']} bu dönem için atlandı.',
                    '${item['title']} skipped this time.',
                    '${item['title']} diesmal übersprungen.',
                  ),
          ),
        ),
      );
    } catch (e) {
      // 409: already handled elsewhere (for example on the web); just refresh.
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
    ref.invalidate(pageProvider(remindersPath));
    ref.invalidate(dashboardProvider);
    ref.invalidate(transactionsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = rows(
      ref.watch(pageProvider(remindersPath)).value?['reminders'],
    );
    if (items.isEmpty) return const SizedBox.shrink();
    final today = DateTime.now();
    return Column(
      children: [
        for (final item in items)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    spacing: 16,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.soft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: brandFor('${item['title']}') != null
                            ? BrandBadge(
                                brandFor('${item['title']}')!,
                                size: 32,
                              )
                            : Icon(
                                Icons.notifications_active_outlined,
                                size: 29,
                                color: item['type'] == 'income'
                                    ? context.income
                                    : context.accent,
                              ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['type'] == 'income'
                                  ? tx(
                                      'Gelir hatırlatması',
                                      'Income reminder',
                                      'Einnahmenerinnerung',
                                    )
                                  : tx(
                                      'Ödeme hatırlatması',
                                      'Payment reminder',
                                      'Zahlungserinnerung',
                                    ),
                              style: TextStyle(
                                color: context.muted,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${item['title']}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: context.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: context.page,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Text(
                          '${item['type'] == 'income' ? '+' : '−'}${money(num.tryParse('${item['amount']}') ?? 0, '${item['currency'] ?? 'TRY'}')}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: item['type'] == 'income'
                                ? context.income
                                : context.ink,
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              shortDate('${item['nextDate']}'),
                              style: TextStyle(color: context.muted),
                            ),
                            PlanBadge(
                              dueText('${item['nextDate']}', today),
                              color:
                                  '${item['nextDate']}'.compareTo(
                                        isoDate(today),
                                      ) <
                                      0
                                  ? context.expense
                                  : PlanBadge.soon(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!canSettleNow('${item['nextDate']}', today))
                    Text(
                      item['type'] == 'income'
                          ? tx(
                              'Geleceği gün hesabına geçip geçmediğini sana soracağız.',
                              'On its date we will ask whether it arrived.',
                              'An ihrem Datum fragen wir, ob sie eingegangen ist.',
                            )
                          : tx(
                              'Ödeme günü geldiğinde ödenip ödenmediğini sana soracağız.',
                              'On the payment date we will ask whether it was paid.',
                              'Am Zahlungstag fragen wir, ob sie bezahlt wurde.',
                            ),
                      style: TextStyle(color: context.muted),
                    )
                  else ...[
                    // Stacked and full width: the theme makes filled buttons as
                    // wide as they can be, which a Row cannot lay out.
                    FilledButton.icon(
                      onPressed: () => _settle(context, ref, item, true),
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        item['type'] == 'income' ? t('Geldi') : t('Ödedim'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: context.line),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _settle(context, ref, item, false),
                      child: Text(
                        item['type'] == 'income'
                            ? t('Bu sefer gelmedi')
                            : t('Bu sefer ödemedim'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

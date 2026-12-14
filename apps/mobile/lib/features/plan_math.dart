/// Pure rules for recurring items and savings goals, the same as the web's
/// `lib/finance/recurring.ts` and `lib/finance/goal-math.ts`.
library;

import 'dart:math';

typedef Item = Map<String, dynamic>;

num asNum(Object? value) => num.tryParse('${value ?? ''}') ?? 0;

/// Whole days from [today] to [date] (negative when it has passed), or null
/// without a date.
int? daysLeft(Object? date, DateTime today) {
  final due = DateTime.tryParse('${date ?? ''}');
  if (due == null) return null;
  return DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
}

/// Items added as a subscription, and any expense filed under Subscriptions.
bool isSubscriptionItem(Item item) =>
    item['kind'] == 'subscription' ||
    (item['type'] == 'expense' && item['categoryName'] == 'Subscriptions');

/// Monthly totals of the active items and the expense that comes up first.
({num expense, num income, int expenseCount, int incomeCount, Item? next})
summarizeRecurring(List<Item> items) {
  final active = items.where((i) => i['active'] == true);
  final expenses = active.where((i) => i['type'] == 'expense').toList()
    ..sort((a, b) => '${a['nextDate']}'.compareTo('${b['nextDate']}'));
  final incomes = active.where((i) => i['type'] == 'income').toList();
  num total(List<Item> list) =>
      list.fold<num>(0, (sum, i) => sum + asNum(i['monthlyAmount']));
  return (
    expense: total(expenses),
    income: total(incomes),
    expenseCount: expenses.length,
    incomeCount: incomes.length,
    next: expenses.firstOrNull,
  );
}

num goalRemaining(Item goal) =>
    max(0, asNum(goal['target_amount']) - asNum(goal['current_amount']));

/// What to put aside each month to make the deadline (months rounded up), or
/// null without a deadline ahead or with nothing left.
num? monthlyNeeded(Item goal, DateTime today) {
  final days = daysLeft(goal['deadline'], today);
  final remaining = goalRemaining(goal);
  if (days == null || days < 0 || remaining == 0) return null;
  return remaining / max(1, (days / (365.25 / 12)).ceil());
}

/// Nearest deadline first, then goals without one, then completed goals.
List<Item> sortGoals(List<Item> goals) {
  int rank(Item g) => goalRemaining(g) == 0
      ? 2
      : g['deadline'] != null
      ? 0
      : 1;
  return [...goals]..sort((a, b) {
    final byRank = rank(a).compareTo(rank(b));
    return byRank != 0
        ? byRank
        : '${a['deadline'] ?? ''}'.compareTo('${b['deadline'] ?? ''}');
  });
}

({num saved, num remaining, num monthly}) summarizeGoals(
  List<Item> goals,
  DateTime today,
) => (
  saved: goals.fold<num>(0, (sum, g) => sum + asNum(g['current_amount'])),
  remaining: goals.fold<num>(0, (sum, g) => sum + goalRemaining(g)),
  monthly: goals.fold<num>(0, (sum, g) => sum + (monthlyNeeded(g, today) ?? 0)),
);

/// The n-th payment date of a schedule (0 is the start date), always counted
/// from the start date, like the web's `occurrenceAt`.
String occurrenceAt(String start, String frequency, int index, [int interval = 1]) {
  final s = DateTime.parse(start);
  final n = index * interval;
  String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  if (frequency == 'weekly') {
    return iso(DateTime.utc(s.year, s.month, s.day + 7 * n));
  }
  final year = frequency == 'monthly' ? s.year + (s.month - 1 + n) ~/ 12 : s.year + n;
  final month = frequency == 'monthly' ? (s.month - 1 + n) % 12 + 1 : s.month;
  final lastDay = DateTime.utc(year, month + 1, 0).day;
  return iso(DateTime.utc(year, month, min(s.day, lastDay)));
}

/// Payment dates from [start] up to yesterday (and not past [end]), the
/// newest 36, like the web's `pastOccurrences`. Empty when it starts today
/// or later.
List<String> pastOccurrences(
  String start,
  String frequency,
  DateTime today, {
  int interval = 1,
  String end = '',
}) {
  if (DateTime.tryParse(start) == null) return const [];
  final y = DateTime.utc(today.year, today.month, today.day - 1);
  var upTo =
      '${y.year.toString().padLeft(4, '0')}-${y.month.toString().padLeft(2, '0')}-${y.day.toString().padLeft(2, '0')}';
  if (start.compareTo(upTo) > 0) return const [];
  if (end.isNotEmpty && end.compareTo(upTo) < 0) upTo = end;
  final dates = <String>[];
  for (var n = 0; n < 20000; n++) {
    final date = occurrenceAt(start, frequency, n, max(interval, 1));
    if (date.compareTo(upTo) > 0) break;
    dates.add(date);
  }
  return dates.length > 36 ? dates.sublist(dates.length - 36) : dates;
}

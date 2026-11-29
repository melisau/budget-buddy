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

import 'package:flutter/material.dart';

import 'theme.dart';
import 'i18n.dart';

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(32),
    children: [
      const SizedBox(height: 100),
      Icon(Icons.cloud_off_rounded, size: 48, color: context.muted),
      const SizedBox(height: 16),
      Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.ink, fontSize: 16),
      ),
      const SizedBox(height: 20),
      FilledButton(onPressed: onRetry, child: Text(t('Tekrar dene'))),
    ],
  );
}

class LoadingList extends StatelessWidget {
  const LoadingList({super.key});

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: const EdgeInsets.all(16),
    physics: const NeverScrollableScrollPhysics(),
    itemCount: 6,
    separatorBuilder: (_, _) => const SizedBox(height: 12),
    itemBuilder: (context, _) => Container(
      height: 78,
      decoration: BoxDecoration(
        color: context.soft,
        borderRadius: BorderRadius.circular(16),
      ),
    ),
  );
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.isIncome,
    this.currency = 'TRY',
    this.onTap,
  });

  final String title;
  final String subtitle;
  final String currency;
  final num amount;
  final bool isIncome;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = isIncome ? context.income : context.accent;
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: .12),
        child: Icon(
          isIncome ? Icons.south_west_rounded : Icons.north_east_rounded,
          color: color,
          size: 20,
        ),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w700, color: context.ink),
      ),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        '${isIncome ? '+' : '−'}${money(amount, currency)}',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: isIncome ? context.income : context.expense,
        ),
      ),
    );
  }
}

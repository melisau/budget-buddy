import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../core/i18n.dart';

/// Every page that has no tab, grouped like the More list on the web
/// (app-navigation.tsx).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  static List<(String, List<(String, String, IconData)>)> get _groups => [
    (
      tx('Para', 'Money', 'Geld'),
      [
        ('accounts', t('Hesaplar'), Icons.account_balance_outlined),
        ('recurring', t('Düzenli Ödemeler'), Icons.event_repeat_outlined),
        ('category-rules', t('Kategori Kuralları'), Icons.rule),
      ],
    ),
    (
      tx('Plan', 'Planning', 'Planung'),
      [
        ('budgets', t('Bütçeler'), Icons.pie_chart_outline),
        ('goals', t('Hedefler'), Icons.track_changes),
        ('allowance', t('Gelir Planı'), Icons.wallet_outlined),
        ('analytics', t('Analiz'), Icons.insights),
      ],
    ),
    (
      t('Aile'),
      [
        ('family', t('Aile Grubu'), Icons.groups_outlined),
        ('wishlists', t('Dilek Listeleri'), Icons.card_giftcard_outlined),
      ],
    ),
    (
      tx('Uygulama', 'App', 'App'),
      [
        ('notifications', t('Bildirimler'), Icons.notifications_outlined),
        ('settings', t('Ayarlar'), Icons.settings_outlined),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('Diğer'))),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        for (final (title, items) in _groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  color: context.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (i, (route, label, icon)) in items.indexed) ...[
                  if (i > 0) Divider(height: 1, color: context.line),
                  ListTile(
                    leading: Icon(icon, color: context.accent),
                    title: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.ink,
                      ),
                    ),
                    trailing: Icon(Icons.chevron_right, color: context.muted),
                    onTap: () => context.go('/more/$route'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

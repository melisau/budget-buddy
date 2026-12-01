import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme.dart';
import '../core/i18n.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  static List<(String, String, IconData)> get _items => [
    ('notifications', t('Bildirimler'), Icons.notifications_outlined),
    ('family', t('Aile Grubu'), Icons.groups_outlined),
    ('wishlists', t('Dilek Listeleri'), Icons.card_giftcard_outlined),
    ('recurring', t('Düzenli Ödemeler'), Icons.repeat),
    ('budgets', t('Bütçeler'), Icons.savings_outlined),
    ('allowance', t('Gelir Planı'), Icons.wallet_outlined),
    ('category-rules', t('Kategori Kuralları'), Icons.rule),
    ('accounts', t('Hesaplar'), Icons.account_balance_outlined),
    ('goals', t('Hedefler'), Icons.track_changes),
    ('analytics', t('Analiz'), Icons.insights),
    ('settings', t('Ayarlar'), Icons.settings_outlined),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('Diğer'))),
    body: ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final (route, label, icon) = _items[i];
        return Card(
          child: ListTile(
            leading: Icon(icon, color: context.accent),
            title: Text(
              label,
              style: TextStyle(fontWeight: FontWeight.w700, color: context.ink),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.go('/more/$route'),
          ),
        );
      },
    ),
  );
}

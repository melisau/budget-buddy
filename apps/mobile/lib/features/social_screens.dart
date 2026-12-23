import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/links.dart';
import '../core/theme.dart';
import 'common.dart';
import 'data.dart';
import 'family_shared.dart';
import 'plan_math.dart';
import 'plan_widgets.dart';
import '../core/i18n.dart';

const _invitationsPath = 'family/invitations';
Map<String, String> get _inviteRoles => {
  'member': t('Üye'),
  'viewer': t('İzleyici'),
};

bool isInviteEmail(String value) =>
    RegExp(r'^\S+@\S+\.\S+$').hasMatch(value.trim());

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t('Vazgeç')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action, style: TextStyle(color: context.expense)),
          ),
        ],
      ),
    ) ??
    false;

Map<String, String> get _occasions => {
  'birthday': t('Doğum günü'),
  'housewarming': t('Ev hediyesi'),
  'new_year': t('Yeni yıl'),
  'other': t('Diğer'),
};

class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key});
  static const _path = 'family';

  @override
  Widget build(BuildContext context) => ApiPage(
    title: t('Aile Grubu'),
    path: _path,
    refreshAlso: [_invitationsPath],
    addFor: (context, ref, d) {
      final groups = rows(d['groups']);
      if (groups.isEmpty) {
        return (
          label: t('Grup oluştur'),
          onPressed: () => _create(context, ref),
        );
      }
      final writable = groups.where((g) => g['role'] != 'viewer').toList();
      if (writable.isEmpty) return null;
      return (
        label: t('Ürün ekle'),
        onPressed: () => _addItem(context, ref, writable),
      );
    },
    builder: (context, ref, d) {
      final groups = rows(d['groups']);
      if (groups.isEmpty) {
        return [_Invitations(), EmptyNote(t('Henüz aile grubun yok.'))];
      }
      return [
        const _Invitations(),
        for (final g in groups) ...[
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.groups_outlined),
                  ),
                  title: Text(
                    '${g['name']}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  subtitle: Text(
                    tx(
                      '${rows(g['members']).length} üye',
                      '${rows(g['members']).length} members',
                      '${rows(g['members']).length} Mitglieder',
                    ),
                  ),
                ),
                for (final m in rows(g['members']))
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.person_outline),
                    title: Text('${m['name'] ?? m['email'] ?? t('Üye')}'),
                    subtitle: Text(_memberState(m)),
                    trailing: g['role'] == 'owner' && m['role'] != 'owner'
                        ? _memberMenu(context, ref, '${g['id']}', m)
                        : null,
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Wrap(
                    spacing: 4,
                    children: [
                      if (g['role'] == 'owner')
                        TextButton.icon(
                          onPressed: () => _invite(context, ref, '${g['id']}'),
                          icon: const Icon(Icons.person_add_alt_1_outlined),
                          label: Text(t('Üye davet et')),
                        ),
                      TextButton.icon(
                        onPressed: () => _manage(context, ref, g),
                        icon: const Icon(Icons.settings_outlined),
                        label: Text(_manageLabel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Gap(),
          _Shopping(groupId: '${g['id']}', canEdit: g['role'] != 'viewer'),
          Gap(),
          FamilyShared(group: g),
          SizedBox(height: 16),
        ],
      ];
    },
  );

  static String get _manageLabel =>
      tx('Grubu yönet', 'Manage group', 'Gruppe verwalten');

  static Future<void> _create(BuildContext context, WidgetRef ref) =>
      showFormSheet(
        context,
        title: t('Aile grubu oluştur'),
        fields: [FieldSpec('name', t('Grup adı'))],
        onSubmit: (v) async {
          await ref.read(apiProvider).post(_path, {...v, 'currency': 'TRY'});
          ref.invalidate(pageProvider(_path));
        },
      );

  /// Adds to the shared shopping list; asks which one when there are several.
  static Future<void> _addItem(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, dynamic>> groups,
  ) => showFormSheet(
    context,
    title: t('Ürün ekle'),
    fields: [
      if (groups.length > 1)
        FieldSpec(
          'group',
          tx('Grup', 'Group', 'Gruppe'),
          kind: FieldKind.choice,
          initial: '${groups.first['id']}',
          options: (_) => {for (final g in groups) '${g['id']}': '${g['name']}'},
        ),
      FieldSpec('name', t('Ürün')),
      FieldSpec('quantity', t('Miktar'), required: false),
    ],
    onSubmit: (v) async {
      final path = 'family/${v['group'] ?? groups.first['id']}/shopping';
      await ref.read(apiProvider).post(path, {
        'name': v['name'],
        'quantity': v['quantity'] ?? '',
      });
      ref.invalidate(pageProvider(path));
    },
  );

  /// The rare group actions, away from the everyday ones.
  static Future<void> _manage(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> g,
  ) async {
    final owner = g['role'] == 'owner';
    final danger = context.expense;
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) {
        Widget tile(
          IconData icon,
          String label,
          VoidCallback action, {
          Color? color,
        }) => ListTile(
          leading: Icon(icon, color: color),
          title: Text(label, style: TextStyle(color: color)),
          onTap: () => Navigator.pop(sheet, action),
        );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(
                    _manageLabel,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  subtitle: Text('${g['name']}'),
                ),
                if (owner && transferCandidates(g).isNotEmpty)
                  tile(
                    Icons.swap_horiz,
                    t('Yöneticiliği devret'),
                    () => _transfer(context, ref, g),
                  ),
                tile(
                  Icons.group_add_outlined,
                  t('Grup oluştur'),
                  () => _create(context, ref),
                ),
                if (owner)
                  tile(
                    Icons.delete_outline,
                    t('Grubu sil'),
                    () => _deleteGroup(context, ref, g),
                    color: danger,
                  )
                else
                  tile(
                    Icons.logout,
                    t('Gruptan ayrıl'),
                    () => _leave(context, ref, g),
                    color: danger,
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (context.mounted) action?.call();
  }

  static String _memberState(Map<String, dynamic> m) {
    final role =
        {
          'owner': t('Yönetici'),
          'member': t('Üye'),
          'viewer': t('İzleyici'),
        }[m['role']] ??
        '${m['role']}';
    return m['invitationStatus'] == 'pending'
        ? tx(
            '$role · davet bekliyor',
            '$role · invitation pending',
            '$role · Einladung ausstehend',
          )
        : role;
  }

  static void _invite(BuildContext context, WidgetRef ref, String groupId) {
    final messenger = ScaffoldMessenger.of(context);
    showFormSheet(
      context,
      title: t('Üye davet et'),
      fields: [
        const FieldSpec('email', 'E-posta'),
        FieldSpec(
          'role',
          t('Yetki'),
          kind: FieldKind.choice,
          initial: 'member',
          options: (_) => _inviteRoles,
        ),
      ],
      onSubmit: (v) async {
        final email = '${v['email']}'.trim().toLowerCase();
        if (!isInviteEmail(email)) {
          throw ApiException(t('Geçerli bir e-posta girin.'));
        }
        final Map<String, dynamic> result;
        try {
          result = await ref.read(apiProvider).post(_invitationsPath, {
            'familyGroupId': groupId,
            'email': email,
            'role': v['role'],
          });
        } on ApiException catch (e) {
          if (e.status == 403) {
            throw ApiException(t('Bu e-posta zaten davetli veya grupta.'));
          }
          rethrow;
        }
        ref.invalidate(pageProvider(_path));
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              result['emailed'] == true
                  ? t('Davet e-postası gönderildi.')
                  : t(
                      'Davet oluşturuldu. Kişi bu e-postayla giriş yapınca görecek.',
                    ),
            ),
          ),
        );
      },
    );
  }

  static Widget _memberMenu(
    BuildContext context,
    WidgetRef ref,
    String groupId,
    Map<String, dynamic> m,
  ) {
    final path = 'family/$groupId/members/${m['id']}';
    final pending = m['invitationStatus'] == 'pending';
    final name = '${m['name'] ?? m['email'] ?? t('Üye')}';
    return PopupMenuButton<String>(
      tooltip: t('Üye seçenekleri'),
      onSelected: (choice) async {
        if (choice != 'remove') {
          await runAction(
            context,
            ref,
            _path,
            (api) => api.patch(path, {'role': choice}),
          );
          return;
        }
        final confirmed = await _confirm(
          context,
          title: pending
              ? t('Davet iptal edilsin mi?')
              : t('Üye çıkarılsın mı?'),
          message: pending
              ? tx(
                  '$name için gönderilen davet iptal edilecek.',
                  'The invitation sent to $name will be cancelled.',
                  'Die Einladung an $name wird zurückgezogen.',
                )
              : tx(
                  '$name aile grubundan çıkarılacak.',
                  '$name will be removed from the family group.',
                  '$name wird aus der Familiengruppe entfernt.',
                ),
          action: pending ? t('İptal et') : t('Çıkar'),
        );
        if (confirmed && context.mounted) {
          await runAction(context, ref, _path, (api) => api.delete(path));
        }
      },
      itemBuilder: (_) => [
        for (final role in _inviteRoles.entries)
          if (role.key != m['role'])
            PopupMenuItem(value: role.key, child: Text('${role.value} yap')),
        PopupMenuItem(
          value: 'remove',
          child: Text(
            pending ? t('Daveti iptal et') : t('Gruptan çıkar'),
            style: TextStyle(color: context.expense),
          ),
        ),
      ],
    );
  }

  /// Accepted members other than the owner, who can take over the group.
  static List<Map<String, dynamic>> transferCandidates(
    Map<String, dynamic> g,
  ) => rows(g['members'])
      .where(
        (m) =>
            m['role'] != 'owner' &&
            m['invitationStatus'] == 'accepted' &&
            m['userId'] != null,
      )
      .toList();

  static void _transfer(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> g,
  ) {
    final candidates = transferCandidates(g);
    showFormSheet(
      context,
      title: t('Yöneticiliği devret'),
      fields: [
        FieldSpec(
          'userId',
          t('Yeni yönetici'),
          kind: FieldKind.choice,
          options: (_) => {
            for (final m in candidates)
              '${m['userId']}': '${m['name'] ?? m['email'] ?? t('Üye')}',
          },
        ),
      ],
      onSubmit: (v) async {
        final name = candidates.firstWhere(
          (m) => '${m['userId']}' == v['userId'],
        )['name'];
        final confirmed = await _confirm(
          context,
          title: t('Yöneticilik devredilsin mi?'),
          message: tx(
            '${name ?? 'Seçilen üye'} grubun yöneticisi olacak; sen üye olarak kalırsın. Bunu yalnızca yeni yönetici geri alabilir.',
            '${name ?? 'The chosen member'} will own the group; you stay a member. Only the new owner can undo this.',
            '${name ?? 'Das gewählte Mitglied'} wird Verwalter der Gruppe; du bleibst Mitglied. Nur der neue Verwalter kann das rückgängig machen.',
          ),
          action: t('Devret'),
        );
        if (!confirmed) return;
        await ref.read(apiProvider).patch('family/${g['id']}', {
          'transferOwnershipTo': v['userId'],
        });
        ref.invalidate(pageProvider(_path));
      },
    );
  }

  static Future<void> _deleteGroup(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> g,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteGroupDialog(name: '${g['name']}'),
    );
    if (confirmed == true && context.mounted) {
      await runAction(
        context,
        ref,
        _path,
        (api) => api.delete('family/${g['id']}'),
      );
    }
  }

  static Future<void> _leave(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> g,
  ) async {
    final confirmed = await _confirm(
      context,
      title: t('Gruptan ayrılınsın mı?'),
      message: tx(
        '"${g['name']}" grubuna erişimin sona erecek.',
        'You will lose access to "${g['name']}".',
        'Du verlierst den Zugriff auf „${g['name']}“.',
      ),
      action: t('Ayrıl'),
    );
    if (confirmed && context.mounted) {
      await runAction(
        context,
        ref,
        _path,
        (api) => api.post('family/${g['id']}/leave', const {}),
      );
    }
  }
}

class _Invitations extends ConsumerWidget {
  const _Invitations();

  Future<void> _respond(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> invite,
    bool accept,
  ) async {
    if (!accept) {
      final confirmed = await _confirm(
        context,
        title: t('Davet reddedilsin mi?'),
        message: tx(
          '"${invite['groupName']}" grubuna katılmayacaksın.',
          'You will not join "${invite['groupName']}".',
          'Du trittst „${invite['groupName']}“ nicht bei.',
        ),
        action: t('Reddet'),
      );
      if (!confirmed || !context.mounted) return;
    }
    await runAction(
      context,
      ref,
      _invitationsPath,
      (api) => api.post('$_invitationsPath/${invite['id']}/respond', {
        'accept': accept,
      }),
    );
    ref.invalidate(pageProvider(FamilyScreen._path));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(pageProvider(_invitationsPath));
    return data.when(
      skipLoadingOnRefresh: true,
      loading: () => const SizedBox.shrink(),
      error: (e, _) => Card(
        child: TextButton(
          onPressed: () => ref.invalidate(pageProvider(_invitationsPath)),
          child: Text(t('Davetler yüklenemedi · Tekrar dene')),
        ),
      ),
      data: (d) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final invite in rows(d['invitations']))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${invite['groupName']}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: context.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${t('Aile grubu daveti')} · ${_inviteRoles[invite['role']] ?? invite['role']}',
                        style: TextStyle(color: context.muted),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  _respond(context, ref, invite, false),
                              child: Text(t('Reddet')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () =>
                                  _respond(context, ref, invite, true),
                              child: Text(t('Kabul et')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Shopping extends ConsumerWidget {
  const _Shopping({required this.groupId, required this.canEdit});

  final String groupId;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = 'family/$groupId/shopping';
    final data = ref.watch(pageProvider(path));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(
              t('Ortak alışveriş listesi'),
              style: TextStyle(fontWeight: FontWeight.w800, color: context.ink),
            ),
            trailing: canEdit
                ? IconButton(
                    tooltip: t('Ürün ekle'),
                    icon: Icon(Icons.add_circle_outline, color: context.accent),
                    onPressed: () => FamilyScreen._addItem(context, ref, [
                      {'id': groupId},
                    ]),
                  )
                : null,
          ),
          ...data.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (e, _) => [
              Padding(
                padding: EdgeInsets.all(16),
                child: TextButton(
                  onPressed: () => ref.invalidate(pageProvider(path)),
                  child: Text('$e · ${t('Tekrar dene')}'),
                ),
              ),
            ],
            data: (d) {
              final items = rows(d['items']);
              if (items.isEmpty) {
                return [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 20),
                    child: Text(
                      t('Liste boş.'),
                      style: TextStyle(color: context.muted),
                    ),
                  ),
                ];
              }
              return [
                for (final i in items)
                  CheckboxListTile(
                    value: i['checked_at'] != null,
                    title: Text(
                      '${i['name']}',
                      style: TextStyle(
                        decoration: i['checked_at'] != null
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: '${i['quantity'] ?? ''}'.isEmpty
                        ? null
                        : Text('${i['quantity']}'),
                    onChanged: canEdit
                        ? (v) => runAction(
                            context,
                            ref,
                            path,
                            (api) => api.patch(path, {
                              'itemId': i['id'],
                              'checked': v == true,
                            }),
                          )
                        : null,
                  ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

Map<String, String> get _onOff => {'true': t('Açık'), 'false': t('Kapalı')};

String wishlistShareUrl(String token) => '${AppConfig.apiUrl}/w/$token';

const wishlistColors = {
  'blue': Color(0xFF4258D5),
  'green': Color(0xFF249779),
  'yellow': Color(0xFFD9A400),
  'orange': Color(0xFFE0742F),
  'pink': Color(0xFFD4538A),
  'purple': Color(0xFF7A5BE0),
};

const _occasionColors = {
  'birthday': Color(0xFFD4538A),
  'housewarming': Color(0xFF249779),
  'new_year': Color(0xFF4258D5),
  'other': Color(0xFF7A5BE0),
};

const _occasionIcons = {
  'birthday': Icons.cake_outlined,
  'housewarming': Icons.home_outlined,
  'new_year': Icons.ac_unit,
  'other': Icons.card_giftcard,
};

/// Nearest occasion first, then lists without a date; past ones apart, latest first.
({List<Map<String, dynamic>> current, List<Map<String, dynamic>> past})
splitWishlists(List<Map<String, dynamic>> lists, DateTime today) {
  bool isPast(Map<String, dynamic> l) =>
      (daysLeft(l['eventDate'], today) ?? 0) < 0;
  String key(Map<String, dynamic> l) => '${l['eventDate'] ?? '9999'}';
  return (
    current: lists.where((l) => !isPast(l)).toList()
      ..sort((a, b) => key(a).compareTo(key(b))),
    past: lists.where(isPast).toList()
      ..sort((a, b) => key(b).compareTo(key(a))),
  );
}

String wishlistColorName(String name) => switch (name) {
  'blue' => tx('Mavi', 'Blue', 'Blau'),
  'green' => tx('Yeşil', 'Green', 'Grün'),
  'yellow' => tx('Sarı', 'Yellow', 'Gelb'),
  'orange' => tx('Turuncu', 'Orange', 'Orange'),
  'pink' => tx('Pembe', 'Pink', 'Rosa'),
  'purple' => tx('Mor', 'Purple', 'Lila'),
  _ => tx('Renksiz', 'No color', 'Keine Farbe'),
};

/// The list's color over the card surface, readable in light and dark.
Color wishlistTint(BuildContext context, String name, double strength) {
  final color = wishlistColors[name];
  return color == null
      ? context.surface
      : Color.alphaBlend(color.withValues(alpha: strength), context.surface);
}

class WishlistsScreen extends ConsumerWidget {
  const WishlistsScreen({super.key});
  static const _path = 'wishlists';
  static const _familyPath = 'family';

  Map<String, String> _groups(WidgetRef ref) => {
    for (final g in rows(ref.watch(pageProvider(_familyPath)).value?['groups']))
      '${g['id']}': '${g['name']}',
  };

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    Map<String, String> groups = {};
    try {
      final family = await ref.read(pageProvider(_familyPath).future);
      groups = {
        for (final g in rows(family['groups'])) '${g['id']}': '${g['name']}',
      };
    } catch (_) {
      // Without the groups the list can still be created as personal.
    }
    if (!context.mounted) return;
    await showFormSheet(
      context,
      title: t('Yeni liste'),
      fields: [
        FieldSpec('title', t('Liste adı')),
        FieldSpec(
          'occasion',
          t('Vesile'),
          kind: FieldKind.choice,
          options: (_) => _occasions,
          initial: 'birthday',
        ),
        FieldSpec(
          'eventDate',
          t('Tarih'),
          kind: FieldKind.date,
          required: false,
        ),
        FieldSpec(
          'visibility',
          t('Kimler görsün'),
          kind: FieldKind.choice,
          options: (_) => {'': t('Yalnızca ben'), ...groups},
          initial: '',
        ),
        FieldSpec(
          'surprise',
          t('Sürpriz modu'),
          kind: FieldKind.choice,
          options: (_) => _onOff,
          initial: 'true',
        ),
      ],
      onSubmit: (v) async {
        final visibility = '${v['visibility'] ?? ''}';
        await ref.read(apiProvider).post(_path, {
          'title': v['title'],
          'occasion': v['occasion'],
          'eventDate': v['eventDate'],
          'familyGroupId': visibility.isEmpty ? null : visibility,
          'surprise': v['surprise'] != 'false',
        });
        ref.invalidate(pageProvider(_path));
      },
    );
  }

  Future<void> _editList(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> list,
  ) => showFormSheet(
    context,
    title: tx('Listeyi düzenle', 'Edit list', 'Liste bearbeiten'),
    fields: [
      FieldSpec('title', t('Liste adı'), initial: list['title']),
      FieldSpec(
        'occasion',
        t('Vesile'),
        kind: FieldKind.choice,
        options: (_) => _occasions,
        initial: list['occasion'],
      ),
      FieldSpec(
        'eventDate',
        t('Tarih'),
        kind: FieldKind.date,
        required: false,
        initial: list['eventDate'],
      ),
    ],
    onSubmit: (v) async {
      await ref.read(apiProvider).patch('wishlists/${list['id']}', {
        'action': 'edit',
        ...v,
        'eventDate': v['eventDate'] ?? '',
      });
      ref.invalidate(pageProvider(_path));
    },
  );

  Future<void> _share(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> list,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await ref
          .read(apiProvider)
          .post('wishlists/${list['id']}/share', {});
      ref.invalidate(pageProvider(_path));
      if (context.mounted) await _showLink(context, '${result['shareToken']}');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _showLink(BuildContext context, String token) {
    final url = wishlistShareUrl(token);
    return showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('Paylaşım bağlantısı')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t(
                'Bağlantıyı alan herkes dilekleri görür. Kimin ne aldığını göremez.',
              ),
              style: TextStyle(color: context.muted),
            ),
            SizedBox(height: 12),
            SelectableText(url),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: _cardButton(dialog).copyWith(
                minimumSize: const WidgetStatePropertyAll(Size.fromHeight(46)),
              ),
              onPressed: () => openLink(context, whatsAppLink(url)),
              icon: const Icon(Icons.chat_outlined, size: 19),
              label: Text(
                tx(
                  'WhatsApp’ta paylaş',
                  'Share on WhatsApp',
                  'Auf WhatsApp teilen',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(t('Kapat')),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (dialog.mounted) Navigator.pop(dialog);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(t('Bağlantı kopyalandı.'))),
                );
              }
            },
            icon: Icon(Icons.copy, size: 18),
            label: Text(t('Kopyala')),
          ),
        ],
      ),
    );
  }

  void _addWish(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> list, [
    Map<String, dynamic>? wish,
  ]) => showFormSheet(
    context,
    title: wish == null
        ? t('Dilek ekle')
        : tx('Dileği düzenle', 'Edit wish', 'Wunsch bearbeiten'),
    fields: [
      FieldSpec('name', t('Dilek'), initial: wish?['name']),
      FieldSpec('note', t('Not'), required: false, initial: wish?['note']),
      FieldSpec(
        'productUrl',
        t('Ürün bağlantısı (https://…)'),
        required: false,
        initial: wish?['productUrl'],
      ),
      FieldSpec(
        'price',
        tx('Yaklaşık fiyat', 'Approximate price', 'Ungefährer Preis'),
        kind: FieldKind.amount,
        required: false,
        initial: wish?['price'],
      ),
      FieldSpec(
        'priority',
        tx(
          'Ne kadar istiyorsun?',
          'How much do you want it?',
          'Wie sehr wünschst du es dir?',
        ),
        kind: FieldKind.choice,
        options: (_) => {
          'false': tx('Olsa güzel olur', 'Nice to have', 'Wäre schön'),
          'true': tx('Çok istiyorum', 'Most wanted', 'Am liebsten'),
        },
        initial: '${wish?['priority'] == true}',
      ),
    ],
    onSubmit: (v) async {
      await ref.read(apiProvider).patch('wishlists/${list['id']}', {
        'action': wish == null ? 'add' : 'editItem',
        if (wish != null) 'itemId': wish['id'],
        'name': v['name'],
        'note': v['note'] ?? '',
        'productUrl': v['productUrl'] ?? '',
        'price': v['price'] ?? '',
        'priority': v['priority'] == 'true',
      });
      ref.invalidate(pageProvider(_path));
    },
  );

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> list,
    String action,
  ) async {
    final id = list['id'];
    switch (action) {
      case 'add':
        _addWish(context, ref, list);
      case 'edit':
        await _editList(context, ref, list);
      case 'surprise':
        await runAction(
          context,
          ref,
          _path,
          (api) => api.patch('wishlists/$id', {
            'action': 'settings',
            'surprise': list['surprise'] != true,
          }),
        );
      case 'color':
        final color = await _pickColor(context, '${list['color'] ?? ''}');
        if (color == null || !context.mounted) return;
        await runAction(
          context,
          ref,
          _path,
          (api) => api.patch('wishlists/$id', {
            'action': 'color',
            'color': color.isEmpty ? null : color,
          }),
        );
      case 'share':
        await _share(context, ref, list);
      case 'showLink':
        await _showLink(context, '${list['shareToken']}');
      case 'unshare':
        if (await _confirm(
              context,
              title: t('Bağlantı kaldırılsın mı?'),
              message: t('Bağlantıyı alan kişiler listeyi artık göremez.'),
              action: t('Kaldır'),
            ) &&
            context.mounted) {
          await runAction(
            context,
            ref,
            _path,
            (api) => api.delete('wishlists/$id/share'),
          );
        }
      case 'delete':
        if (await confirmDelete(context, '${list['title']}') &&
            context.mounted) {
          await runAction(
            context,
            ref,
            _path,
            (api) => api.delete('wishlists/$id', {}),
          );
        }
    }
  }

  /// A color name, '' for none, or null when dismissed.
  Future<String?> _pickColor(BuildContext context, String current) =>
      showModalBottomSheet<String>(
        context: context,
        builder: (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [
                Text(
                  tx('Arka plan rengi', 'Background color', 'Hintergrundfarbe'),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: sheet.ink,
                  ),
                ),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final name in ['', ...wishlistColors.keys])
                      Semantics(
                        button: true,
                        selected: name == current,
                        label: wishlistColorName(name),
                        child: InkResponse(
                          onTap: () => Navigator.pop(sheet, name),
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: wishlistTint(sheet, name, .45),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: name == current
                                    ? sheet.accent
                                    : sheet.line,
                                width: name == current ? 3 : 1,
                              ),
                            ),
                            child: name == current
                                ? Icon(Icons.check, color: sheet.ink)
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  Widget _tag(
    BuildContext context,
    IconData icon,
    String text, [
    Color? color,
  ]) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: context.surface,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(icon, size: 13, color: color ?? context.muted),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: color ?? context.muted,
              fontWeight: color == null ? FontWeight.w400 : FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );

  String _countdown(int days) => days < 0
      ? tx('Geçti', 'Past', 'Vorbei')
      : days == 0
      ? tx('Bugün', 'Today', 'Heute')
      : tx(
          '$days gün kaldı',
          days == 1 ? '1 day left' : '$days days left',
          days == 1 ? 'Noch 1 Tag' : 'Noch $days Tage',
        );

  Widget _item(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> l,
    Map<String, dynamic> i,
    Color tint,
  ) {
    final note = '${i['note'] ?? ''}';
    final url = '${i['productUrl'] ?? ''}';
    final link = webLink(url);
    final host = link?.host.replaceFirst(RegExp(r'^www.'), '') ?? '';
    final mine = l['mine'] == true;
    final taken = i['reserved'] == true;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              taken ? Icons.check : Icons.card_giftcard_outlined,
              size: 20,
              color: tint,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  '${i['name']}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: taken ? context.muted : context.ink,
                    decoration: taken ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (note.isNotEmpty)
                  Text(
                    note,
                    style: TextStyle(color: context.muted, fontSize: 13),
                  ),
                if (i['priority'] == true ||
                    i['price'] != null ||
                    host.isNotEmpty ||
                    taken)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (i['priority'] == true)
                        PlanBadge(
                          '★ ${tx('Çok istiyorum', 'Most wanted', 'Am liebsten')}',
                          color: PlanBadge.soon(context),
                        ),
                      if (i['price'] != null)
                        PlanBadge(
                          money(
                            asNum(i['price']),
                            '${i['priceCurrency'] ?? 'TRY'}',
                          ),
                        ),
                      if (taken)
                        PlanBadge(
                          i['reservedByMe'] == true
                              ? tx(
                                  'Sen alıyorsun',
                                  'You are getting this',
                                  'Du besorgst das',
                                )
                              : t('Alınıyor'),
                          color: context.income,
                        ),
                      if (host.isNotEmpty)
                        InkWell(
                          onTap: () => openLink(context, link!),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              Icon(
                                Icons.open_in_new,
                                size: 13,
                                color: context.accent,
                              ),
                              Flexible(
                                child: Text(
                                  host,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: context.accent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (mine)
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: context.muted),
              tooltip: '${i['name']}',
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(t('Düzenle'))),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    t('Sil'),
                    style: TextStyle(color: context.expense),
                  ),
                ),
              ],
              onSelected: (action) async {
                if (action == 'edit') return _addWish(context, ref, l, i);
                if (!await confirmDelete(context, '${i['name']}') ||
                    !context.mounted) {
                  return;
                }
                await runAction(
                  context,
                  ref,
                  _path,
                  (api) =>
                      api.delete('wishlists/${l['id']}', {'itemId': i['id']}),
                );
              },
            )
          else if (!taken || i['reservedByMe'] == true)
            TextButton(
              onPressed: () => runAction(
                context,
                ref,
                _path,
                (api) => api.patch('wishlists/${l['id']}', {
                  'action': i['reservedByMe'] == true ? 'release' : 'reserve',
                  'itemId': i['id'],
                }),
              ),
              child: Text(
                i['reservedByMe'] == true ? t('Bırak') : t('Ben alırım'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> l,
    Map<String, String> groups,
  ) {
    final mine = l['mine'] == true;
    final tint =
        wishlistColors[l['color']] ??
        _occasionColors[l['occasion']] ??
        _occasionColors['other']!;
    final items = [...rows(l['items'])]
      ..sort(
        (a, b) =>
            (b['priority'] == true ? 1 : 0) - (a['priority'] == true ? 1 : 0),
      );
    final chosen = items.where((i) => i['reserved'] == true).length;
    final days = daysLeft(l['eventDate'], DateTime.now());
    return Card(
      clipBehavior: Clip.antiAlias,
      color: Color.alphaBlend(
        tint.withValues(alpha: l['color'] == null ? .06 : .13),
        context.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    _occasionIcons[l['occasion']] ?? Icons.card_giftcard,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _occasions[l['occasion']] ?? '${l['occasion']}',
                        style: TextStyle(color: context.muted, fontSize: 13),
                      ),
                      Text(
                        '${l['title']}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: context.ink,
                        ),
                      ),
                      Text(
                        [
                          tx(
                            '${items.length} dilek',
                            '${items.length} wishes',
                            '${items.length} Wünsche',
                          ),
                          if (chosen > 0)
                            tx(
                              '$chosen tanesi seçildi',
                              '$chosen reserved',
                              '$chosen reserviert',
                            ),
                        ].join(' · '),
                        style: TextStyle(color: context.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (mine) _menu(context, ref, l),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (days != null)
                  _tag(
                    context,
                    Icons.event_outlined,
                    '${shortDate('${l['eventDate']}')} · ${_countdown(days)}',
                    days >= 0 && days <= 30 ? PlanBadge.soon(context) : null,
                  ),
                if (l['familyGroupId'] != null)
                  _tag(
                    context,
                    Icons.groups_outlined,
                    groups['${l['familyGroupId']}'] ?? t('Aile Grubu'),
                  )
                else if (mine && l['shareToken'] == null)
                  _tag(context, Icons.lock_outline, t('Yalnızca sen')),
                if (mine && l['shareToken'] != null)
                  _tag(context, Icons.link, t('Bağlantıyla paylaşıldı')),
                if (mine && l['surprise'] == true)
                  _tag(context, Icons.auto_awesome, t('Sürpriz')),
              ],
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                mine
                    ? tx(
                        'İlk dileğini ekleyerek başla.',
                        'Start with your first wish.',
                        'Beginne mit deinem ersten Wunsch.',
                      )
                    : tx(
                        'Henüz dilek eklenmemiş.',
                        'No wishes added yet.',
                        'Noch keine Wünsche hinzugefügt.',
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.muted),
              ),
            ),
          for (final (n, i) in items.indexed) ...[
            if (n > 0)
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: tint.withValues(alpha: .18),
              ),
            _item(context, ref, l, i, tint),
          ],
          if (mine)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: _cardButton(context),
                      onPressed: () => _addWish(context, ref, l),
                      icon: const Icon(Icons.add),
                      label: Text(t('Dilek ekle')),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: _cardButton(context),
                      onPressed: () => l['shareToken'] == null
                          ? _share(context, ref, l)
                          : _showLink(context, '${l['shareToken']}'),
                      icon: const Icon(Icons.share_outlined, size: 19),
                      label: Text(tx('Paylaş', 'Share', 'Teilen')),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  ButtonStyle _cardButton(BuildContext context) => OutlinedButton.styleFrom(
    minimumSize: const Size(0, 46),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    backgroundColor: context.surface,
    side: BorderSide(color: context.line),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );

  Widget _menu(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> l,
  ) => PopupMenuButton<String>(
    tooltip: t('Liste seçenekleri'),
    icon: Icon(Icons.more_horiz, color: context.muted),
    onSelected: (action) => _onMenu(context, ref, l, action),
    itemBuilder: (_) => [
      PopupMenuItem(
        value: 'edit',
        child: Text(tx('Listeyi düzenle', 'Edit list', 'Liste bearbeiten')),
      ),
      PopupMenuItem(
        value: 'color',
        child: Text(
          tx('Arka plan rengi', 'Background color', 'Hintergrundfarbe'),
        ),
      ),
      PopupMenuItem(
        value: 'surprise',
        child: Text(
          l['surprise'] == true
              ? t('Sürpriz modunu kapat')
              : t('Sürpriz modunu aç'),
        ),
      ),
      if (l['shareToken'] != null) ...[
        PopupMenuItem(value: 'share', child: Text(t('Yeni bağlantı oluştur'))),
        PopupMenuItem(value: 'unshare', child: Text(t('Bağlantıyı kaldır'))),
      ],
      PopupMenuItem(
        value: 'delete',
        child: Text(t('Listeyi sil'), style: TextStyle(color: context.expense)),
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => ApiPage(
    title: t('Dilek Listeleri'),
    path: _path,
    addLabel: t('Yeni liste'),
    onAdd: (context, ref, _) => _create(context, ref),
    builder: (context, ref, d) {
      final groups = _groups(ref);
      final (:current, :past) = splitWishlists(
        rows(d['lists']),
        DateTime.now(),
      );
      if (current.isEmpty && past.isEmpty) {
        return [EmptyNote(t('Henüz dilek listen yok.'))];
      }
      return [
        for (final l in current) ...[
          _card(context, ref, l, groups),
          const Gap(),
        ],
        if (past.isNotEmpty) ...[
          PlanHeading(tx('Geçmiş listeler', 'Past lists', 'Vergangene Listen')),
          for (final l in past) ...[
            Opacity(opacity: .75, child: _card(context, ref, l, groups)),
            const Gap(),
          ],
        ],
      ];
    },
  );
}

/// Deleting a family group cannot be undone, so the group's name must be typed.
class _DeleteGroupDialog extends StatefulWidget {
  const _DeleteGroupDialog({required this.name});
  final String name;

  @override
  State<_DeleteGroupDialog> createState() => _DeleteGroupDialogState();
}

class _DeleteGroupDialogState extends State<_DeleteGroupDialog> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = sameTyped(_input.text, widget.name);
    return AlertDialog(
      title: Text(t('Aile grubu silinsin mi?')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tx(
              '“${widget.name}” grubu, alışveriş listesi ve gruba ait dilek listeleri herkes için kalıcı olarak silinir. Ortak işlemler silinmez; ekleyen kişinin kişisel işlemi olur. Bu işlem geri alınamaz.',
              '“${widget.name}”, its shopping list and wishlists are permanently deleted for everyone. Shared transactions are kept as personal transactions of whoever added them. This cannot be undone.',
              '„${widget.name}“ mit Einkaufsliste und Wunschlisten wird für alle dauerhaft gelöscht. Gemeinsame Transaktionen bleiben als persönliche Transaktionen der jeweiligen Person erhalten. Dies kann nicht rückgängig gemacht werden.',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _input,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: t('Onaylamak için grup adını yaz'),
              hintText: widget.name,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t('Vazgeç')),
        ),
        TextButton(
          onPressed: ready ? () => Navigator.pop(context, true) : null,
          child: Text(
            t('Kalıcı olarak sil'),
            style: TextStyle(color: ready ? context.expense : context.muted),
          ),
        ),
      ],
    );
  }
}

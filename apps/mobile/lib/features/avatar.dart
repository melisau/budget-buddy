import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/theme.dart';
import 'avatar_icons.dart';
import 'brand_badge.dart' show SvgPathPainter;
import 'common.dart';
import 'data.dart';
import '../core/i18n.dart';

const avatarPath = 'account/avatar';

/// What every server accepts; newer ones list all their choices in `icons`.
const _firstIcons = ['initials', 'cat', 'dog', 'flower', 'sun', 'mountain'];

/// The icons to offer: those the server can store and this version can draw.
List<String> avatarChoices(Map<String, dynamic>? avatar) => [
  for (final key in (avatar?['icons'] as List?) ?? _firstIcons)
    if (key == 'initials' || avatarIconPaths.containsKey(key)) '$key',
];

String avatarLabel(String key) => switch (key) {
  'initials' => tx('Baş harfler', 'Initials', 'Initialen'),
  'cat' => tx('Kedi', 'Cat', 'Katze'),
  'dog' => tx('Köpek', 'Dog', 'Hund'),
  'rabbit' => tx('Tavşan', 'Rabbit', 'Hase'),
  'panda' => tx('Panda', 'Panda', 'Panda'),
  'bird' => tx('Kuş', 'Bird', 'Vogel'),
  'flower' => tx('Çiçek', 'Flower', 'Blume'),
  'leaf' => tx('Yaprak', 'Leaf', 'Blatt'),
  'sun' => tx('Güneş', 'Sun', 'Sonne'),
  'moon' => tx('Ay', 'Moon', 'Mond'),
  'mountain' => tx('Dağ', 'Mountain', 'Berg'),
  'star' => tx('Yıldız', 'Star', 'Stern'),
  'heart' => tx('Kalp', 'Heart', 'Herz'),
  'coffee' => tx('Kahve', 'Coffee', 'Kaffee'),
  'book' => tx('Kitap', 'Book', 'Buch'),
  'music' => tx('Müzik', 'Music', 'Musik'),
  'camera' => tx('Kamera', 'Camera', 'Kamera'),
  'palette' => tx('Resim paleti', 'Palette', 'Farbpalette'),
  'game' => tx('Oyun', 'Game', 'Spiel'),
  'ball' => tx('Futbol topu', 'Football', 'Fußball'),
  'bike' => tx('Bisiklet', 'Bicycle', 'Fahrrad'),
  'plane' => tx('Uçak', 'Plane', 'Flugzeug'),
  'rocket' => tx('Roket', 'Rocket', 'Rakete'),
  'sailboat' => tx('Yelkenli', 'Sailboat', 'Segelboot'),
  _ => key,
};

/// An avatar icon, drawn like an [Icon] (same color and size from the theme).
class AvatarGlyph extends StatelessWidget {
  const AvatarGlyph(this.icon, {super.key, this.size});
  final String icon;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: SvgPathPainter(
        avatarIconPaths[icon]!,
        theme.color ?? context.accent,
      ),
    );
  }
}

String initialsOf(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  final last = parts.length > 1 ? parts.last.characters.first : '';
  return (first + last).toUpperCase();
}

/// The user's photo, chosen icon, or initials.
class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar({super.key, required this.name, this.radius = 24});
  final String name;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ref.watch(pageProvider(avatarPath)).value;
    final url = avatar?['url'] as String?;
    final icon = '${avatar?['icon']}';
    return CircleAvatar(
      radius: radius,
      backgroundColor: brand.withValues(alpha: 0.15),
      foregroundColor: context.accent,
      backgroundImage: url != null ? NetworkImage(url) : null,
      child: url != null
          ? null
          : !avatarIconPaths.containsKey(icon)
          ? Text(
              initialsOf(name),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.7,
              ),
            )
          : AvatarGlyph(icon, size: radius * 1.16),
    );
  }
}

/// Bottom sheet: pick a photo from the gallery or one of the icons.
Future<void> showAvatarPicker(
  BuildContext context,
  WidgetRef ref,
  String name,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (sheet) {
    final avatar = ref.read(pageProvider(avatarPath)).value;
    final messenger = ScaffoldMessenger.of(context);
    Future<void> run(Future<Map<String, dynamic>> Function() action) async {
      Navigator.pop(sheet);
      try {
        await action();
        ref.invalidate(pageProvider(avatarPath));
        messenger.showSnackBar(
          SnackBar(content: Text(t('Profil fotoğrafın güncellendi.'))),
        );
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('$e')));
      }
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Profil fotoğrafı'),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: sheet.ink,
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t('Galeriden fotoğraf seç')),
              subtitle: Text(t('JPG, PNG veya WebP, en fazla 2 MB')),
              onTap: () => run(() async {
                final image = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 512,
                  maxHeight: 512,
                  imageQuality: 85,
                );
                if (image == null) return <String, dynamic>{};
                final bytes = await image.readAsBytes();
                final png = image.name.toLowerCase().endsWith('.png');
                return ref
                    .read(apiProvider)
                    .upload(
                      avatarPath,
                      bytes,
                      filename: png ? 'avatar.png' : 'avatar.jpg',
                      contentType: png ? 'image/png' : 'image/jpeg',
                    );
              }),
            ),
            const SizedBox(height: 8),
            Text(
              tx('ya da bir simge', 'or an icon', 'oder ein Symbol'),
              style: TextStyle(color: sheet.muted),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 6,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final key in avatarChoices(avatar))
                  _AvatarChoice(
                    icon: key,
                    name: name,
                    selected: avatar?['url'] == null && avatar?['icon'] == key,
                    onTap: () => run(
                      () => ref.read(apiProvider).patch(avatarPath, {
                        'icon': key,
                      }),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  },
);

class _AvatarChoice extends StatelessWidget {
  const _AvatarChoice({
    required this.icon,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String icon;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: avatarLabel(icon),
    button: true,
    selected: selected,
    excludeSemantics: true,
    onTap: onTap,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: selected ? Border.all(color: context.accent, width: 2) : null,
        ),
        child: CircleAvatar(
          radius: 20,
          backgroundColor: brand.withValues(alpha: 0.15),
          foregroundColor: context.accent,
          child: icon == 'initials'
              ? Text(
                  initialsOf(name),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                )
              : AvatarGlyph(icon, size: 24),
        ),
      ),
    ),
  );
}

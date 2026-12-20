import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/theme.dart';
import 'common.dart';
import 'data.dart';
import '../core/i18n.dart';

const avatarPath = 'account/avatar';

/// Same choices as the web (lib/profile/avatar.ts).
const avatarIcons = <String>[
  'initials',
  'cat',
  'dog',
  'flower',
  'sun',
  'mountain',
];

const _materialIcons = <String, IconData>{
  'initials': Icons.person,
  'cat': Icons.pets,
  'flower': Icons.local_florist,
  'sun': Icons.wb_sunny,
  'mountain': Icons.landscape,
};

/// The icon for an avatar choice. Material Icons has no dog, so the dog is
/// drawn by [DogIcon].
Widget avatarGlyph(String key, {double? size}) => key == 'dog'
    ? DogIcon(size: size)
    : Icon(_materialIcons[key] ?? Icons.person, size: size);

/// A dog face, drawn like an [Icon] (same color and size from the icon theme).
/// Path from Pictogrammers' Material Design Icons "dog" (@mdi/svg 7.4.47),
/// Apache License 2.0; the web uses the same path (material-icons.tsx).
class DogIcon extends StatelessWidget {
  const DogIcon({super.key, this.size});
  final double? size;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: side,
      child: CustomPaint(
        painter: _DogPainter(theme.color ?? const Color(0xFF000000)),
      ),
    );
  }
}

class _DogPainter extends CustomPainter {
  _DogPainter(this.color);
  final Color color;

  static final Path _path = Path()
    ..moveTo(18, 4)
    ..cubicTo(16.29, 4, 15.25, 4.33, 14.65, 4.61)
    ..cubicTo(13.88, 4.23, 13, 4, 12, 4)
    ..cubicTo(11, 4, 10.12, 4.23, 9.35, 4.61)
    ..cubicTo(8.75, 4.33, 7.71, 4, 6, 4)
    ..cubicTo(3, 4, 1, 12, 1, 14)
    ..cubicTo(1, 14.83, 2.32, 15.59, 4.14, 15.9)
    ..cubicTo(4.78, 18.14, 7.8, 19.85, 11.5, 20)
    ..lineTo(11.5, 15.72)
    ..cubicTo(10.91, 15.35, 10, 14.68, 10, 14)
    ..cubicTo(10, 13, 12, 13, 12, 13)
    ..cubicTo(12, 13, 14, 13, 14, 14)
    ..cubicTo(14, 14.68, 13.09, 15.35, 12.5, 15.72)
    ..lineTo(12.5, 20)
    ..cubicTo(16.2, 19.85, 19.22, 18.14, 19.86, 15.9)
    ..cubicTo(21.68, 15.59, 23, 14.83, 23, 14)
    ..cubicTo(23, 12, 21, 4, 18, 4)
    ..close()
    ..moveTo(4.15, 13.87)
    ..cubicTo(3.65, 13.75, 3.26, 13.61, 3, 13.5)
    ..cubicTo(3.25, 10.73, 5.2, 6.4, 6.05, 6)
    ..cubicTo(6.59, 6, 7, 6.06, 7.37, 6.11)
    ..cubicTo(5.27, 8.42, 4.44, 12.04, 4.15, 13.87)
    ..close()
    ..moveTo(9, 12)
    ..arcToPoint(const Offset(8, 11), radius: const Radius.circular(1))
    ..cubicTo(8, 10.46, 8.45, 10, 9, 10)
    ..arcToPoint(const Offset(10, 11), radius: const Radius.circular(1))
    ..cubicTo(10, 11.56, 9.55, 12, 9, 12)
    ..close()
    ..moveTo(15, 12)
    ..arcToPoint(const Offset(14, 11), radius: const Radius.circular(1))
    ..cubicTo(14, 10.46, 14.45, 10, 15, 10)
    ..arcToPoint(const Offset(16, 11), radius: const Radius.circular(1))
    ..cubicTo(16, 11.56, 15.55, 12, 15, 12)
    ..close()
    ..moveTo(19.85, 13.87)
    ..cubicTo(19.56, 12.04, 18.73, 8.42, 16.63, 6.11)
    ..cubicTo(17, 6.06, 17.41, 6, 17.95, 6)
    ..cubicTo(18.8, 6.4, 20.75, 10.73, 21, 13.5)
    ..cubicTo(20.75, 13.61, 20.36, 13.75, 19.85, 13.87)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(_path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DogPainter old) => old.color != color;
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
          : !avatarIcons.contains(icon) || icon == 'initials'
          ? Text(
              initialsOf(name),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: radius * 0.7,
              ),
            )
          : avatarGlyph(icon, size: radius),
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
  builder: (sheet) {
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
      child: Padding(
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
            Text('ya da bir simge', style: TextStyle(color: sheet.muted)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final key in avatarIcons)
                  InkWell(
                    borderRadius: BorderRadius.circular(28),
                    onTap: () => run(
                      () => ref.read(apiProvider).patch(avatarPath, {
                        'icon': key,
                      }),
                    ),
                    child: CircleAvatar(
                      radius: 26,
                      backgroundColor: brand.withValues(alpha: 0.12),
                      foregroundColor: context.accent,
                      child: key == 'initials'
                          ? Text(
                              initialsOf(name),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          : avatarGlyph(key),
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

import 'dart:math';

import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import 'brand_badge.dart';

// The pictures on the welcome pages: small sample cards of the app itself, drawn
// on a colored panel. They are decoration with made-up numbers, always light.

const _ink = Color(0xFF17213C);
const _muted = Color(0xFF66708B);
const _soft = Color(0xFFEDF0F8);

/// [shift] is how far the page is from the middle (-1..1); cards move by
/// different amounts while swiping, which gives some depth.
class IntroArt extends StatelessWidget {
  const IntroArt({
    super.key,
    required this.index,
    required this.colors,
    required this.shift,
  });

  final int index;
  final List<Color> colors;
  final double shift;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: MediaQuery.withNoTextScaling(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(40),
          ),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(40),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _Backdrop(shift)),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                  child: FittedBox(
                    child: SizedBox(
                      width: 320,
                      height: 300,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: switch (index) {
                          0 => _spending(),
                          1 => _goals(),
                          2 => _family(),
                          _ => _privacy(),
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _at({
    double? left,
    double? right,
    required double top,
    required double width,
    double depth = 0,
    double angle = 0,
    EdgeInsets padding = const EdgeInsets.all(16),
    required Widget child,
  }) => Positioned(
    left: left,
    right: right,
    top: top,
    width: width,
    child: Transform.translate(
      offset: Offset(shift * depth, 0),
      child: Transform.rotate(
        angle: angle,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33101838),
                blurRadius: 28,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: child,
        ),
      ),
    ),
  );

  Text _text(
    String text, {
    double size = 13,
    Color color = _ink,
    FontWeight weight = FontWeight.w600,
  }) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: 1.25,
    ),
  );

  String _money(num value) =>
      money(value).replaceAll(RegExp(r'[.,]00(?![0-9])'), '');

  Widget _bar(double value, Color color, {double height = 8}) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: _soft)),
          FractionallySizedBox(
            widthFactor: value,
            heightFactor: 1,
            child: ColoredBox(color: color),
          ),
        ],
      ),
    ),
  );

  Widget _tile(IconData icon, Color color, {double size = 36}) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .13),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: color, size: size * .55),
  );

  Widget _row(Widget leading, String title, String note, String value) => Row(
    spacing: 12,
    children: [
      leading,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _text(title),
            _text(note, size: 11, color: _muted, weight: FontWeight.w400),
          ],
        ),
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 112),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: _text(value, weight: FontWeight.w700),
        ),
      ),
    ],
  );

  List<Widget> _spending() => [
    _at(
      left: 8,
      top: 0,
      width: 264,
      depth: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _text(
            tx('Bu ay harcadığın', 'Spent this month', 'Diesen Monat'),
            color: _muted,
            weight: FontWeight.w500,
          ),
          const SizedBox(height: 2),
          _text(_money(12480), size: 27, weight: FontWeight.w800),
          const SizedBox(height: 16),
          SizedBox(
            height: 74,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 8,
              children: [
                for (final (i, h) in const [
                  .45,
                  .7,
                  .52,
                  .86,
                  .6,
                  1.0,
                  .74,
                ].indexed)
                  Expanded(
                    child: FractionallySizedBox(
                      heightFactor: h,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: i == 5 ? brand : const Color(0xFFCBD3F7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
    _at(
      right: 0,
      top: 168,
      width: 272,
      depth: 70,
      child: Column(
        spacing: 12,
        children: [
          _row(
            _tile(Icons.shopping_basket_outlined, income),
            t('Market'),
            tx('Fişten okundu', 'Read from receipt', 'Vom Beleg gelesen'),
            '−${_money(640)}',
          ),
          _row(
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _soft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const BrandBadge('Spotify', size: 21),
            ),
            'Spotify',
            t('Abonelikler'),
            '−${_money(60)}',
          ),
        ],
      ),
    ),
    _at(
      right: 4,
      top: 18,
      width: 62,
      depth: 120,
      angle: .12,
      padding: const EdgeInsets.all(12),
      child: const Icon(
        Icons.document_scanner_outlined,
        color: brand,
        size: 34,
      ),
    ),
  ];

  List<Widget> _goals() => [
    _at(
      left: 0,
      top: 0,
      width: 190,
      depth: 20,
      child: Column(
        children: [
          SizedBox(
            width: 118,
            height: 118,
            child: CustomPaint(
              painter: const _Ring(.64, income),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.flight_takeoff_rounded,
                    color: income,
                    size: 26,
                  ),
                  _text(
                    tx('%64', '64%', '64 %'),
                    size: 21,
                    weight: FontWeight.w800,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _text(tx('Tatil', 'Holiday', 'Urlaub'), size: 15),
          _text(
            '${_money(32000)} / ${_money(50000)}',
            size: 12,
            color: _muted,
            weight: FontWeight.w400,
          ),
        ],
      ),
    ),
    _at(
      right: 0,
      top: 28,
      width: 118,
      depth: 110,
      angle: .07,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          _tile(Icons.savings_outlined, const Color(0xFFB45309)),
          _text('+${_money(2000)}', size: 16, weight: FontWeight.w800),
          _text(
            tx('bu ay', 'this month', 'diesen Monat'),
            size: 11,
            color: _muted,
            weight: FontWeight.w400,
          ),
        ],
      ),
    ),
    _at(
      right: 4,
      top: 206,
      width: 284,
      depth: 70,
      child: Column(
        spacing: 12,
        children: [
          _row(
            _tile(Icons.shopping_basket_outlined, brand),
            t('Market'),
            tx('Aylık bütçe', 'Monthly budget', 'Monatsbudget'),
            '${_money(3200)} / ${_money(5000)}',
          ),
          _bar(.64, brand),
        ],
      ),
    ),
  ];

  List<Widget> _family() => [
    _at(
      left: 0,
      top: 0,
      width: 208,
      depth: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: Stack(
              children: [
                for (final (i, c) in const [
                  Color(0xFF4258D5),
                  Color(0xFFD9774A),
                  Color(0xFF238B70),
                ].indexed)
                  Positioned(
                    left: i * 31,
                    child: CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.white,
                      child: CircleAvatar(
                        radius: 19.5,
                        backgroundColor: c,
                        child: const Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 23,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _text(
            tx('Bizim ev', 'Our home', 'Unser Zuhause'),
            size: 17,
            weight: FontWeight.w800,
          ),
          _text(
            tx('3 üye', '3 members', '3 Mitglieder'),
            size: 12,
            color: _muted,
            weight: FontWeight.w400,
          ),
        ],
      ),
    ),
    _at(
      right: 0,
      top: 44,
      width: 92,
      depth: 115,
      angle: .09,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        spacing: 4,
        children: [
          const Icon(
            Icons.card_giftcard_rounded,
            color: Color(0xFFC84F43),
            size: 34,
          ),
          _text(tx('Dilekler', 'Wishes', 'Wünsche'), size: 12),
        ],
      ),
    ),
    _at(
      right: 8,
      top: 152,
      width: 278,
      depth: 70,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          _text(
            tx('Alışveriş listesi', 'Shopping list', 'Einkaufsliste'),
            color: _muted,
          ),
          for (final (done, name) in [
            (true, tx('Süt', 'Milk', 'Milch')),
            (true, tx('Ekmek', 'Bread', 'Brot')),
            (false, tx('Domates', 'Tomatoes', 'Tomaten')),
          ])
            Row(
              spacing: 12,
              children: [
                Icon(
                  done ? Icons.check_circle_rounded : Icons.circle_outlined,
                  color: done ? income : const Color(0xFFB8BFD0),
                  size: 21,
                ),
                _text(name, size: 14, color: done ? _muted : _ink),
              ],
            ),
        ],
      ),
    ),
  ];

  List<Widget> _privacy() => [
    Positioned(
      left: 88,
      top: 0,
      child: Transform.translate(
        offset: Offset(shift * 20, 0),
        child: Container(
          width: 144,
          height: 144,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .16),
            shape: BoxShape.circle,
          ),
          padding: const EdgeInsets.all(20),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x33101838), blurRadius: 28)],
            ),
            child: Icon(
              Icons.shield_outlined,
              size: 58,
              color: Color(0xFF6652CC),
            ),
          ),
        ),
      ),
    ),
    for (final (i, text) in [
      tx('Banka bağlantısı yok', 'No bank connection', 'Keine Bankverbindung'),
      tx('Kart bilgisi yok', 'No card details', 'Keine Kartendaten'),
      tx(
        'Kimin göreceğini sen seçersin',
        'You choose who can see',
        'Du wählst, wer es sieht',
      ),
    ].indexed)
      _at(
        left: 24,
        top: 156 + i * 52,
        width: 272,
        depth: 50 + i * 35,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          spacing: 12,
          children: [
            const Icon(Icons.check_circle_rounded, color: income, size: 22),
            Expanded(child: _text(text, size: 14)),
          ],
        ),
      ),
  ];
}

class _Backdrop extends CustomPainter {
  const _Backdrop(this.shift);

  final double shift;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: .07);
    final x = shift * -40;
    canvas
      ..drawCircle(
        Offset(size.width * .9 + x, size.height * .12),
        size.width * .34,
        paint,
      )
      ..drawCircle(
        Offset(size.width * .04 + x, size.height * .86),
        size.width * .42,
        paint,
      );
  }

  @override
  bool shouldRepaint(_Backdrop old) => old.shift != shift;
}

class _Ring extends CustomPainter {
  const _Ring(this.value, this.color);

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(7);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = _soft;
    canvas.drawArc(rect, 0, 2 * pi, false, paint);
    canvas.drawArc(rect, -pi / 2, 2 * pi * value, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_Ring old) => old.value != value || old.color != color;
}

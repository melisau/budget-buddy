import 'package:flutter/material.dart';

import 'brand_icons.dart';

/// Popular subscriptions, the same list as the web.
const subscriptionBrands = <String, ({Color color, String mark})>{
  'Spotify': (color: Color(0xFF1ED760), mark: 'S'),
  'Netflix': (color: Color(0xFFE50914), mark: 'N'),
  'YouTube Premium': (color: Color(0xFFFF0000), mark: 'Y'),
  'Disney+': (color: Color(0xFF3B62F0), mark: 'D+'),
  'Amazon Prime': (color: Color(0xFFFF9900), mark: 'a'),
  'Apple iCloud': (color: Color(0xFF3693F3), mark: 'i'),
  'Claude': (color: Color(0xFFD97757), mark: 'C'),
  'ChatGPT': (color: Color(0xFF10A37F), mark: 'G'),
  'Google One': (color: Color(0xFF4285F4), mark: '1'),
  'Exxen': (color: Color(0xFFF5B700), mark: 'E'),
};

/// The brand whose name matches [title], ignoring case.
String? brandFor(String title) {
  final wanted = title.trim().toLowerCase();
  for (final name in subscriptionBrands.keys) {
    if (name.toLowerCase() == wanted) return name;
  }
  return null;
}

/// The service's own mark, or a round badge with its initial.
class BrandBadge extends StatelessWidget {
  const BrandBadge(this.name, {super.key, this.size = 22});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final brand = subscriptionBrands[name]!;
    final fill = brandIconPaths[name];
    final stroke = brandIconStrokes[name];
    if (fill != null || stroke != null) {
      return CustomPaint(
        size: Size.square(size),
        painter: SvgPathPainter(
          fill ?? stroke!,
          brand.color,
          outline: stroke != null,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: brand.color, shape: BoxShape.circle),
      child: Text(
        brand.mark,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.55,
          height: 1,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Draws the `d` of a 24 by 24 SVG path.
class SvgPathPainter extends CustomPainter {
  const SvgPathPainter(this.data, this.color, {this.outline = false});

  final String data;
  final Color color;
  final bool outline;
  static final _cache = <String, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final paint = Paint()..color = color;
    if (outline) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
    }
    canvas.drawPath(_cache[data] ??= parseSvgPath(data), paint);
  }

  @override
  bool shouldRepaint(SvgPathPainter old) =>
      old.data != data || old.color != color;
}

/// Parses the `d` attribute of an SVG path (all commands but T).
Path parseSvgPath(String d) {
  final number = RegExp(r'[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?');
  final path = Path();
  var i = 0;
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  // The previous curve's second control point, for S.
  var cx = 0.0, cy = 0.0;

  void skip() {
    while (i < d.length && ' ,\n\t\r'.contains(d[i])) {
      i++;
    }
  }

  double next() {
    skip();
    final match = number.matchAsPrefix(d, i);
    if (match == null) throw FormatException('Not a number', d, i);
    i = match.end;
    return double.parse(match[0]!);
  }

  // Arc flags may be written without separators, as in "0 01.5".
  bool flag() {
    skip();
    return d[i++] == '1';
  }

  var command = '';
  var previous = '';
  while (true) {
    skip();
    if (i >= d.length) break;
    if (RegExp('[A-Za-z]').hasMatch(d[i])) {
      command = d[i++];
    } else if (command == 'M') {
      command = 'L';
    } else if (command == 'm') {
      command = 'l';
    }
    final relative = command == command.toLowerCase();
    double px() => next() + (relative ? x : 0);
    double py() => next() + (relative ? y : 0);
    switch (command.toUpperCase()) {
      case 'M':
        final nx = px(), ny = py();
        path.moveTo(x = startX = nx, y = startY = ny);
      case 'L':
        final nx = px(), ny = py();
        path.lineTo(x = nx, y = ny);
      case 'H':
        path.lineTo(x = px(), y);
      case 'V':
        path.lineTo(x, y = py());
      case 'C':
        final x1 = px(), y1 = py();
        cx = px();
        cy = py();
        final nx = px(), ny = py();
        path.cubicTo(x1, y1, cx, cy, x = nx, y = ny);
      case 'S':
        final smooth = 'CS'.contains(previous) && previous.isNotEmpty;
        final x1 = smooth ? 2 * x - cx : x, y1 = smooth ? 2 * y - cy : y;
        cx = px();
        cy = py();
        final nx = px(), ny = py();
        path.cubicTo(x1, y1, cx, cy, x = nx, y = ny);
      case 'Q':
        final x1 = px(), y1 = py();
        final nx = px(), ny = py();
        path.quadraticBezierTo(x1, y1, x = nx, y = ny);
      case 'A':
        final rx = next(), ry = next(), rotation = next();
        final large = flag(), sweep = flag();
        final nx = px(), ny = py();
        path.arcToPoint(
          Offset(x = nx, y = ny),
          radius: Radius.elliptical(rx, ry),
          rotation: rotation,
          largeArc: large,
          clockwise: sweep,
        );
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('Unsupported command $command', d, i);
    }
    previous = command.toUpperCase();
  }
  return path;
}

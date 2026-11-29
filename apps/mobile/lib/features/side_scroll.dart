import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/theme.dart';

/// A row that scrolls sideways, with a fade and an arrow button on each side
/// that has more, so it is clear that the row continues.
class SideScroll extends StatefulWidget {
  const SideScroll({super.key, required this.children, this.spacing = 8});

  final List<Widget> children;
  final double spacing;

  @override
  State<SideScroll> createState() => _SideScrollState();
}

class _SideScrollState extends State<SideScroll> {
  final _controller = ScrollController();
  bool _before = false;
  bool _after = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _update(ScrollMetrics m) {
    final before = m.extentBefore > 4, after = m.extentAfter > 4;
    if (before == _before && after == _after) return;
    // Metrics can change during layout, when setState is not allowed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _before = before;
        _after = after;
      });
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _move(int direction) {
    final p = _controller.position;
    _controller.animateTo(
      (p.pixels + direction * p.viewportDimension * .7).clamp(
        0,
        p.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  Widget _edge(bool right) {
    final surface = context.surface;
    return Positioned(
      top: 0,
      bottom: 0,
      left: right ? null : 0,
      right: right ? 0 : null,
      child: Row(
        children: [
          if (right) _fade(surface, right),
          ColoredBox(
            color: surface,
            child: Semantics(
              button: true,
              label: right
                  ? tx('Daha fazla göster', 'Show more', 'Mehr anzeigen')
                  : tx('Geri kaydır', 'Scroll back', 'Zurückscrollen'),
              child: InkResponse(
                radius: 24,
                onTap: () => _move(right ? 1 : -1),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: context.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    right ? Icons.chevron_right : Icons.chevron_left,
                    color: Theme.of(context).colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
          ),
          if (!right) _fade(surface, right),
        ],
      ),
    );
  }

  Widget _fade(Color surface, bool right) => IgnorePointer(
    child: Container(
      width: 28,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: right
              ? [surface.withValues(alpha: 0), surface]
              : [surface, surface.withValues(alpha: 0)],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          _update(n.metrics);
          return true;
        },
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            _update(n.metrics);
            return true;
          },
          child: SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            child: Row(spacing: widget.spacing, children: widget.children),
          ),
        ),
      ),
      if (_before) _edge(false),
      if (_after) _edge(true),
    ],
  );
}

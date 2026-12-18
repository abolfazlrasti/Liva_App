import 'package:material_ui/material_ui.dart';

import '../core/settings/fx.dart';
import '../core/theme/palette.dart';
import 'collapsible_header.dart' show HeaderScroll;
import 'glass_filter.dart';

/// Reports the size of its child after each layout.
class MeasureSize extends StatefulWidget {
  final Widget child;
  final ValueChanged<Size> onChange;

  const MeasureSize({super.key, required this.child, required this.onChange});

  @override
  State<MeasureSize> createState() => _MeasureSizeState();
}

class _MeasureSizeState extends State<MeasureSize> {
  final GlobalKey _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) widget.onChange(box.size);
    });
    return KeyedSubtree(key: _key, child: widget.child);
  }
}

/// The page header, in the style of iOS 27's navigation bar.
///
/// ONE glass layer, nothing stacked:
///  * at the top of the page it is completely clear (just the large title on
///    the page background),
///  * as content scrolls underneath it, a single blur + tint fades in
///    together with a hairline at the bottom edge ("scroll edge effect").
///
/// Pages that have no [HeaderCollapse] (so no scroll offset) always show the
/// glass. With the glass effect off it is a plain solid bar.
class BlurHeader extends StatelessWidget {
  final Widget child;
  final Color? color;

  const BlurHeader({super.key, required this.child, this.color});

  static const double _sigma = 24;
  static const double _fadeDistance = 28; // px of scrolling for full glass

  /// The single glass layer. [q] is 0 (clear) … 1 (full), in 1/8 steps so the
  /// blur filters can be cached.
  Widget _glass(Color c, double q) {
    if (q <= 0) return const SizedBox.shrink();
    final a = (P.light ? 0.74 : 0.64) * q;
    return ClipRect(
      child: BackdropFilter(
        filter: GlassFilter.blur(_sigma * q, saturation: 1 + 0.6 * q),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [c.withValues(alpha: a), c.withValues(alpha: a * 0.85)],
            ),
            border: Border(
              bottom: BorderSide(color: P.ov(0.09 * q), width: 0.6),
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }

  Widget _compose(Color c, double q, Widget content) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: IgnorePointer(child: _glass(c, q))),
        content,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? P.bg;

    // Glass off: an opaque bar with a hairline.
    if (!Fx.glass) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: ColoredBox(color: c)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 0.6,
            child: ColoredBox(color: P.ov(0.07)),
          ),
          child,
        ],
      );
    }

    final scroll = HeaderScroll.maybeOf(context);
    if (scroll == null) return _compose(c, 1, child);

    return ValueListenableBuilder<double>(
      valueListenable: scroll,
      child: child,
      builder: (context, y, content) {
        final t = Curves.easeOut.transform((y / _fadeDistance).clamp(0.0, 1.0));
        final q = (t * 8).round() / 8;
        return _compose(c, q, content!);
      },
    );
  }
}

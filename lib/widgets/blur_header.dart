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

  static const double _fadeDistance = 10; // px of scrolling for full glass
  static const double _tail = 24; // soft tint below the bar, replaces a line

  /// [q] is 0 (clear) to 1 (full). The blur itself stays constant: only the
  /// tint follows the scroll, so the material never looks weak half-way.
  Widget _glass(Color c, double q) {
    if (q <= 0) return const SizedBox.shrink();
    final top = (P.light ? 0.84 : 0.80) * q;
    final edge = (P.light ? 0.62 : 0.48) * q;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: ClipRect(
            child: BackdropFilter(
              filter: GlassFilter.surface,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      c.withValues(alpha: top),
                      c.withValues(alpha: edge),
                    ],
                  ),
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: -_tail,
          height: _tail,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  c.withValues(alpha: edge),
                  c.withValues(alpha: edge * 0.35),
                  c.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _compose(Color c, double q, Widget content) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(child: IgnorePointer(child: _glass(c, q))),
      content,
    ],
  );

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

    final content = RepaintBoundary(child: child);
    final scroll = HeaderScroll.maybeOf(context);
    if (scroll == null) return _compose(c, 1, content);

    return ValueListenableBuilder<double>(
      valueListenable: scroll,
      child: content,
      builder: (context, y, content) {
        final t = (y / _fadeDistance).clamp(0.0, 1.0);
        return _compose(c, Curves.easeOut.transform(t), content!);
      },
    );
  }
}

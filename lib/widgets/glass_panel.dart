import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/settings/fx.dart';
import '../core/theme/palette.dart';
import 'glass_filter.dart';

/// Android 17 style frosted glass: blur + a little saturation boost on what
/// is behind, a translucent tint and a thin edge. Used by the bottom bar,
/// every sheet and every menu so they all look the same.
class GlassPanel extends StatelessWidget {
  final double radius;
  final BorderRadius? borderRadius;
  final Widget child;

  const GlassPanel({
    super.key,
    this.radius = 28,
    this.borderRadius,
    required this.child,
  });

  static final ImageFilter _filter = GlassFilter.blur(28, saturation: 1.7);

  @override
  Widget build(BuildContext context) {
    final br = borderRadius ?? BorderRadius.circular(radius);

    // Glass off: a plain solid surface with a thin edge (no blur, no shadow).
    if (!Fx.glass) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: P.surface,
          borderRadius: br,
          border: Border.all(color: P.glassBorder, width: 0.8),
        ),
        child: ClipRRect(borderRadius: br, child: child),
      );
    }

    final panel = CustomPaint(
      foregroundPainter: GlassRimPainter(
        br.topLeft.x,
        P.light ? Colors.white.withValues(alpha: 0.95) : Colors.white.withValues(alpha: 0.26),
        P.light ? Colors.black.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.06),
        P.light ? Colors.black.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.32),
      ),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: _filter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: br,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [P.glassTop, P.glassBottom],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );

    // In light mode the glass is almost white on a light page, so it gets a
    // soft shadow to stay visible.
    if (!P.light) return panel;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: panel,
    );
  }
}

/// Solid sheet surface (used by the big "New page" style sheets).
class SurfacePanel extends StatelessWidget {
  final BorderRadius radius;
  final Widget child;

  const SurfacePanel({super.key, required this.radius, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: P.sheet, borderRadius: radius),
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}

/// Grouped tiles: big radius outside, small radius between tiles.
BorderRadius radiusFor(bool first, bool last) => BorderRadius.vertical(
  top: Radius.circular(first ? 20 : 4),
  bottom: Radius.circular(last ? 20 : 4),
);

/// `BackdropFilter` that falls back to a solid sheet colour when the glass
/// effect is off. Use it for full-page glass backgrounds.
class FxBackdrop extends StatelessWidget {
  final ImageFilter filter;
  final Widget child;

  const FxBackdrop({super.key, required this.filter, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!Fx.glass) return ColoredBox(color: P.sheet, child: child);
    return BackdropFilter(filter: filter, child: child);
  }
}

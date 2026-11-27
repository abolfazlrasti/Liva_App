import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/theme/palette.dart';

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

  static const List<double> _saturate = [
    1.47244, -0.42912, -0.04332, 0, 0, //
    -0.12756, 1.17088, -0.04332, 0, 0, //
    -0.12756, -0.42912, 1.55668, 0, 0, //
    0, 0, 0, 1, 0,
  ];

  static final ImageFilter _filter = ImageFilter.compose(
    outer: const ColorFilter.matrix(_saturate),
    inner: ImageFilter.blur(sigmaX: 24, sigmaY: 24, tileMode: TileMode.mirror),
  );

  @override
  Widget build(BuildContext context) {
    final br = borderRadius ?? BorderRadius.circular(radius);
    final panel = ClipRRect(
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
            border: Border.all(color: P.glassBorder, width: 0.8),
          ),
          child: child,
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
      decoration: BoxDecoration(color: P.bg, borderRadius: radius),
      child: ClipRRect(borderRadius: radius, child: child),
    );
  }
}

/// Grouped tiles: big radius outside, small radius between tiles.
BorderRadius radiusFor(bool first, bool last) => BorderRadius.vertical(
  top: Radius.circular(first ? 20 : 4),
  bottom: Radius.circular(last ? 20 : 4),
);

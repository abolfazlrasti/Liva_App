import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/settings/fx.dart';
import '../core/theme/palette.dart';
import 'glass_filter.dart';

/// The nav bar's material, shared by every menu, sheet and dialog. With blur
/// on it frosts what is behind; with blur off it is the same shape, just matte.
class NavGlass extends StatelessWidget {
  final BorderRadius radius;
  final Widget child;

  const NavGlass({super.key, required this.radius, required this.child});

  @override
  Widget build(BuildContext context) {
    final blur = Fx.glass;
    final tint = !blur
        ? Color.alphaBlend(P.ov(P.light ? 0.03 : 0.06), P.bgDeep)
        : P.light
        ? Colors.white.withValues(alpha: 0.62)
        : const Color(0xFF202124).withValues(alpha: 0.48);
    final body = DecoratedBox(
      decoration: BoxDecoration(
        color: tint,
        borderRadius: radius,
        border: Border.all(color: P.ov(0.08), width: 0.8),
      ),
      child: child,
    );
    final panel = ClipRRect(
      borderRadius: radius,
      child: blur
          ? BackdropFilter(
              filter: GlassFilter.blur(22, saturation: 1.8),
              child: body,
            )
          : body,
    );
    if (!P.light) return panel;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: panel,
    );
  }
}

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

  @override
  Widget build(BuildContext context) => NavGlass(
    radius: borderRadius ?? BorderRadius.circular(radius),
    child: child,
  );
}

/// An [AlertDialog] look-alike on the shared glass material.
class GlassDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  const GlassDialog({super.key, this.title, this.content, this.actions});

  @override
  Widget build(BuildContext context) {
    final theme = DialogTheme.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      child: GlassPanel(
        radius: 26,
        child: Material(
          type: MaterialType.transparency,
          child: IntrinsicWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 14, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null)
                    DefaultTextStyle.merge(
                      style:
                          theme.titleTextStyle ??
                          TextStyle(
                            color: P.text,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                      child: title!,
                    ),
                  if (content != null)
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(top: 12),
                        child: DefaultTextStyle.merge(
                          style:
                              theme.contentTextStyle ??
                              TextStyle(color: P.textSec, fontSize: 14),
                          child: content!,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 4,
                    children: actions ?? const [],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Solid sheet surface (used by the big "New page" style sheets).
class SurfacePanel extends StatelessWidget {
  final BorderRadius radius;
  final Widget child;

  const SurfacePanel({super.key, required this.radius, required this.child});

  @override
  Widget build(BuildContext context) => NavGlass(radius: radius, child: child);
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

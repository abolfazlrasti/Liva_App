import 'dart:ui';

import 'package:material_ui/material_ui.dart'
    show Alignment, CustomPainter, LinearGradient;

/// The one blur used by every glass surface in the app.
///
/// What makes it look "expensive" rather than a flat grey smear:
///  * a **saturation boost** (iOS / Telegram style): colours behind the glass
///    stay vivid instead of turning muddy,
///  * `TileMode.mirror`: no dark or light fringe at the edges of the glass,
///  * a **large sigma**: details melt away completely.
abstract final class GlassFilter {
  static final Map<int, ImageFilter> _cache = {};

  /// Saturation matrix (1 = unchanged, 1.6 ≈ iOS "vibrancy").
  static ColorFilter _saturation(double s) {
    const r = 0.2126, g = 0.7152, b = 0.0722; // luminance weights
    final i = 1 - s;
    return ColorFilter.matrix(<double>[
      r * i + s, g * i, b * i, 0, 0, //
      r * i, g * i + s, b * i, 0, 0, //
      r * i, g * i, b * i + s, 0, 0, //
      0, 0, 0, 1, 0,
    ]);
  }

  /// A cached blur + saturation filter.
  static ImageFilter blur(double sigma, {double saturation = 1.7}) {
    final key = (sigma * 10).round() * 1000 + (saturation * 100).round();
    return _cache.putIfAbsent(
      key,
      () => ImageFilter.compose(
        outer: _saturation(saturation),
        inner: ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: TileMode.mirror,
        ),
      ),
    );
  }

  static final Map<int, ImageFilter> _softCache = {};

  /// Blur without colour change (for the thin soft-fade strips).
  static ImageFilter soft(double sigma) => _softCache.putIfAbsent(
    (sigma * 10).round(),
    () => ImageFilter.blur(
      sigmaX: sigma,
      sigmaY: sigma,
      tileMode: TileMode.mirror,
    ),
  );
}

/// The 1px edge of a glass surface, like iOS 27: a brighter specular
/// highlight on the top edge and a slightly darker edge at the bottom, so the
/// glass reads as a thin physical sheet.
class GlassRimPainter extends CustomPainter {
  final double radius;
  final Color top;
  final Color mid;
  final Color bottom;

  const GlassRimPainter(this.radius, this.top, this.mid, this.bottom);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius > 0.5 ? radius - 0.5 : 0),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, mid, bottom],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(GlassRimPainter old) =>
      old.radius != radius ||
      old.top != top ||
      old.mid != mid ||
      old.bottom != bottom;
}

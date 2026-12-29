import 'dart:ui';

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

  /// The app-wide material: wide diffusion with a restrained colour lift, so
  /// colours stay alive without glowing. One cached instance for all surfaces.
  static final ImageFilter surface = blur(30, saturation: 1.4);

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
}

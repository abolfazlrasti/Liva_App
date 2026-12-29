import 'app_settings.dart';

/// Ready-made mixes of the four effect switches (like Telegram's
/// "Power Saving" presets). [custom] = the switches match no preset.
enum FxPreset { full, balanced, lite, custom }

/// One place that answers "may this effect run?". Every animation / blur in
/// the app asks `Fx`, so turning a switch off simplifies the whole app.
///
///  * [glass]       blur behind the bar, menus, sheets and headers
///  * [nav]         jelly / spring motion of the tab pill and the menu
///  * [transitions] sheets springing up and the page scaling back
///  * [micro]       rich press feedback, check marks, slides, list changes
///
/// "Off" never means "frozen": the app falls back to plain, light Flutter
/// animations (short ease-out slides and fades) that cost almost nothing.
abstract final class Fx {
  static AppSettings get _s => AppSettings.instance;

  static bool get glass => _s.fxGlass;
  static bool get nav => _s.fxNav;
  static bool get transitions => _s.fxTransitions;
  static bool get micro => _s.fxMicro;

  /// Duration of an implicit animation. With rich animations off it is capped
  /// to a short, simple transition (still animated, just quick and light).
  static Duration d(int milliseconds) => Duration(
    milliseconds: micro
        ? milliseconds
        : (milliseconds > 140 ? 140 : milliseconds),
  );
}

import 'package:material_ui/material_ui.dart';

import '../../data/storage/app_storage.dart';
import '../theme/palette.dart';
import '../notifications/notifications.dart';
import '../services/update_service.dart';
import 'fx.dart';

/// User settings: theme (system / light / dark), language (en / fa) and
/// notifications. Persisted, and applied to the whole app.
class AppSettings extends ChangeNotifier with WidgetsBindingObserver {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  static const _kTheme = 'settings_theme_v1';
  static const _kLang = 'settings_lang_v1';
  static const _kNotif = 'settings_notifications_v1';
  static const _kWelcome = 'welcome_seen_v1';
  static const _kFxGlass = 'settings_fx_glass_v1';
  static const _kFxNav = 'settings_fx_nav_v1';
  static const _kFxTransitions = 'settings_fx_transitions_v1';
  static const _kFxMicro = 'settings_fx_micro_v1';

  ThemeMode _themeMode = ThemeMode.system;
  String _lang = 'en';
  bool _notifications = true;

  // Effects (Fx): all on by default.
  bool _fxGlass = true;
  bool _fxNav = true;
  bool _fxTransitions = true;
  bool _fxMicro = true;

  ThemeMode get themeMode => _themeMode;
  String get languageCode => _lang;
  bool get isFa => _lang == 'fa';
  bool get notificationsEnabled => _notifications;

  bool get fxGlass => _fxGlass;
  bool get fxNav => _fxNav;
  bool get fxTransitions => _fxTransitions;
  bool get fxMicro => _fxMicro;

  FxPreset get fxPreset {
    final v = (_fxGlass, _fxNav, _fxTransitions, _fxMicro);
    if (v == (true, true, true, true)) return FxPreset.full;
    if (v == (false, true, true, true)) return FxPreset.balanced;
    if (v == (false, false, false, false)) return FxPreset.lite;
    return FxPreset.custom;
  }

  bool get welcomeSeen => _welcomeSeen;
  bool _welcomeSeen = false;
  Locale get locale => Locale(_lang);
  TextDirection get direction => isFa ? TextDirection.rtl : TextDirection.ltr;

  Future<void> load() async {
    final theme = await AppStorage.read(_kTheme);
    _themeMode = switch (theme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final lang = await AppStorage.read(_kLang);
    if (lang == 'fa' || lang == 'en') _lang = lang!;

    _notifications = await AppStorage.readBool(_kNotif, fallback: true);
    _welcomeSeen = await AppStorage.readBool(_kWelcome, fallback: false);
    _fxGlass = await AppStorage.readBool(_kFxGlass, fallback: true);
    _fxNav = await AppStorage.readBool(_kFxNav, fallback: true);
    _fxTransitions = await AppStorage.readBool(_kFxTransitions, fallback: true);
    _fxMicro = await AppStorage.readBool(_kFxMicro, fallback: true);

    _syncPalette();
    WidgetsBinding.instance.addObserver(this);
  }

  /// The welcome page is shown only once. No notification on purpose: the
  /// app keeps showing the page that is on screen until it navigates away.
  Future<void> markWelcomeSeen() async {
    _welcomeSeen = true;
    try {
      await AppStorage.writeBool(_kWelcome, true);
    } catch (_) {}
  }

  @override
  void didChangePlatformBrightness() {
    if (_themeMode == ThemeMode.system) _apply();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) UpdateService.checkIfDue();
  }

  void _syncPalette() {
    final brightness = switch (_themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    P.setLight(brightness == Brightness.light);
  }

  /// Colors are read through `P`, so after a change the whole tree has to be
  /// rebuilt once (state, scroll positions and navigation are kept).
  void _apply() {
    _syncPalette();
    notifyListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
  }

  static void _rebuildAll() {
    void visit(Element element) {
      element.markNeedsBuild();
      element.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode) return;
    _themeMode = mode;
    await AppStorage.write(_kTheme, switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
    _apply();
  }

  Future<void> setLanguage(String code) async {
    if (code == _lang || (code != 'en' && code != 'fa')) return;
    _lang = code;
    await AppStorage.write(_kLang, code);
    _apply();
  }

  /// Turns reminders on / off. When turning on, the system permissions are
  /// requested; returns false when the system still blocks notifications
  /// (the switch stays on so it starts working as soon as it is allowed).
  Future<bool> setNotifications(bool value) async {
    if (value == _notifications && !value) return true;
    _notifications = value;
    notifyListeners();
    try {
      await AppStorage.writeBool(_kNotif, value);
    } catch (_) {}
    if (!value) return true;
    return Notifications.instance.requestPermissions();
  }

  /// Applies one of the presets (full / balanced / lite).
  Future<void> setFxPreset(FxPreset preset) async {
    switch (preset) {
      case FxPreset.full:
        return setFx(glass: true, nav: true, transitions: true, micro: true);
      case FxPreset.balanced:
        return setFx(glass: false, nav: true, transitions: true, micro: true);
      case FxPreset.lite:
        return setFx(
          glass: false,
          nav: false,
          transitions: false,
          micro: false,
        );
      case FxPreset.custom:
        return;
    }
  }

  /// Changes any of the four effect switches. The whole tree is rebuilt once
  /// so the new look is visible immediately (state and scroll are kept).
  Future<void> setFx({
    bool? glass,
    bool? nav,
    bool? transitions,
    bool? micro,
  }) async {
    _fxGlass = glass ?? _fxGlass;
    _fxNav = nav ?? _fxNav;
    _fxTransitions = transitions ?? _fxTransitions;
    _fxMicro = micro ?? _fxMicro;
    _apply();
    try {
      await AppStorage.writeBool(_kFxGlass, _fxGlass);
      await AppStorage.writeBool(_kFxNav, _fxNav);
      await AppStorage.writeBool(_kFxTransitions, _fxTransitions);
      await AppStorage.writeBool(_kFxMicro, _fxMicro);
    } catch (_) {}
  }
}

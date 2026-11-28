import 'package:material_ui/material_ui.dart';

import '../../data/storage/app_storage.dart';
import '../theme/palette.dart';
import '../services/notification_service.dart';

/// User settings: theme (system / light / dark), language (en / fa) and
/// notifications. Persisted, and applied to the whole app.
class AppSettings extends ChangeNotifier with WidgetsBindingObserver {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  static const _kTheme = 'settings_theme_v1';
  static const _kLang = 'settings_lang_v1';
  static const _kNotif = 'settings_notifications_v1';
  static const _kWelcome = 'welcome_seen_v1';

  ThemeMode _themeMode = ThemeMode.system;
  String _lang = 'en';
  bool _notifications = true;

  ThemeMode get themeMode => _themeMode;
  String get languageCode => _lang;
  bool get isFa => _lang == 'fa';
  bool get notificationsEnabled => _notifications;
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
    return NotificationService.instance.requestPermissions();
  }
}

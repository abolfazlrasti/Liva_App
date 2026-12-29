import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/l10n/strings.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/update_service.dart';
import 'update_sheet.dart';
import '../../core/notifications/notifications.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/layout.dart';
import '../../data/backup/liv_backup.dart';
import '../../data/stores/daily_store.dart';
import '../../data/stores/deadline_store.dart';
import '../../data/stores/shopping_store.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/choice_sheet.dart';
import '../../widgets/collapsible_header.dart';
import '../../widgets/settings_tiles.dart';
import '../../widgets/liva_icons.dart';
import '../../widgets/password_dialog.dart';
import 'animations_sheet.dart';
import 'release_history_view.dart';
import '../../widgets/glass_panel.dart';

class SettingsView extends StatefulWidget {
  static String routeName = '/settings';

  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView>
    with WidgetsBindingObserver {
  final AppSettings _settings = AppSettings.instance;

  String _versionLine = 'Liva for Android';
  String _buildLine = '';
  double _headerHeight = 80;

  bool _osAllowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadVersionInfo();
    _refreshPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermission();
      UpdateService.checkIfDue();
    }
  }

  Future<void> _refreshPermission() async {
    final ok = await Notifications.instance.canPost;
    if (ok) Notifications.instance.forceSync();
    if (mounted && ok != _osAllowed) setState(() => _osAllowed = ok);
  }

  Future<void> _toggleReminders(bool value) async {
    HapticFeedback.selectionClick();
    final allowed = await _settings.setNotifications(value);
    await _refreshPermission();
    if (value && !allowed) _snack(tr('notif_allow_hint'));
  }

  Future<void> _loadVersionInfo() async {
    try {
      final pkg = await PackageInfo.fromPlatform();
      final source = pkg.installerStore == 'com.android.vending'
          ? 'store'
          : 'direct';

      var abi = '';
      try {
        final android = await DeviceInfoPlugin().androidInfo;
        if (android.supportedAbis.isNotEmpty) abi = android.supportedAbis.first;
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _versionLine = 'Liva for Android v${pkg.version}';
        _buildLine = abi.isEmpty ? source : '$source $abi';
      });
    } catch (_) {}
  }

  void _snack(String message) {
    if (!mounted) return;
    final media = MediaQuery.of(context);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          margin: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            kNavBarSpace + media.viewPadding.bottom + 12,
          ),
          duration: const Duration(seconds: 3),
          content: Text(message),
        ),
      );
  }

  // ── Language / theme ──────────────────────────────────────────────────

  Future<void> _pickLanguage() async {
    final result = await showChoiceSheet<String>(
      context: context,
      title: tr('language'),
      selected: _settings.languageCode,
      options: [
        ChoiceOption(
          value: 'en',
          label: tr('lang_en'),
          icon: LivaIcons.language,
        ),
        ChoiceOption(
          value: 'fa',
          label: tr('lang_fa'),
          icon: LivaIcons.language,
        ),
      ],
    );
    if (result != null) await _settings.setLanguage(result);
  }

  Future<void> _pickTheme() async {
    final result = await showChoiceSheet<ThemeMode>(
      context: context,
      title: tr('theme'),
      selected: _settings.themeMode,
      options: [
        ChoiceOption(
          value: ThemeMode.system,
          label: tr('theme_system'),
          icon: LivaIcons.smartphone,
        ),
        ChoiceOption(
          value: ThemeMode.light,
          label: tr('theme_light'),
          icon: LivaIcons.sun,
        ),
        ChoiceOption(
          value: ThemeMode.dark,
          label: tr('theme_dark'),
          icon: LivaIcons.moon,
        ),
      ],
    );
    if (result != null) await _settings.setThemeMode(result);
  }

  String get _themeLabel => switch (_settings.themeMode) {
    ThemeMode.system => tr('theme_system'),
    ThemeMode.light => tr('theme_light'),
    ThemeMode.dark => tr('theme_dark'),
  };

  // ── Smart reminders ───────────────────────────────────────────────────

  // ── Notifications ─────────────────────────────────────────────────────

  Future<void> _testAlarm() async {
    HapticFeedback.selectionClick();
    final allowed = await Notifications.instance.requestPermissions();
    if (!allowed) {
      _snack(tr('notif_allow_hint'));
      return;
    }
    // Rings right away through the alarm channel (no dialog).
    await Notifications.instance.testAlarm();
  }

  // ── Backup ────────────────────────────────────────────────────────────

  Future<String?> _askPassword({required bool confirm}) {
    return showDialog<String>(
      context: context,
      builder: (_) => Directionality(
        textDirection: _settings.direction,
        child: PasswordDialog(confirm: confirm),
      ),
    );
  }

  /// Shows a spinner while the key is made and the file is (de)crypted.
  Future<T> _busy<T>(Future<T> Function() work) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    navigator.push(route);
    try {
      return await work();
    } finally {
      navigator.removeRoute(route);
    }
  }

  String _backupMessage(BackupError error) => tr(switch (error) {
    BackupError.wrongExtension => 'backup_bad_extension',
    BackupError.notLivaFile => 'import_failed',
    BackupError.oldVersion => 'backup_old',
    BackupError.wrongPassword => 'backup_bad_password',
    BackupError.invalidData => 'import_failed',
    BackupError.tooLarge => 'backup_too_large',
  });

  Future<void> _export() async {
    final password = await _askPassword(confirm: true);
    if (password == null || !mounted) return;

    try {
      final bytes = await _busy(() => LivBackup.encode(password));
      final saved = await LivBackup.save(bytes);
      if (saved) _snack(tr('export_done'));
    } on BackupException catch (e) {
      _snack(_backupMessage(e.error));
    } catch (_) {
      _snack(tr('export_failed'));
    }
  }

  Future<void> _import() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _settings.direction,
        child: GlassDialog(
          title: Text(tr('import_confirm_title')),
          content: Text(tr('import_confirm_body')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                tr('import_confirm_ok'),
                style: TextStyle(color: P.red, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    try {
      final bytes = await LivBackup.pick();
      if (bytes == null || !mounted) return; // cancelled

      // Stay here after a wrong password, so the file is not picked again.
      while (mounted) {
        final password = await _askPassword(confirm: false);
        if (password == null || !mounted) return;

        try {
          await _busy(() => LivBackup.restore(bytes, password));
          break;
        } on BackupException catch (e) {
          if (e.error != BackupError.wrongPassword) rethrow;
          _snack(_backupMessage(e.error));
        }
      }

      await Future.wait([
        DailyStore.instance.load(),
        DeadlineStore.instance.reload(),
        ShoppingStore.instance.load(),
      ]);
      _snack(tr('import_done'));
    } on BackupException catch (e) {
      _snack(_backupMessage(e.error));
    } catch (_) {
      _snack(tr('import_failed'));
    }
  }

  // ── Feedback ──────────────────────────────────────────────────────────

  Future<void> _sendFeedback() async {
    final opened = await FeedbackService.send();
    if (!opened) _snack(tr('no_email_app'));
  }

  Future<void> _checkForUpdates() => showUpdateSheet(context);

  void _openReleaseHistory() {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, animation, _) => const ReleaseHistoryView(),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.035, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        final media = MediaQuery.of(context);
        final hp = media.size.width < 360 ? 14.0 : 18.0;
        final chevron = _settings.isFa
            ? LivaIcons.chevronLeft
            : LivaIcons.chevronRight;

        return Scaffold(
          backgroundColor: P.bg,
          body: HeaderCollapse(
            child: Directionality(
              textDirection: _settings.direction,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: ListView(
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            hp,
                            _headerHeight + kHeaderGap,
                            hp,
                            kNavBarSpace + media.viewPadding.bottom + 18,
                          ),
                          children: [
                            SettingsLabel(tr('sec_account')),
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                // Shown but disabled for now.
                                SettingsRow(
                                  icon: LivaIcons.profile,
                                  title: tr('account'),
                                  dimmed: true,
                                  onTap: () => _snack(tr('coming_soon')),
                                ),
                                SettingsRow(
                                  icon: LivaIcons.crown,
                                  title: tr('subscription'),
                                  dimmed: true,
                                  onTap: () => _snack(tr('coming_soon')),
                                ),
                              ],
                            ),
                            const SettingsGap(),
                            SettingsLabel(tr('sec_interface')),
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                SettingsRow(
                                  icon: LivaIcons.language,
                                  title: tr('language'),
                                  value: _settings.isFa
                                      ? tr('lang_fa')
                                      : tr('lang_en'),
                                  onTap: _pickLanguage,
                                ),
                                SettingsRow(
                                  icon: LivaIcons.theme,
                                  title: tr('appearance'),
                                  value: _themeLabel,
                                  onTap: _pickTheme,
                                ),
                                SettingsRow(
                                  icon: LivaIcons.sliders,
                                  title: tr('animations'),
                                  value: fxPresetLabel(_settings.fxPreset),
                                  onTap: () => showAnimationsSheet(context),
                                ),
                              ],
                            ),
                            const SettingsGap(),
                            SettingsLabel(tr('notifications')),
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                SettingsRow(
                                  icon: LivaIcons.bellRing,
                                  title: tr('reminders'),
                                  subtitle:
                                      _settings.notificationsEnabled &&
                                          !_osAllowed
                                      ? tr('notif_blocked')
                                      : tr('reminders_sub'),
                                  trailing: Switch(
                                    value: _settings.notificationsEnabled,
                                    onChanged: _toggleReminders,
                                  ),
                                  onTap: () {
                                    if (_settings.notificationsEnabled &&
                                        !_osAllowed) {
                                      _toggleReminders(true);
                                    } else {
                                      _toggleReminders(
                                        !_settings.notificationsEnabled,
                                      );
                                    }
                                  },
                                ),
                                SettingsRow(
                                  icon: LivaIcons.alarm,
                                  title: tr('test_alarm'),
                                  subtitle: tr('test_alarm_sub'),
                                  onTap: _testAlarm,
                                ),
                              ],
                            ),
                            const SettingsGap(),
                            SettingsLabel(tr('data')),
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                SettingsRow(
                                  icon: LivaIcons.uploadFile,
                                  title: tr('export_data'),
                                  subtitle: tr('export_data_sub'),
                                  onTap: _export,
                                ),
                                SettingsRow(
                                  icon: LivaIcons.download,
                                  title: tr('import_data'),
                                  subtitle: tr('import_data_sub'),
                                  onTap: _import,
                                ),
                              ],
                            ),
                            const SettingsGap(),
                            SettingsLabel(tr('about')),
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                SettingsRow(
                                  icon: LivaIcons.feedback,
                                  title: tr('feedback'),
                                  subtitle: tr('feedback_sub'),
                                  onTap: _sendFeedback,
                                ),
                                SettingsRow(
                                  icon: LivaIcons.systemUpdate,
                                  title: tr('check_update'),
                                  onTap: _checkForUpdates,
                                ),
                              ],
                            ),
                            const SizedBox(height: 28),
                            Center(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: _openReleaseHistory,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Column(
                                    children: [
                                      for (final line in [
                                        _versionLine,
                                        _buildLine,
                                      ])
                                        if (line.isNotEmpty)
                                          Text(
                                            line,
                                            textAlign: TextAlign.center,
                                            textDirection: TextDirection.ltr,
                                            style: TextStyle(
                                              color: P.textDim,
                                              fontSize: 12,
                                              height: 1.6,
                                              fontFamily: 'inter',
                                              fontFamilyFallback: const [
                                                'Vazirmatn',
                                              ],
                                            ),
                                          ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: CollapsibleHeader(
                      child: MeasureSize(
                        onChange: (size) {
                          if (!mounted) return;
                          if ((size.height - _headerHeight).abs() > 0.5) {
                            setState(() => _headerHeight = size.height);
                          }
                        },
                        child: BlurHeader(
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(hp + 2, 12, hp, 14),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  tr('settings'),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    color: P.text,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

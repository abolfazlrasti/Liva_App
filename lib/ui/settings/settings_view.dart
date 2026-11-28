import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/l10n/strings.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/reminder_scheduler.dart';
import '../../core/services/update_service.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/layout.dart';
import '../../data/backup/liv_backup.dart';
import '../../data/stores/daily_store.dart';
import '../../data/stores/deadline_store.dart';
import '../../data/stores/shopping_store.dart';
import '../../routes/ios_sheet.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/choice_sheet.dart';
import '../../widgets/collapsible_header.dart';
import '../../widgets/settings_tiles.dart';

class SettingsView extends StatefulWidget {
  static String routeName = '/settings';

  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView>
    with WidgetsBindingObserver {
  final AppSettings _settings = AppSettings.instance;

  String _version = '';
  String _versionLine = 'Liva for Android';
  String _buildLine = '';
  bool _checking = false;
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
    if (state == AppLifecycleState.resumed) _refreshPermission();
  }

  Future<void> _refreshPermission() async {
    final ok = await NotificationService.instance.canPostNotifications;
    if (ok) ReminderScheduler.instance.forceSync();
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
        _version = pkg.version;
        _versionLine = 'Liva for Android v${pkg.version} (${pkg.buildNumber})';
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
          icon: Icons.translate_rounded,
        ),
        ChoiceOption(
          value: 'fa',
          label: tr('lang_fa'),
          icon: Icons.translate_rounded,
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
          icon: Icons.smartphone_rounded,
        ),
        ChoiceOption(
          value: ThemeMode.light,
          label: tr('theme_light'),
          icon: Icons.light_mode_outlined,
        ),
        ChoiceOption(
          value: ThemeMode.dark,
          label: tr('theme_dark'),
          icon: Icons.dark_mode_outlined,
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

  // ── Notifications ─────────────────────────────────────────────────────

  Future<void> _testAlarm() async {
    HapticFeedback.selectionClick();
    final service = NotificationService.instance;
    final allowed = await service.requestPermissions();
    if (!allowed) {
      _snack(tr('notif_allow_hint'));
      return;
    }

    // 1) immediately (shows whether notifications work at all)
    final shown = await service.showNow(
      title: 'Liva',
      body: tr('diag_now'),
      alarm: false,
    );
    // 2) in 5 seconds through the alarm manager (shows whether scheduling works)
    final scheduled = await service.schedule(
      id: 900000,
      at: DateTime.now().add(const Duration(seconds: 5)),
      title: 'Liva',
      body: tr('n_alarm'),
      alarm: true,
    );
    final info = await service.diagnose();
    if (!mounted) return;

    String yn(bool v) => v ? tr('diag_yes') : tr('diag_no');
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _settings.direction,
        child: AlertDialog(
          title: Text(tr('test_alarm')),
          content: Text(
            '${tr('diag_ready')}: ${yn(info.ready)}\n'
            '${tr('diag_allowed')}: ${yn(info.allowed)}\n'
            '${tr('diag_exact')}: ${yn(info.exact)}\n'
            '${tr('diag_shown')}: ${yn(shown)}\n'
            '${tr('diag_scheduled')}: ${yn(scheduled)}\n'
            '${tr('diag_pending')}: ${numText(info.pending)}\n\n'
            '${tr('diag_hint')}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr('done')),
            ),
          ],
        ),
      ),
    );
  }

  // ── Backup ────────────────────────────────────────────────────────────

  Future<void> _export() async {
    try {
      final saved = await LivBackup.export();
      if (saved) _snack(tr('export_done'));
    } catch (_) {
      _snack(tr('import_failed'));
    }
  }

  Future<void> _import() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _settings.direction,
        child: AlertDialog(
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
      final restored = await LivBackup.import();
      if (restored == null) return; // cancelled
      await Future.wait([
        DailyStore.instance.load(),
        DeadlineStore.instance.reload(),
        ShoppingStore.instance.load(),
      ]);
      _snack(tr('import_done'));
    } on FormatException {
      _snack(tr('import_failed'));
    } catch (_) {
      _snack(tr('import_failed'));
    }
  }

  // ── Feedback ──────────────────────────────────────────────────────────

  Future<void> _sendFeedback() async {
    final opened = await FeedbackService.send();
    if (!opened) _snack(tr('no_email_app'));
  }

  // ── Update ────────────────────────────────────────────────────────────

  Future<void> _checkUpdate() async {
    if (_checking) return;
    setState(() => _checking = true);
    final result = await UpdateService.check(_version);
    if (!mounted) return;
    setState(() => _checking = false);

    _snack(switch (result.status) {
      UpdateStatus.upToDate => tr('up_to_date'),
      UpdateStatus.available => tr('update_available'),
      UpdateStatus.failed => tr('update_failed'),
    });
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
            ? Icons.chevron_left_rounded
            : Icons.chevron_right_rounded;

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
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                // Shown but disabled for now.
                                SettingsRow(
                                  icon: Icons.person_outline_rounded,
                                  title: tr('account'),
                                  dimmed: true,
                                  onTap: () => _snack(tr('coming_soon')),
                                ),
                                SettingsRow(
                                  icon: Icons.workspace_premium_outlined,
                                  title: tr('subscription'),
                                  dimmed: true,
                                  onTap: () => _snack(tr('coming_soon')),
                                ),
                              ],
                            ),
                            const SettingsGap(),
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                SettingsRow(
                                  icon: Icons.translate_rounded,
                                  title: tr('language'),
                                  value: _settings.isFa
                                      ? tr('lang_fa')
                                      : tr('lang_en'),
                                  onTap: _pickLanguage,
                                ),
                                SettingsRow(
                                  icon: Icons.contrast_rounded,
                                  title: tr('appearance'),
                                  value: _themeLabel,
                                  onTap: _pickTheme,
                                ),
                              ],
                            ),
                            const SettingsGap(),
                            SettingsLabel(tr('notifications')),
                            SettingsGroup(
                              chevron: chevron,
                              rows: [
                                SettingsRow(
                                  icon: Icons.notifications_active_outlined,
                                  title: tr('reminders'),
                                  subtitle:
                                      _settings.notificationsEnabled && !_osAllowed
                                      ? tr('notif_blocked')
                                      : tr('reminders_sub'),
                                  trailing: Switch(
                                    value: _settings.notificationsEnabled,
                                    onChanged: _toggleReminders,
                                  ),
                                  onTap: () {
                                    if (_settings.notificationsEnabled && !_osAllowed) {
                                      _toggleReminders(true);
                                    } else {
                                      _toggleReminders(!_settings.notificationsEnabled);
                                    }
                                  },
                                ),
                                SettingsRow(
                                  icon: Icons.alarm_rounded,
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
                                  icon: Icons.upload_file_rounded,
                                  title: tr('export_data'),
                                  subtitle: tr('export_data_sub'),
                                  onTap: _export,
                                ),
                                SettingsRow(
                                  icon: Icons.download_rounded,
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
                                  icon: Icons.system_update_alt_rounded,
                                  title: tr('check_update'),
                                  trailing: _checking
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : null,
                                  onTap: _checkUpdate,
                                ),
                                SettingsRow(
                                  icon: Icons.feedback_outlined,
                                  title: tr('feedback'),
                                  subtitle: tr('feedback_sub'),
                                  onTap: _sendFeedback,
                                ),
                              ],
                            ),
                            const SizedBox(height: 28),
                            Center(
                              child: Text(
                                _buildLine.isEmpty
                                    ? _versionLine
                                    : '$_versionLine\n$_buildLine',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: P.textDim,
                                  fontSize: 12,
                                  height: 1.5,
                                  fontFamily: 'inter',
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

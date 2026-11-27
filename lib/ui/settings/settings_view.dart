import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/reminder_scheduler.dart';
import 'package:package_info_plus/package_info_plus.dart';

// import '../../Routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/update_service.dart';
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
import '../../widgets/glass_panel.dart' show radiusFor;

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
                            _Group(
                              chevron: chevron,
                              rows: [
                                // Shown but disabled for now.
                                _Row(
                                  icon: Icons.person_outline_rounded,
                                  title: tr('account'),
                                  dimmed: true,
                                  onTap: () => _snack(tr('coming_soon')),
                                ),
                                _Row(
                                  icon: Icons.workspace_premium_outlined,
                                  title: tr('subscription'),
                                  dimmed: true,
                                  onTap: () => _snack(tr('coming_soon')),
                                ),
                              ],
                            ),
                            const _Gap(),
                            _Group(
                              chevron: chevron,
                              rows: [
                                _Row(
                                  icon: Icons.translate_rounded,
                                  title: tr('language'),
                                  value: _settings.isFa
                                      ? tr('lang_fa')
                                      : tr('lang_en'),
                                  onTap: _pickLanguage,
                                ),
                                _Row(
                                  icon: Icons.contrast_rounded,
                                  title: tr('appearance'),
                                  value: _themeLabel,
                                  onTap: _pickTheme,
                                ),
                              ],
                            ),
                            const _Gap(),
                            _Label(tr('notifications')),
                            _Group(
                              chevron: chevron,
                              rows: [
                                _Row(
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
                                _Row(
                                  icon: Icons.alarm_rounded,
                                  title: tr('test_alarm'),
                                  subtitle: tr('test_alarm_sub'),
                                  onTap: _testAlarm,
                                ),
                              ],
                            ),
                            const _Gap(),
                            _Label(tr('data')),
                            _Group(
                              chevron: chevron,
                              rows: [
                                _Row(
                                  icon: Icons.upload_file_rounded,
                                  title: tr('export_data'),
                                  subtitle: tr('export_data_sub'),
                                  onTap: _export,
                                ),
                                _Row(
                                  icon: Icons.download_rounded,
                                  title: tr('import_data'),
                                  subtitle: tr('import_data_sub'),
                                  onTap: _import,
                                ),
                              ],
                            ),
                            const _Gap(),
                            _Label(tr('about')),
                            _Group(
                              chevron: chevron,
                              rows: [
                                _Row(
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

class _Row {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Looks disabled (dimmed) but still reacts to taps.
  final bool dimmed;

  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.dimmed = false,
  });
}

class _Gap extends StatelessWidget {
  const _Gap();

  @override
  Widget build(BuildContext context) => const SizedBox(height: 20);
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Text(
        text,
        style: TextStyle(
          color: P.textSec,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Grouped rows: big radius outside, small radius between rows, 2px gaps.
class _Group extends StatelessWidget {
  final List<_Row> rows;
  final IconData chevron;

  const _Group({required this.rows, required this.chevron});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 2),
            child: _Tile(
              row: rows[i],
              chevron: chevron,
              radius: radiusFor(i == 0, i == rows.length - 1),
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final _Row row;
  final IconData chevron;
  final BorderRadius radius;

  const _Tile({required this.row, required this.chevron, required this.radius});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: row.dimmed ? 0.45 : 1,
      child: Material(
      color: P.surface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: row.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(row.icon, size: 22, color: P.textSec),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.title,
                        style: TextStyle(
                          color: P.text,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (row.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          row.subtitle!,
                          style: TextStyle(
                            color: P.textSec,
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (row.value != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    row.value!,
                    style: TextStyle(color: P.textSec, fontSize: 15),
                  ),
                ],
                if (row.trailing != null) ...[
                  const SizedBox(width: 8),
                  row.trailing!,
                ] else if (row.onTap != null && row.value != null ||
                    (row.onTap != null && row.subtitle == null)) ...[
                  const SizedBox(width: 4),
                  Icon(chevron, size: 22, color: P.textDim),
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

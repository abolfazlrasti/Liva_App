import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/settings/fx.dart';
import '../../core/theme/palette.dart';
import '../../widgets/glass_panel.dart';
import '../../widgets/liva_icons.dart';

/// Short name of the current mode (shown in the Settings row).
String fxPresetLabel(FxPreset p) => switch (p) {
  FxPreset.full => tr('fx_full'),
  FxPreset.balanced => tr('fx_balanced'),
  FxPreset.lite => tr('fx_lite'),
  FxPreset.custom => tr('fx_custom'),
};

/// "Animations" sheet (like Telegram's Power Saving): three ready-made
/// modes plus a switch for every effect.
Future<void> showAnimationsSheet(BuildContext context) {
  HapticFeedback.selectionClick();

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    elevation: 0,
    builder: (ctx) => Directionality(
      textDirection: AppSettings.instance.direction,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: GlassPanel(radius: 30, child: _AnimationsBody(ctx: ctx)),
        ),
      ),
    ),
  );
}

class _AnimationsBody extends StatelessWidget {
  final BuildContext ctx;

  const _AnimationsBody({required this.ctx});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final preset = settings.fxPreset;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('animations'),
                      style: TextStyle(
                        color: P.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: LivaIconView(
                      LivaIcons.close,
                      color: P.text,
                      size: 26,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 24),
              color: P.glassBorder,
            ),
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Modes ──────────────────────────────────────────
                    Row(
                      children: [
                        for (final p in const [
                          FxPreset.full,
                          FxPreset.balanced,
                          FxPreset.lite,
                        ]) ...[
                          if (p != FxPreset.full) const SizedBox(width: 8),
                          Expanded(
                            child: _ModeChip(
                              label: fxPresetLabel(p),
                              selected: preset == p,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                settings.setFxPreset(p);
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 10, 4, 14),
                      child: Text(
                        tr('fx_${preset.name}_sub'),
                        style: TextStyle(
                          color: P.textSec,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),

                    // ── Single effects ─────────────────────────────────
                    _FxSwitch(
                      title: tr('fx_glass'),
                      subtitle: tr('fx_glass_sub'),
                      value: settings.fxGlass,
                      onChanged: (v) => settings.setFx(glass: v),
                    ),
                    _FxSwitch(
                      title: tr('fx_nav'),
                      subtitle: tr('fx_nav_sub'),
                      value: settings.fxNav,
                      onChanged: (v) => settings.setFx(nav: v),
                    ),
                    _FxSwitch(
                      title: tr('fx_transitions'),
                      subtitle: tr('fx_transitions_sub'),
                      value: settings.fxTransitions,
                      onChanged: (v) => settings.setFx(transitions: v),
                    ),
                    _FxSwitch(
                      title: tr('fx_micro'),
                      subtitle: tr('fx_micro_sub'),
                      value: settings.fxMicro,
                      onChanged: (v) => settings.setFx(micro: v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? P.text : P.ov(0.07),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? P.onAccent : P.text,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _FxSwitch extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _FxSwitch({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: P.text,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: P.textSec,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

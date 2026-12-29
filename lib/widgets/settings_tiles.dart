import 'package:material_ui/material_ui.dart';

import '../core/theme/palette.dart';
import 'glass_panel.dart' show radiusFor;
import 'liva_icons.dart';

/// Building blocks of grouped settings lists (rows, groups, labels).
class SettingsRow {
  final LivaIcon icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Looks disabled (dimmed) but still reacts to taps.
  final bool dimmed;

  const SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.dimmed = false,
  });
}

class SettingsGap extends StatelessWidget {
  const SettingsGap({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(height: 20);
}

class SettingsLabel extends StatelessWidget {
  final String text;

  const SettingsLabel(this.text, {super.key});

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
class SettingsGroup extends StatelessWidget {
  final List<SettingsRow> rows;
  final LivaIcon chevron;

  const SettingsGroup({super.key, required this.rows, required this.chevron});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 2),
            child: SettingsTile(
              row: rows[i],
              chevron: chevron,
              radius: radiusFor(i == 0, i == rows.length - 1),
            ),
          ),
      ],
    );
  }
}

class SettingsTile extends StatelessWidget {
  final SettingsRow row;
  final LivaIcon chevron;
  final BorderRadius radius;

  const SettingsTile({
    super.key,
    required this.row,
    required this.chevron,
    required this.radius,
  });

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
                  LivaIconView(row.icon, size: 22, color: P.textSec),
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
                    LivaIconView(chevron, size: 22, color: P.textDim),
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

import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings.dart';
import '../core/theme/palette.dart';
import 'glass_panel.dart' show radiusFor;
import 'liva_icons.dart';

/// Page frame of the detail pages (Activity details, Deadline details):
/// round back button + title on top, scrolling content, actions at the
/// bottom. Both detail pages use it so they look identical.
class DetailScaffold extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget actions;

  const DetailScaffold({
    super.key,
    required this.title,
    required this.children,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    final isFa = AppSettings.instance.isFa;

    return Scaffold(
      backgroundColor: P.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
              child: SizedBox(
                height: 48,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 56),
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: P.text,
                        ),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        style: IconButton.styleFrom(
                          backgroundColor: P.surface,
                          foregroundColor: P.text,
                          fixedSize: const Size(44, 44),
                          shape: CircleBorder(
                            side: BorderSide(color: P.ov(0.08)),
                          ),
                        ),
                        icon: LivaIconView(
                          isFa
                              ? LivaIcons.chevronRight
                              : LivaIcons.chevronLeft,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 14 + bottom),
              child: actions,
            ),
          ],
        ),
      ),
    );
  }
}

/// Card at the top: icon + title and a big status line (days left, ...).
class DetailSummary extends StatelessWidget {
  final LivaIcon icon;
  final String title;
  final String? headline;
  final bool urgent;

  /// Shown instead of [headline] styling when a task is already done.
  const DetailSummary({
    super.key,
    required this.icon,
    required this.title,
    this.headline,
    this.urgent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: P.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: P.ov(0.08)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: P.raised,
                  shape: BoxShape.circle,
                ),
                child: LivaIconView(icon, color: P.text, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: P.text,
                  ),
                ),
              ),
            ],
          ),
          if (headline != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24),
              decoration: BoxDecoration(
                color: urgent ? P.red.withValues(alpha: 0.12) : P.raised,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                headline!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: urgent ? P.red : P.text,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class DetailSectionLabel extends StatelessWidget {
  final String text;

  const DetailSectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: P.text,
        ),
      ),
    );
  }
}

class InfoItem {
  final String label;
  final String value;
  final bool dim;

  const InfoItem(this.label, this.value, {this.dim = false});
}

/// Grouped read-only rows, same look as the rows of the "new" forms.
class InfoGroup extends StatelessWidget {
  final List<InfoItem> items;

  const InfoGroup({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
              decoration: BoxDecoration(
                color: P.field,
                borderRadius: radiusFor(i == 0, i == items.length - 1),
              ),
              child: Row(
                children: [
                  Text(
                    items[i].label,
                    style: TextStyle(fontSize: 15.5, color: P.text),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      items[i].value,
                      textAlign: TextAlign.end,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        color: items[i].dim ? P.textDim : P.textSec,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class DetailNote extends StatelessWidget {
  final String text;
  final bool empty;

  const DetailNote({super.key, required this.text, required this.empty});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
      decoration: BoxDecoration(
        color: P.field,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14.5,
          height: 1.8,
          color: empty ? P.textDim : P.text,
        ),
      ),
    );
  }
}

/// Primary action (Done / Undo) with Edit and Delete underneath.
class DetailActions extends StatelessWidget {
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String editLabel;
  final VoidCallback onEdit;
  final String deleteLabel;
  final VoidCallback onDelete;

  const DetailActions({
    super.key,
    required this.primaryLabel,
    required this.onPrimary,
    required this.editLabel,
    required this.onEdit,
    required this.deleteLabel,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
            onPressed: onPrimary,
            style: FilledButton.styleFrom(
              backgroundColor: P.text,
              foregroundColor: P.onAccent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(27),
              ),
            ),
            child: Text(
              primaryLabel,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ActionButton(
                label: editLabel,
                icon: LivaIcons.edit,
                color: P.surface,
                foreground: P.text,
                onTap: onEdit,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                label: deleteLabel,
                icon: LivaIcons.trash,
                color: P.red.withValues(alpha: 0.16),
                foreground: P.red,
                onTap: onDelete,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final String label;
  final LivaIcon icon;
  final Color color;
  final Color foreground;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              LivaIconView(icon, size: 20, color: foreground),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

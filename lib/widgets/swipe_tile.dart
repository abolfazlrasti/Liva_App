import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings.dart';
import '../core/theme/palette.dart';

/// The swipe behaviour every list uses (activities, deadlines, shopping,
/// transactions):
///   • swipe RIGHT  → delete (red, trash icon on the left)
///   • swipe LEFT   → tick / un-tick (check icon on the right)
/// The row always springs back; the page decides what happens (e.g. asks
/// for confirmation before deleting).
class SwipeTile extends StatefulWidget {
  final String id;
  final Widget child;
  final VoidCallback onDelete;

  /// When null the row can only be swiped right (delete).
  final VoidCallback? onToggle;

  /// Shows an "undo" icon instead of a check on the left swipe.
  final bool done;

  final double radius;

  /// Collapses and fades the row before [onDelete] runs. Use it when the
  /// delete happens immediately (no confirmation dialog).
  final bool animateRemoval;

  const SwipeTile({
    super.key,
    required this.id,
    required this.child,
    required this.onDelete,
    this.onToggle,
    this.done = false,
    this.radius = 16,
    this.animateRemoval = false,
  });

  @override
  State<SwipeTile> createState() => _SwipeTileState();
}

class _SwipeTileState extends State<SwipeTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final Animation<double> _size = CurvedAnimation(
    parent: _c,
    curve: Curves.easeInOutCubic,
  );
  bool _removing = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (!widget.animateRemoval) {
      widget.onDelete();
      return;
    }
    if (_removing) return;
    _removing = true;
    await _c.reverse();
    if (!mounted) return;
    widget.onDelete();
    // Still here (e.g. the delete was refused): show the row again.
    if (mounted) {
      _removing = false;
      _c.value = 1;
    }
  }

  Widget _background({
    required Color color,
    required Color iconColor,
    required IconData icon,
    required Alignment alignment,
  }) {
    return Container(
      color: color,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Icon(icon, color: iconColor, size: 24),
    );
  }

  @override
  Widget build(BuildContext context) {
    final toggle = widget.onToggle;

    // Swipe directions are physical (right = delete) in both languages.
    return SizeTransition(
      sizeFactor: _size,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _c,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.radius),
            child: Dismissible(
              key: ValueKey('swipe_${widget.id}'),
              direction: toggle == null
                  ? DismissDirection.startToEnd
                  : DismissDirection.horizontal,
              confirmDismiss: (direction) async {
                HapticFeedback.mediumImpact();
                if (direction == DismissDirection.startToEnd) {
                  _delete();
                } else {
                  toggle?.call();
                }
                return false;
              },
              background: _background(
                color: P.red.withValues(alpha: 0.18),
                iconColor: P.red,
                icon: Icons.delete_outline_rounded,
                alignment: Alignment.centerLeft,
              ),
              secondaryBackground: toggle == null
                  ? null
                  : _background(
                      color: P.ov(0.10),
                      iconColor: P.text,
                      icon: widget.done ? Icons.undo_rounded : Icons.check_rounded,
                      alignment: Alignment.centerRight,
                    ),
              child: Directionality(
                textDirection: AppSettings.instance.direction,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

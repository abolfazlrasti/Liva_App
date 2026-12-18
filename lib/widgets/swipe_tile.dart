import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings.dart';
import '../core/theme/palette.dart';
import 'glass_panel.dart' show radiusFor;
import 'liva_icons.dart';

/// Tells a [SwipeTile] where it sits inside a grouped list, so it can round
/// only the outer corners (big) and keep the inner ones small, with a thin
/// gap between rows – the same look as the settings page.
class GroupSlot extends InheritedWidget {
  final bool first;
  final bool last;

  const GroupSlot({
    super.key,
    required this.first,
    required this.last,
    required super.child,
  });

  static GroupSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GroupSlot>();

  @override
  bool updateShouldNotify(GroupSlot old) =>
      first != old.first || last != old.last;
}

/// A column of rows that look like one grouped list.
class GroupedColumn extends StatelessWidget {
  static const double gap = 3;

  final List<Widget> children;

  const GroupedColumn({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i++)
          GroupSlot(
            first: i == 0,
            last: i == children.length - 1,
            child: children[i],
          ),
      ],
    );
  }
}

/// The swipe behaviour every list uses (activities, deadlines, shopping,
/// transactions):
///   • swipe RIGHT  → delete (red, trash icon on the left)
///   • swipe LEFT   → tick / un-tick (check icon on the right)
/// The row always springs back; the page decides what happens (e.g. asks
/// for confirmation before deleting).
///
/// Why this is not a [Dismissible]: Dismissible clips the coloured
/// background to a plain rectangle that ends exactly at the row's straight
/// edge. The row has rounded corners, so at each corner a sharp-edged
/// rectangle of colour stuck out. Here the background sits behind the row
/// as one rounded shape and is only cut where the (rounded) row covers it,
/// so the colour follows the row's corners smoothly.
class SwipeTile extends StatefulWidget {
  final String id;
  final Widget child;
  final VoidCallback onDelete;

  /// When null the row can only be swiped right (delete).
  final VoidCallback? onToggle;

  /// Shows an "undo" icon instead of a check on the left swipe.
  final bool done;

  /// Replaces the check on the left swipe with another (neutral) action
  /// icon, e.g. "edit" on a collection title.
  final LivaIcon? actionIcon;

  final double radius;

  /// Empty space under the row. It lives inside the removal animation, so it
  /// collapses together with the row.
  final double gap;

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
    this.actionIcon,
    this.radius = 16,
    this.gap = 0,
    this.animateRemoval = false,
  });

  @override
  State<SwipeTile> createState() => _SwipeTileState();
}

class _SwipeTileState extends State<SwipeTile> with TickerProviderStateMixin {
  // Same numbers Dismissible uses.
  static const double _openFraction = 0.4;
  static const double _flingVelocity = 700;

  // Collapse / fade used when a row is removed.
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

  // Horizontal slide of the row (physical pixels: + = right).
  late final AnimationController _move = AnimationController(vsync: this)
    ..addListener(_onMove);
  double _dx = 0;
  double _from = 0;
  double _to = 0;
  Curve _curve = Curves.linear;
  bool _locked = false;

  @override
  void didUpdateWidget(SwipeTile old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) {
      _move.stop();
      _dx = 0;
      _locked = false;
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _c.dispose();
    super.dispose();
  }

  void _onMove() {
    if (!mounted) return;
    setState(() {
      _dx = _from + (_to - _from) * _curve.transform(_move.value);
    });
  }

  Future<void> _slideTo(double target, int ms, Curve curve) {
    _from = _dx;
    _to = target;
    _curve = curve;
    _move.duration = Duration(milliseconds: ms);
    return _move.forward(from: 0);
  }

  double get _width => context.size?.width ?? MediaQuery.sizeOf(context).width;

  void _dragStart(DragStartDetails _) {
    if (_locked) return;
    _move.stop();
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (_locked) return;
    final w = _width;
    var next = _dx + d.delta.dx;
    final min = widget.onToggle == null ? 0.0 : -w;
    next = next.clamp(min, w).toDouble();
    if (next != _dx) setState(() => _dx = next);
  }

  void _dragEnd(DragEndDetails d) {
    if (_locked) return;
    if (_dx == 0) return;
    final dir = _dx.sign;
    final v = d.primaryVelocity ?? 0;
    final flungBack = v.abs() > _flingVelocity && v.sign != dir;
    final flung = v.abs() > _flingVelocity && v.sign == dir;
    final opened = _dx.abs() >= _width * _openFraction;

    if (!flungBack && (flung || opened)) {
      _trigger(dir);
    } else {
      _slideTo(0, 240, Curves.easeOutCubic);
    }
  }

  void _dragCancel() {
    if (_locked || _dx == 0) return;
    _slideTo(0, 240, Curves.easeOutCubic);
  }

  /// Slides the row out, runs the action, then lets the row spring back
  /// (the page decides whether the row really disappears).
  Future<void> _trigger(double dir) async {
    _locked = true;
    HapticFeedback.mediumImpact();
    await _slideTo(dir * _width, 170, Curves.easeOut);
    if (!mounted) return;
    if (dir > 0) {
      _delete();
    } else {
      widget.onToggle?.call();
    }
    await _slideTo(0, 280, Curves.easeOutCubic);
    if (mounted) _locked = false;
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
    required LivaIcon icon,
    required Alignment alignment,
  }) {
    return Container(
      color: color,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: LivaIconView(icon, color: iconColor, size: 24),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slot = GroupSlot.maybeOf(context);
    final radius = slot == null
        ? BorderRadius.circular(widget.radius)
        : radiusFor(slot.first, slot.last);
    final gap = slot == null
        ? widget.gap
        : (slot.last ? 0.0 : GroupedColumn.gap);

    final Widget background = _dx >= 0
        ? _background(
            color: P.red.withValues(alpha: 0.18),
            iconColor: P.red,
            icon: LivaIcons.trash,
            alignment: Alignment.centerLeft,
          )
        : _background(
            // Soft green for "done"; neutral for "undo" or a custom action.
            color: widget.done || widget.actionIcon != null
                ? P.ov(0.10)
                : P.green.withValues(alpha: 0.18),
            iconColor: widget.done || widget.actionIcon != null
                ? P.text
                : P.green,
            icon: widget.actionIcon ??
                (widget.done ? LivaIcons.undo : LivaIcons.check),
            alignment: Alignment.centerRight,
          );

    // Swipe directions are physical (right = delete) in both languages.
    return SizeTransition(
      sizeFactor: _size,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _c,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: GestureDetector(
              onHorizontalDragStart: _dragStart,
              onHorizontalDragUpdate: _dragUpdate,
              onHorizontalDragEnd: _dragEnd,
              onHorizontalDragCancel: _dragCancel,
              child: ClipRRect(
                borderRadius: radius,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (_dx != 0)
                      Positioned.fill(
                        // Coloured area = everything the rounded row does
                        // not cover, so it hugs the row's rounded corners.
                        child: ClipPath(
                          clipper: _UncoveredClipper(dx: _dx, radius: radius),
                          child: background,
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(_dx, 0),
                      child: ClipRRect(
                        borderRadius: radius,
                        child: Directionality(
                          textDirection: AppSettings.instance.direction,
                          child: widget.child,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clips to the whole tile minus the rounded row that has been moved by
/// [dx]. The row's shape is shrunk by 1px so the colour tucks slightly under
/// the row's edge – no hairline gap between them.
class _UncoveredClipper extends CustomClipper<Path> {
  final double dx;
  final BorderRadius radius;

  const _UncoveredClipper({required this.dx, required this.radius});

  @override
  Path getClip(Size size) {
    final whole = Path()..addRect(Offset.zero & size);
    final row = radius.toRRect(Offset(dx, 0) & size).deflate(1);
    return Path.combine(
      PathOperation.difference,
      whole,
      Path()..addRRect(row),
    );
  }

  @override
  bool shouldReclip(_UncoveredClipper old) =>
      old.dx != dx || old.radius != radius;
}

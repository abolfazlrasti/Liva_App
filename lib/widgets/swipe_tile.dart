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
  final int index;

  /// The row of this group that is being pulled right now, if any.
  final ValueNotifier<GroupPull?> pull;

  const GroupSlot({
    super.key,
    required this.first,
    required this.last,
    required this.index,
    required this.pull,
    required super.child,
  });

  static GroupSlot? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GroupSlot>();

  @override
  bool updateShouldNotify(GroupSlot old) =>
      first != old.first || last != old.last || index != old.index;
}

/// What a pulled row tells its neighbours: how far it drags them along and
/// how much their facing corners should round (0..1).
typedef GroupPull = ({int index, double tug, double round});

/// A column of rows that look like one grouped list.
class GroupedColumn extends StatefulWidget {
  static const double gap = 3;

  final List<Widget> children;

  const GroupedColumn({super.key, required this.children});

  @override
  State<GroupedColumn> createState() => _GroupedColumnState();
}

class _GroupedColumnState extends State<GroupedColumn> {
  final ValueNotifier<GroupPull?> _pull = ValueNotifier(null);

  @override
  void didUpdateWidget(GroupedColumn old) {
    super.didUpdateWidget(old);
    // Rows may have been removed or reordered mid-swipe.
    if (old.children.length != widget.children.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pull.value = null;
      });
    }
  }

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final children = widget.children;
    return Column(
      children: [
        for (var i = 0; i < children.length; i++)
          GroupSlot(
            first: i == 0,
            last: i == children.length - 1,
            index: i,
            pull: _pull,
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

  // Magnetic pull: the row first sticks to its place and only stretches a
  // little, then breaks free and catches up with the finger.
  static const double _breakAt = 72, _stickAt = 46, _stretch = 0.22;
  double _raw = 0;
  bool _free = false;
  late final AnimationController _pull = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..addListener(_applyPull);

  GroupSlot? _slot;

  /// Every change of [_dx] goes through here so the neighbours can react.
  void _setDx(double value) {
    setState(() => _dx = value);
    final slot = _slot;
    if (slot == null) return;
    // While stuck the neighbours are dragged along; once free they let go.
    final held = 1 - _pull.value.clamp(0.0, 1.0);
    slot.pull.value = value == 0
        ? null
        : (
            index: slot.index,
            tug: value * 0.35 * held,
            round: (value.abs() / (_breakAt * _stretch * 2)).clamp(0.0, 1.0),
          );
  }

  void _applyPull() {
    if (!mounted || _locked) return;
    final k = _free
        ? Curves.easeOutBack.transform(_pull.value)
        : Curves.easeInCubic.transform(_pull.value);
    final stuck = _raw * _stretch;
    _setDx(stuck + (_raw - stuck) * k);
  }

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
      _raw = 0;
      _free = false;
      _pull.value = 0;
      _locked = false;
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _pull.dispose();
    _c.dispose();
    super.dispose();
  }

  void _onMove() {
    if (!mounted) return;
    _setDx(_from + (_to - _from) * _curve.transform(_move.value));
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
    _free = _dx.abs() > _stickAt;
    _pull.value = _free ? 1 : 0;
    _raw = _free ? _dx : _dx / _stretch;
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (_locked) return;
    final w = _width;
    final min = widget.onToggle == null ? 0.0 : -w;
    _raw = (_raw + d.delta.dx).clamp(min, w).toDouble();
    if (!_free && _raw.abs() > _breakAt) {
      _free = true;
      HapticFeedback.mediumImpact();
      _pull.forward();
    } else if (_free && _raw.abs() < _stickAt) {
      _free = false;
      HapticFeedback.selectionClick();
      _pull.reverse();
    }
    _applyPull();
  }

  void _dragEnd(DragEndDetails d) {
    if (_locked) return;
    _pull.stop();
    if (_dx == 0) return;
    final dir = _dx.sign;
    final v = d.primaryVelocity ?? 0;
    final flungBack = v.abs() > _flingVelocity && v.sign != dir;
    final flung = v.abs() > _flingVelocity && v.sign == dir;
    final opened = _raw.abs() >= _width * _openFraction;

    if (!flungBack && (flung || opened)) {
      _trigger(dir);
    } else {
      _slideTo(0, 380, Curves.easeOutBack);
    }
  }

  void _dragCancel() {
    if (_locked || _dx == 0) return;
    _pull.stop();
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

  static const double _round = 24;

  /// The colour behind the row is its own rounded pill that stops short of
  /// the card, so no corner of either is ever cut.
  Widget _pill(double width) {
    final delete = _dx > 0;
    final neutral = !delete && (widget.done || widget.actionIcon != null);
    final color = delete ? P.red : (neutral ? P.text : P.green);
    final icon = delete
        ? LivaIcons.trash
        : widget.actionIcon ?? (widget.done ? LivaIcons.undo : LivaIcons.check);
    final armed =
        _raw.abs() >= MediaQuery.sizeOf(context).width * _openFraction;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: color.withValues(alpha: neutral ? 0.10 : 0.18),
        borderRadius: BorderRadius.circular(_round),
      ),
      alignment: Alignment.center,
      child: width < 30
          ? null
          : AnimatedScale(
              scale: armed ? 1.2 : 1,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              child: Opacity(
                opacity: ((width - 30) / 24).clamp(0.0, 1.0),
                child: LivaIconView(icon, color: color, size: 24),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slot = GroupSlot.maybeOf(context);
    _slot = slot;
    final radius = slot == null
        ? BorderRadius.circular(widget.radius)
        : radiusFor(slot.first, slot.last);
    final gap = slot == null
        ? widget.gap
        : (slot.last ? 0.0 : GroupedColumn.gap);
    const round = Radius.circular(_round);
    final pillWidth = (_dx.abs() - 6).clamp(0.0, double.infinity);
    final loose = (_dx.abs() / (_breakAt * _stretch * 2)).clamp(0.0, 1.0);

    Widget card(BorderRadius shape) => ClipRRect(
      borderRadius: shape,
      child: Directionality(
        textDirection: AppSettings.instance.direction,
        child: widget.child,
      ),
    );

    // A neighbour of the pulled row: tugged a little, facing corners rounded.
    Widget resting() {
      if (slot == null) return card(radius);
      return ValueListenableBuilder<GroupPull?>(
        valueListenable: slot.pull,
        builder: (context, pull, _) {
          final d = pull == null ? 0 : pull.index - slot.index;
          if (d.abs() != 1) return card(radius);
          final t = pull!.round;
          return Transform.translate(
            offset: Offset.zero,
            child: card(
              radius.copyWith(
                topLeft: d == -1 ? Radius.lerp(radius.topLeft, round, t) : null,
                topRight: d == -1
                    ? Radius.lerp(radius.topRight, round, t)
                    : null,
                bottomLeft: d == 1
                    ? Radius.lerp(radius.bottomLeft, round, t)
                    : null,
                bottomRight: d == 1
                    ? Radius.lerp(radius.bottomRight, round, t)
                    : null,
              ),
            ),
          );
        },
      );
    }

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
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (pillWidth > 0)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      left: _dx > 0 ? 0 : null,
                      right: _dx < 0 ? 0 : null,
                      child: _pill(pillWidth),
                    ),
                  Transform.translate(
                    offset: Offset(_dx, 0),
                    child: _dx == 0
                        ? resting()
                        : card(
                            BorderRadius.lerp(
                              radius,
                              const BorderRadius.all(round),
                              loose,
                            )!,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

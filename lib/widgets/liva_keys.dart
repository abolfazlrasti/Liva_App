import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings.dart';
import '../core/settings/fx.dart';
import '../core/theme/palette.dart';

const _fonts = ['Vazirmatn'];

/// Key face: sinks instantly, rounds into a softer shape, springs back.
class _Face extends StatefulWidget {
  const _Face({
    required this.down,
    required this.color,
    required this.radius,
    required this.child,
  });
  final bool down;
  final Color color;
  final BorderRadius radius;
  final Widget child;
  @override
  State<_Face> createState() => _FaceState();
}

class _FaceState extends State<_Face> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
  );
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 21,
  );

  @override
  void didUpdateWidget(_Face old) {
    super.didUpdateWidget(old);
    if (old.down == widget.down) return;
    if (widget.down) {
      _c.animateTo(
        1,
        duration: const Duration(milliseconds: 45),
        curve: Curves.easeOut,
      );
    } else {
      // Even the quickest tap shows a full press before springing back.
      _c.animateWith(SpringSimulation(_spring, 1, 0, 0));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: Center(child: widget.child),
    builder: (context, child) {
      final v = _c.value;
      final t = v.clamp(0.0, 1.0);
      return Transform.scale(
        scale: 1 - 0.07 * v,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Color.lerp(widget.color, P.raised, t),
            borderRadius: BorderRadius.lerp(
              widget.radius,
              BorderRadius.circular(24),
              t,
            ),
          ),
          child: child,
        ),
      );
    },
  );
}

/// Amount pad. When [collapsed] its keys are pulled, one after another, into a
/// round button at the bottom-left corner; [onExpand] brings them back.
class LivaNumpad extends StatefulWidget {
  const LivaNumpad({
    super.key,
    required this.onKey,
    required this.onExpand,
    this.collapsed = false,
  });

  /// A digit, '.' or 'backspace'.
  final ValueChanged<String> onKey;
  final VoidCallback onExpand;
  final bool collapsed;
  @override
  State<LivaNumpad> createState() => _LivaNumpadState();
}

class _LivaNumpadState extends State<LivaNumpad>
    with SingleTickerProviderStateMixin {
  static const double _button = 56;
  double get _row => 52 * _fit(context) + 6;
  double get _height => _row * 4;
  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', 'backspace'],
  ];
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Fx.d(520),
    value: widget.collapsed ? 1 : 0,
  );

  @override
  void didUpdateWidget(LivaNumpad old) {
    super.didUpdateWidget(old);
    if (old.collapsed != widget.collapsed) {
      widget.collapsed ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _key(int r, int c) {
    final v = _rows[r][c];
    const big = Radius.circular(28), small = Radius.circular(13);
    return _TypeKey(
      height: 52,
      gap: const EdgeInsets.all(3),
      repeat: v == 'backspace',
      onTap: () => widget.onKey(v),
      radius: BorderRadius.only(
        topLeft: r == 0 && c == 0 ? big : small,
        topRight: r == 0 && c == 2 ? big : small,
        bottomLeft: r == 3 && c == 0 ? big : small,
        bottomRight: r == 3 && c == 2 ? big : small,
      ),
      child: v == 'backspace'
          ? Icon(Icons.backspace_outlined, size: 22, color: P.text)
          : Text(
              AppSettings.instance.isFa && v != '.'
                  ? '۰۱۲۳۴۵۶۷۸۹'[int.parse(v)]
                  : v,
              style: TextStyle(
                color: P.text,
                fontSize: 23,
                fontWeight: FontWeight.w600,
                fontFamily: 'inter',
                fontFamilyFallback: _fonts,
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = box.maxWidth / 3;
          final corner = Offset(12 + _button / 2, _height - _button / 2);
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final h =
                  _height +
                  (_button + 4 - _height) * Curves.easeInOutCubic.transform(t);
              final pop = const Interval(
                0.55,
                1,
                curve: Curves.easeOutBack,
              ).transform(t);
              return SizedBox(
                height: h,
                width: box.maxWidth,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var r = 0; r < 4; r++)
                      for (var c = 0; c < 3; c++)
                        Positioned(
                          left: c * cell,
                          bottom: (3 - r) * _row,
                          width: cell,
                          height: _row,
                          child: () {
                            // Keys nearest the corner leave first; the rest trail behind.
                            final start = (c + (3 - r)) * 0.07;
                            final p = Interval(
                              start,
                              start + 0.62,
                              curve: Curves.easeInOutCubic,
                            ).transform(t);
                            final centre = Offset(
                              (c + 0.5) * cell,
                              (r + 0.5) * _row,
                            );
                            return IgnorePointer(
                              ignoring: widget.collapsed,
                              child: Opacity(
                                opacity: 1 - p * p * p,
                                child: Transform.translate(
                                  offset: (corner - centre) * p,
                                  child: Transform.scale(
                                    scale: 1 - 0.72 * p,
                                    child: _key(r, c),
                                  ),
                                ),
                              ),
                            );
                          }(),
                        ),
                    if (t > 0.55)
                      Positioned(
                        left: 12,
                        bottom: 0,
                        width: _button,
                        height: _button,
                        child: Transform.scale(
                          scale: pop,
                          child: _TypeKey(
                            height: _button,
                            gap: EdgeInsets.zero,
                            color: P.text,
                            radius: BorderRadius.circular(_button / 2),
                            onTap: widget.onExpand,
                            child: Icon(
                              Icons.dialpad_rounded,
                              size: 24,
                              color: P.onAccent,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );
}

/// Typing key: the whole cell (gaps included) is touchable, so there are no
/// dead zones, and a slightly moving finger still types on release.
class _TypeKey extends StatefulWidget {
  const _TypeKey({
    super.key,
    required this.child,
    required this.onTap,
    this.onHold,
    this.onSwipe,
    this.preview,
    this.color,
    this.repeat = false,
    this.height = 48,
    this.radius = const BorderRadius.all(Radius.circular(9)),
    this.gap = const EdgeInsets.symmetric(horizontal: 2.5, vertical: 4),
  });
  final double height;
  final BorderRadius radius;
  final EdgeInsets gap;
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onHold;
  final VoidCallback? onSwipe;
  final Widget? preview;
  final Color? color;
  final bool repeat;
  @override
  State<_TypeKey> createState() => _TypeKeyState();
}

class _TypeKeyState extends State<_TypeKey> {
  bool _down = false;
  bool _held = false;
  double _startX = 0;
  Timer? _delay;
  Timer? _repeat;

  void _cancelTimers() {
    _delay?.cancel();
    _repeat?.cancel();
  }

  void _press(PointerDownEvent e) {
    _cancelTimers();
    _held = false;
    _startX = e.position.dx;
    HapticFeedback.selectionClick();
    setState(() => _down = true);
    if (widget.repeat || widget.onHold != null) {
      _delay = Timer(const Duration(milliseconds: 350), () {
        _held = true;
        if (widget.repeat) {
          _repeat = Timer.periodic(
            const Duration(milliseconds: 60),
            (_) => widget.onTap(),
          );
        } else {
          HapticFeedback.mediumImpact();
          widget.onHold!();
        }
      });
    }
  }

  void _release(PointerUpEvent e) {
    _cancelTimers();
    setState(() => _down = false);
    if (_held) return;
    if (widget.onSwipe != null && (e.position.dx - _startX).abs() > 40) {
      widget.onSwipe!();
    } else {
      widget.onTap();
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: _press,
    onPointerUp: _release,
    onPointerCancel: (_) {
      _cancelTimers();
      setState(() => _down = false);
    },
    child: Padding(
      padding: widget.gap,
      child: SizedBox(
        height: widget.height * _fit(context),
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            _Face(
              down: _down,
              color: widget.color ?? P.field,
              radius: widget.radius,
              child: widget.child,
            ),
            if (_down && widget.preview != null)
              Positioned(
                left: -6,
                right: -6,
                bottom: 52,
                height: 56,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: P.raised,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(child: widget.preview),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Persian and English, letters only, laid out like SwiftKey.
class LivaKeyboard extends StatefulWidget {
  const LivaKeyboard({
    super.key,
    required this.controller,
    required this.onDone,
  });
  final TextEditingController controller;
  final VoidCallback onDone;
  @override
  State<LivaKeyboard> createState() => _LivaKeyboardState();
}

class _LivaKeyboardState extends State<LivaKeyboard> {
  late bool _fa = AppSettings.instance.isFa;
  bool _shift = false;
  // 11 keys at most per row keeps Persian keys wide enough.
  static const _faRows = ['ضصثقفغعهخحج', 'شسیبلاتنمکگ', 'ظطژزرذدپوچ'];
  static const _enRows = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
  static const _alt = {'ا': 'آ', 'ی': 'ئ', 'و': 'ؤ', 'ه': 'ة', 'د': 'ء'};

  void _edit(String insert, {bool delete = false}) {
    final v = widget.controller.value;
    final s = v.selection.isValid
        ? v.selection
        : TextSelection.collapsed(offset: v.text.length);
    var before = v.text.substring(0, s.start);
    if (delete && s.isCollapsed) {
      before = before.characters.skipLast(1).toString();
    }
    widget.controller.value = TextEditingValue(
      text: '$before$insert${v.text.substring(s.end)}',
      selection: TextSelection.collapsed(offset: before.length + insert.length),
    );
  }

  void _switch() => setState(() {
    _fa = !_fa;
    _shift = false;
  });

  Widget _label(String s, {double? size, Color? color}) => Text(
    s,
    style: TextStyle(
      color: color ?? P.text,
      fontSize: size ?? (_fa ? 21 : 24),
      height: 1.2,
      fontWeight: FontWeight.w400,
      fontFamily: _fa ? 'Vazirmatn' : 'inter',
      fontFamilyFallback: _fonts,
    ),
  );

  Widget _letter(String ch) {
    final out = !_fa && _shift ? ch.toUpperCase() : ch;
    final alt = _alt[ch];
    return Expanded(
      flex: 2,
      child: _TypeKey(
        key: ValueKey(ch),
        preview: _label(out, size: 28),
        onTap: () {
          _edit(out);
          if (_shift) setState(() => _shift = false);
        },
        onHold: alt == null ? null : () => _edit(alt),
        child: _label(out),
      ),
    );
  }

  Widget _action(
    int flex,
    String id,
    Widget child,
    VoidCallback onTap, {
    Color? color,
    bool repeat = false,
    VoidCallback? onSwipe,
  }) => Expanded(
    flex: flex,
    child: _TypeKey(
      key: ValueKey(id),
      color: color,
      repeat: repeat,
      onSwipe: onSwipe,
      onTap: onTap,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final rows = _fa ? _faRows : _enRows;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [for (final c in rows[0].split('')) _letter(c)]),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: _fa ? 0 : 18),
              child: Row(
                children: [for (final c in rows[1].split('')) _letter(c)],
              ),
            ),
            Row(
              children: [
                if (!_fa) ...[
                  _action(
                    3,
                    'shift',
                    Icon(
                      Icons.arrow_upward_rounded,
                      size: 22,
                      color: _shift ? P.onAccent : P.text,
                    ),
                    () => setState(() => _shift = !_shift),
                    color: _shift ? P.text : null,
                  ),
                  const SizedBox(width: 6),
                ],
                for (final c in rows[2].split('')) _letter(c),
                if (!_fa) const SizedBox(width: 6),
                _action(
                  3,
                  'delete',
                  Icon(Icons.backspace_outlined, size: 21, color: P.text),
                  () => _edit('', delete: true),
                  repeat: true,
                ),
              ],
            ),
            Row(
              children: [
                _action(
                  3,
                  'lang',
                  _label(_fa ? 'EN' : 'فا', size: 15),
                  _switch,
                ),
                _action(
                  2,
                  'comma',
                  _label(_fa ? '،' : ',', size: 21),
                  () => _edit(_fa ? '،' : ','),
                ),
                if (_fa)
                  _action(
                    2,
                    'zwnj',
                    _label('نیم', size: 12),
                    () => _edit('\u200c'),
                  ),
                _action(
                  _fa ? 8 : 10,
                  'space',
                  _label(
                    _fa ? '‹  فارسی  ›' : '‹  English  ›',
                    size: 14,
                    color: P.textSec,
                  ),
                  () => _edit(' '),
                  onSwipe: _switch,
                ),
                _action(2, 'dot', _label('.', size: 21), () => _edit('.')),
                _action(
                  3,
                  'done',
                  Icon(Icons.check_rounded, size: 23, color: P.onAccent),
                  widget.onDone,
                  color: P.text,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 1 on tall phones, smaller keys on short ones.
double _fit(BuildContext context) =>
    (MediaQuery.sizeOf(context).height / 840).clamp(0.78, 1.0);

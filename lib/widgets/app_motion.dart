import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings.dart';
import '../core/settings/fx.dart';

/// Small shared animations. Everything is short (≤ 320 ms), uses a single
/// controller and avoids heavy effects, so the app stays light.

/// Detail pages slide in from the "end" side (right in English, left in
/// Persian) with a soft fade, instead of the default platform transition.
class SlideFadeRoute<T> extends PageRouteBuilder<T> {
  SlideFadeRoute({required WidgetBuilder builder})
    : super(
        transitionDuration: Duration(milliseconds: Fx.transitions ? 320 : 200),
        reverseTransitionDuration: Duration(
          milliseconds: Fx.transitions ? 260 : 170,
        ),
        pageBuilder: (context, _, _) => builder(context),
        transitionsBuilder: (context, animation, secondary, child) {
          final dx = AppSettings.instance.isFa ? -1.0 : 1.0;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(0.12 * dx, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      );
}

/// Shrinks slightly while a finger is down (does not steal the tap).
class PressScale extends StatefulWidget {
  final Widget child;
  final double scale;

  const PressScale({super.key, required this.child, this.scale = 0.97});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale>
    with SingleTickerProviderStateMixin {
  // 0 = resting, 1 = fully pressed; unbounded so the release can overshoot.
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
  );

  void _press() {
    if (Fx.micro) _c.animateTo(1, duration: Fx.d(70), curve: Curves.easeOut);
  }

  void _release() {
    if (!Fx.micro) return;
    _c.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 420, damping: 20),
        1,
        0,
        0,
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _press(),
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) => Transform.scale(
          scale: 1 - (1 - widget.scale) * 1.6 * _c.value,
          child: child,
        ),
      ),
    );
  }
}

/// Fades and rises a little the first time it appears.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final double dy;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 380),
    this.dy = 14,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      // Light mode: a plain short fade, no slide.
      duration: Fx.micro ? duration : const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, Fx.micro ? (1 - t) * dy : 0),
          child: child,
        ),
      ),
    );
  }
}

/// Check mark that pops in / out inside a checkbox.
Widget popCheck(bool show, Widget icon) {
  return AnimatedSwitcher(
    duration: Fx.d(170),
    switchInCurve: Curves.easeOutBack,
    switchOutCurve: Curves.easeIn,
    transitionBuilder: (child, animation) =>
        ScaleTransition(scale: animation, child: child),
    child: show
        ? KeyedSubtree(key: const ValueKey('on'), child: icon)
        : const SizedBox.shrink(key: ValueKey('off')),
  );
}

/// Light haptic + pop used by toggles.
void tick() => HapticFeedback.selectionClick();

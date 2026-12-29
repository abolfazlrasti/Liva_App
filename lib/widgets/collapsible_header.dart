import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Wrap a page body with [HeaderCollapse] and its top bar with
/// [CollapsibleHeader]: scrolling down hides the bar, scrolling up brings it
/// back (like the new X app).
class HeaderCollapse extends StatefulWidget {
  final Widget child;

  const HeaderCollapse({super.key, required this.child});

  @override
  State<HeaderCollapse> createState() => _HeaderCollapseState();
}

class _HeaderCollapseState extends State<HeaderCollapse>
    with SingleTickerProviderStateMixin {
  static const double _range = 80; // px of scrolling for a full hide

  /// Current scroll offset of the page body (0 = at the very top). The glass
  /// of [BlurHeader] fades in with it, like the iOS large-title bar.
  final ValueNotifier<double> _scrollY = ValueNotifier<double>(0);
  late final AnimationController _hide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );

  @override
  void dispose() {
    _scrollY.dispose();
    _hide.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;

    final y = n.metrics.pixels < 0 ? 0.0 : n.metrics.pixels;
    if (_scrollY.value != y) _scrollY.value = y;

    if (n is ScrollUpdateNotification) {
      final m = n.metrics;
      if (m.pixels <= 8) {
        if (_hide.value != 0) _hide.value = 0;
      } else if (m.pixels <= m.maxScrollExtent && m.maxScrollExtent >= _range) {
        // Ignore the bounce past the end of the list.
        final delta = n.scrollDelta ?? 0;
        _hide.value = (_hide.value + delta / _range).clamp(0.0, 1.0);
      }
    } else if (n is ScrollEndNotification) {
      final target = _hide.value > 0.5 ? 1.0 : 0.0;
      if (_hide.value != target) {
        _hide.animateTo(target, curve: Curves.easeOutCubic);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return _HeaderScope(
      hide: _hide,
      scrollY: _scrollY,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          final m = n.metrics;
          if (n.depth == 0 &&
              m.axis == Axis.vertical &&
              (m.pixels <= 8 || m.maxScrollExtent < _range)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _hide.value = 0;
              _scrollY.value = m.pixels < 0 ? 0 : m.pixels;
            });
          }
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Read access to the page's scroll offset (null when the page has no
/// [HeaderCollapse]).
abstract final class HeaderScroll {
  static ValueListenable<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HeaderScope>()?.scrollY;
}

class _HeaderScope extends InheritedWidget {
  final Animation<double> hide;
  final ValueListenable<double> scrollY;

  const _HeaderScope({
    required this.hide,
    required this.scrollY,
    required super.child,
  });

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HeaderScope>()?.hide;

  @override
  bool updateShouldNotify(_HeaderScope old) =>
      hide != old.hide || scrollY != old.scrollY;
}

class CollapsibleHeader extends StatelessWidget {
  final Widget child;

  const CollapsibleHeader({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final hide = _HeaderScope.maybeOf(context);
    if (hide == null) return child;

    return AnimatedBuilder(
      animation: hide,
      child: child,
      builder: (context, child) {
        return IgnorePointer(
          ignoring: hide.value > 0.95,
          child: FractionalTranslation(
            translation: Offset(0, -hide.value),
            child: Opacity(opacity: 1 - hide.value * 0.6, child: child),
          ),
        );
      },
    );
  }
}

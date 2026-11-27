import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/theme/palette.dart';

/// Reports the size of its child after each layout.
class MeasureSize extends StatefulWidget {
  final Widget child;
  final ValueChanged<Size> onChange;

  const MeasureSize({super.key, required this.child, required this.onChange});

  @override
  State<MeasureSize> createState() => _MeasureSizeState();
}

class _MeasureSizeState extends State<MeasureSize> {
  final GlobalKey _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) widget.onChange(box.size);
    });
    return KeyedSubtree(key: _key, child: widget.child);
  }
}

/// Translucent blurred header: the page content scrolls beneath it.
class BlurHeader extends StatelessWidget {
  final Widget child;
  final Color? color;

  const BlurHeader({super.key, required this.child, this.color});

  static const double _band = 12;

  Widget _fade(Color c, {
    required double bottom,
    required double sigma,
    required double from,
    required double to,
  }) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      height: _band,
      child: IgnorePointer(
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [c.withValues(alpha: from), c.withValues(alpha: to)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = color ?? P.bg;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: ColoredBox(color: c.withValues(alpha: 0.72)),
              ),
            ),
          ),
        ),
        _fade(c, bottom: -_band, sigma: 8, from: 0.72, to: 0.36),
        _fade(c, bottom: -_band * 2, sigma: 3, from: 0.36, to: 0.0),
        child,
      ],
    );
  }
}

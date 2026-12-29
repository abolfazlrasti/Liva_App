import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings.dart';
import '../core/settings/fx.dart';

/// 0 = no sheet, 1 = sheet fully open.
/// Navigationbarview listens to this to scale the page behind the sheet.
final ValueNotifier<double> iosSheetProgress = ValueNotifier(0);

/// The curve iOS uses for modal sheets: it leaves fast and settles softly.
const Curve kIosSheetCurve = Cubic(0.32, 0.72, 0, 1);

/// Closing mirrors opening (fast start, soft landing at the bottom).
final Curve kIosSheetReverseCurve = kIosSheetCurve.flipped;

double _progressFor(Animation<double> anim) {
  final curve = anim.status == AnimationStatus.reverse
      ? kIosSheetReverseCurve
      : kIosSheetCurve;
  return curve.transform(anim.value.clamp(0.0, 1.0).toDouble());
}

/// Opens [child] as an iOS-style sheet: slides up from the bottom, the page
/// behind scales back with rounded corners.
Future<T?> showIosSheet<T>(
  BuildContext context,
  Widget child, {
  Color? backgroundColor,
}) {
  final route = PageRouteBuilder<T>(
    opaque: false,
    barrierDismissible: true,
    barrierColor: Colors.black38,
    // Transitions off: a plain, quick slide-up (no spring, page behind stays).
    transitionDuration: Duration(milliseconds: Fx.transitions ? 460 : 240),
    reverseTransitionDuration: Duration(
      milliseconds: Fx.transitions ? 360 : 200,
    ),
    pageBuilder: (context, _, _) {
      final top = MediaQuery.paddingOf(context).top;
      // Every sheet gets the same environment: layout direction of the app
      // language, a Material ancestor (ink / text fields need one) and its
      // own English localizations (the app only ships the default ones).
      Widget content = Localizations(
        locale: const Locale('en'),
        delegates: const [
          DefaultWidgetsLocalizations.delegate,
          DefaultMaterialLocalizations.delegate,
        ],
        // Localizations forces LTR for English, so the app's layout
        // direction must be applied INSIDE it.
        child: Directionality(
          textDirection: AppSettings.instance.direction,
          child: Material(type: MaterialType.transparency, child: child),
        ),
      );
      if (backgroundColor != null) {
        content = ColoredBox(color: backgroundColor, child: content);
      }
      return Padding(
        padding: EdgeInsets.only(top: top + 12),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: content,
          ),
        ),
      );
    },
    transitionsBuilder: (context, animation, _, child) {
      // The sheet is painted once into its own layer, then only moved:
      // sliding it costs almost nothing, even for a long form.
      return AnimatedBuilder(
        animation: animation,
        child: RepaintBoundary(child: child),
        builder: (context, cached) {
          final t = _progressFor(animation);
          return FractionalTranslation(
            translation: Offset(0, 1 - t),
            child: cached,
          );
        },
      );
    },
  );

  final future = Navigator.of(context).push<T>(route);

  // Hook the page behind into the route's animation. It uses the same curve
  // as the sheet, so the two always move together.
  // (Skipped when transitions are off: the page behind stays untouched.)
  if (!Fx.transitions) return future;
  final anim = route.animation!;
  void tick() => iosSheetProgress.value = _progressFor(anim);
  void status(AnimationStatus s) {
    if (s == AnimationStatus.dismissed) {
      anim.removeListener(tick);
      anim.removeStatusListener(status);
      iosSheetProgress.value = 0;
    }
  }

  anim.addListener(tick);
  anim.addStatusListener(status);

  return future;
}

/// Paints the four outside corners of a rounded rectangle in [color].
/// Drawn on top of the page behind a sheet so its corners are always round,
/// even when the page contains blurred (BackdropFilter) layers that ignore
/// a normal clip.
class SheetCornerMask extends StatelessWidget {
  final double radius;
  final Color color;

  const SheetCornerMask({super.key, required this.radius, required this.color});

  @override
  Widget build(BuildContext context) {
    if (radius <= 0.5) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _CornerMaskPainter(radius, color),
      ),
    );
  }
}

class _CornerMaskPainter extends CustomPainter {
  final double radius;
  final Color color;

  const _CornerMaskPainter(this.radius, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = Path()..addRect(rect.inflate(4));
    final inner = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, inner),
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_CornerMaskPainter old) =>
      old.radius != radius || old.color != color;
}

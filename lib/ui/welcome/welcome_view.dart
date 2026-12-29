import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../navigation/navigation_bar.dart';
import '../../widgets/liva_icons.dart';

/// Shown once, the first time the app is opened after install.
/// Top: app bar with "Welcome". Middle: dashboard preview with the word
/// "Liva" over its lower half (see [_DepthHero]). Bottom: Start.
class WelcomeView extends StatelessWidget {
  const WelcomeView({super.key});

  Future<void> _start(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final navigator = Navigator.of(context);
    await AppSettings.instance.markWelcomeSeen();
    navigator.pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => const Navigationbarview(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewPadding.bottom;
    final width = MediaQuery.of(context).size.width;
    final peekWidth = (width * 0.78).clamp(240.0, 340.0);
    final peekHeight = peekWidth * 0.95;

    return Scaffold(
      backgroundColor: P.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // App bar
            SizedBox(
              height: 56,
              child: Center(
                child: Text(
                  tr('welcome'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: P.textSec,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),

            // Dashboard preview (behind) + "Liva" (in front, over its lower half)
            _Rise(
              duration: const Duration(milliseconds: 800),
              dy: 24,
              child: _DepthHero(peekWidth: peekWidth, peekHeight: peekHeight),
            ),

            const Spacer(),

            // Start
            _Rise(
              duration: const Duration(milliseconds: 1000),
              dy: 10,
              child: Padding(
                padding: EdgeInsets.fromLTRB(28, 0, 28, 22 + bottom),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: () => _start(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: P.text,
                      foregroundColor: P.onAccent,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      tr('start'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The dashboard preview sits in the back; the word "Liva" is in front and
/// covers the lower part of the preview. A soft shadow on the border between
/// the two makes the preview look pushed back, half hidden under the word.
class _DepthHero extends StatelessWidget {
  final double peekWidth;
  final double peekHeight;

  const _DepthHero({required this.peekWidth, required this.peekHeight});

  /// How far the word climbs onto the picture.
  static const double _overlap = 34;

  /// Height of the soft shadow band at the bottom of the picture.
  static const double _shadowHeight = 130;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        // Back layer: the preview
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(
            child: SizedBox(
              width: peekWidth,
              height: peekHeight,
              child: const _DashboardPeek(),
            ),
          ),
        ),

        // Middle layer: soft shadow where the picture goes under the word
        Positioned(
          top: peekHeight - _shadowHeight,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Container(
                width: peekWidth,
                height: _shadowHeight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      P.bg.withValues(alpha: 0),
                      P.bg.withValues(alpha: 0.55),
                      P.bg.withValues(alpha: 0.95),
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Front layer: Liva + slogan (this child also decides the height)
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: peekHeight - _overlap),
            Text(
              'Liva',
              style: TextStyle(
                fontFamily: 'inter',
                fontFamilyFallback: const ['Vazirmatn'],
                fontSize: 52,
                height: 1.1,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.5,
                color: P.text,
                // Soft halo that separates the word from the picture
                shadows: [
                  Shadow(color: P.bg.withValues(alpha: 0.95), blurRadius: 24),
                  Shadow(
                    color: P.bg.withValues(alpha: 0.8),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr('slogan'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: P.textSec,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Fade + rise on first show.
class _Rise extends StatelessWidget {
  final Widget child;
  final Duration duration;
  final double dy;

  const _Rise({required this.child, required this.duration, required this.dy});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * dy),
          child: child,
        ),
      ),
    );
  }
}

/// A miniature of the Dashboard page, cut in half and fading out.
/// Drawn with widgets (not an image) so it follows light / dark and language.
class _DashboardPeek extends StatelessWidget {
  const _DashboardPeek();

  Widget _bar(double width, {double height = 10, Color? color}) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color ?? P.ov(0.12),
      borderRadius: BorderRadius.circular(height / 2),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 12),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: P.text,
      ),
    ),
  );

  Widget _task(double barWidth, {bool done = false, Color? box}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: done ? P.text : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: done ? P.text : (box ?? P.textDim),
              width: 1.8,
            ),
          ),
          child: done
              ? LivaIconView(LivaIcons.check, size: 14, color: P.onAccent)
              : null,
        ),
        const SizedBox(width: 12),
        _bar(barWidth, height: 11),
      ],
    ),
  );

  Widget _deadline(double barWidth, Color stripe) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: P.field,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 22,
            decoration: BoxDecoration(
              color: stripe,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          _bar(barWidth, height: 11),
          const Spacer(),
          _bar(44, height: 9),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('dash_title'),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: P.text,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _bar(130, height: 9),
                  ],
                ),
              ),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: P.ov(0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ],
          ),
          _label(tr('dash_today')),
          _task(150, done: true),
          _task(190, box: const Color(0xFFFBBF24)),
          _task(120),
          _label(tr('dash_deadlines')),
          _deadline(110, P.red),
          _deadline(140, const Color(0xFFFBBF24)),
          _label(tr('dash_finance')),
          _bar(170, height: 22),
          const SizedBox(height: 10),
          _bar(110, height: 9),
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: P.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: P.light
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Colors.white, Colors.transparent],
            stops: [0, 0.72, 1],
          ).createShader(rect),
          child: FittedBox(
            fit: BoxFit.fitWidth,
            alignment: Alignment.topCenter,
            child: SizedBox(width: 320, child: content),
          ),
        ),
      ),
    );
  }
}

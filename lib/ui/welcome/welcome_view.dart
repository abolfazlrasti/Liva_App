import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../navigation/navigation_bar.dart';

/// Shown once, the first time the app is opened after install.
/// Top: app bar with "Welcome" and the upper half of the dashboard.
/// Middle: Liva + slogan. Bottom: Start.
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
    final peekWidth = (width * 0.62).clamp(200.0, 270.0);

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

            // Upper half of the dashboard (small)
            _Rise(
              duration: const Duration(milliseconds: 700),
              dy: 30,
              child: SizedBox(
                width: peekWidth,
                height: peekWidth * 0.82,
                child: const _DashboardPeek(),
              ),
            ),

            // Brand
            const SizedBox(height: 34),
            _Rise(
              duration: const Duration(milliseconds: 850),
              dy: 16,
              child: Column(
                children: [
                  Text(
                    'Liva',
                    style: TextStyle(
                      fontFamily: 'inter',
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                      color: P.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr('slogan'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14.5, color: P.textSec),
                  ),
                ],
              ),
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
        child: Transform.translate(offset: Offset(0, (1 - t) * dy), child: child),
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
            border: Border.all(color: done ? P.text : (box ?? P.textDim), width: 1.8),
          ),
          child: done
              ? Icon(Icons.check_rounded, size: 14, color: P.onAccent)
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
            stops: [0, 0.5, 1],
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

import 'package:material_ui/material_ui.dart';

import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/liva_icons.dart';

/// Shared Liva building blocks for the money screens.
abstract final class MoneyIcons {
  static const loan = LivaIcon('loan');
  static const message = LivaIcon('message');
  static const goal = LivaIcon('goal');
  static const cycle = LivaIcon('cycle');
  static const insight = LivaIcon('insight');
}

Color get cardColor => P.light ? Colors.white : P.surface;

class MoneyPage extends StatelessWidget {
  const MoneyPage({
    super.key,
    required this.title,
    required this.children,
    this.action,
    this.onAction,
  });
  final String title;
  final List<Widget> children;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: AppSettings.instance.direction,
    child: Scaffold(
      backgroundColor: P.bg,
      appBar: AppBar(
        backgroundColor: P.bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: P.text,
        centerTitle: true,
        title: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: children,
      ),
      bottomNavigationBar: action == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: PillButton(action!, onAction!),
              ),
            ),
    ),
  );
}

class MoneyCard extends StatelessWidget {
  const MoneyCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
  });
  final Widget child;
  final VoidCallback? onTap, onLongPress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: cardColor,
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: const EdgeInsets.all(18), child: child),
      ),
    ),
  );
}

/// Big centred figure, like the total balance.
class HeroFigure extends StatelessWidget {
  const HeroFigure(this.label, this.value, {super.key, this.hint});
  final String label, value;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 18, 0, 26),
    child: Column(
      children: [
        Text(label, style: TextStyle(color: P.textSec, fontSize: 13)),
        const SizedBox(height: 8),
        FittedBox(
          child: Text(
            value,
            style: TextStyle(
              color: P.text,
              fontSize: 34,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (hint != null)
          Text(hint!, style: TextStyle(color: P.textSec, fontSize: 12.5)),
      ],
    ),
  );
}

class Ring extends StatelessWidget {
  const Ring(this.value, {super.key});
  final double value;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 54,
    child: Stack(
      fit: StackFit.expand,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => CircularProgressIndicator(
            value: v,
            strokeWidth: 5,
            strokeCap: StrokeCap.round,
            color: P.green,
            backgroundColor: P.ov(0.08),
          ),
        ),
        Center(
          child: Text(
            '${(value * 100).round()}٪',
            style: TextStyle(
              color: P.text,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class PillButton extends StatelessWidget {
  const PillButton(this.label, this.onTap, {super.key});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressScale(
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: P.text,
        foregroundColor: P.onAccent,
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
      ),
      onPressed: onTap,
      child: FittedBox(
        child: Text(
          label,
          maxLines: 1,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );
}

/// Round quick action with a label underneath.
class QuickAction extends StatelessWidget {
  const QuickAction(
    this.icon,
    this.label,
    this.onTap, {
    super.key,
    this.badge = 0,
  });
  final int badge;
  final LivaIcon icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: PressScale(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            Badge(
              isLabelVisible: badge > 0,
              backgroundColor: P.red,
              label: Text('$badge'),
              child: Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: cardColor,
                  shape: BoxShape.circle,
                ),
                child: LivaIconView(icon, size: 24, color: P.text),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(color: P.text, fontSize: 11.5),
            ),
          ],
        ),
      ),
    ),
  );
}

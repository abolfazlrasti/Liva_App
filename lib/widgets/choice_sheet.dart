import '../core/settings/fx.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings.dart';
import '../core/theme/palette.dart';
import 'glass_panel.dart';
import 'liva_icons.dart';

class ChoiceOption<T> {
  final T value;
  final String label;
  final LivaIcon icon;

  const ChoiceOption({
    required this.value,
    required this.label,
    required this.icon,
  });
}

/// Bottom sheet like X's "Theme" sheet: title + close button, divider, rows
/// with an icon on the left and a radio on the right, on frosted glass.
Future<T?> showChoiceSheet<T>({
  required BuildContext context,
  required String title,
  required List<ChoiceOption<T>> options,
  required T selected,
}) {
  HapticFeedback.selectionClick();

  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    elevation: 0,
    builder: (ctx) => Directionality(
      textDirection: AppSettings.instance.direction,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: GlassPanel(
            radius: 30,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            color: P.text,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: LivaIconView(
                          LivaIcons.close,
                          color: P.text,
                          size: 26,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  color: P.glassBorder,
                ),
                const SizedBox(height: 8),
                for (final o in options)
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx, o.value);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 18,
                      ),
                      child: Row(
                        children: [
                          LivaIconView(o.icon, color: P.textSec, size: 24),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Text(
                              o.label,
                              style: TextStyle(
                                color: P.text,
                                fontSize: 17,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          _Radio(selected: o.value == selected),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _Radio extends StatelessWidget {
  final bool selected;

  const _Radio({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: Fx.d(160),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? P.text : P.textDim, width: 2),
      ),
      child: Center(
        child: AnimatedScale(
          scale: selected ? 1 : 0,
          duration: Fx.d(160),
          curve: Curves.easeOutBack,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: P.text, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

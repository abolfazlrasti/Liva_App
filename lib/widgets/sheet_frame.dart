import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/strings.dart';
import '../core/settings/app_settings.dart';
import '../core/theme/palette.dart';
import 'app_motion.dart';
import 'glass_panel.dart';
import 'liva_icons.dart';

/// The one frame every "new / edit" form uses (New Activity, New deadline,
/// New transaction, Add item): drag handle, a  Cancel | Title | ✓  header and
/// a scrolling body. It is shown through `showIosSheet`, so every form opens
/// the same way (slides up, the page behind goes back like iOS).
///
/// The keyboard is never opened automatically.
class SheetFrame extends StatefulWidget {
  final String title;
  final VoidCallback onSave;

  /// The form content (usually a `Form` with a `Column`).
  final Widget child;

  /// Greys the ✓ button out while the form is not valid.
  final bool saveEnabled;

  /// What Cancel does (default: close the sheet). A form that swaps its
  /// content in place uses it to go back one step instead.
  final VoidCallback? onCancel;

  const SheetFrame({
    super.key,
    required this.title,
    required this.onSave,
    required this.child,
    this.saveEnabled = true,
    this.onCancel,
  });

  @override
  State<SheetFrame> createState() => _SheetFrameState();
}

class _SheetFrameState extends State<SheetFrame> {
  static const double _edge = 12;

  double _dragY = 0;
  bool _dragging = false;

  void _onDragUpdate(DragUpdateDetails d) {
    if (!mounted) return;
    setState(() {
      _dragging = true;
      _dragY = (_dragY + d.delta.dy).clamp(0.0, double.infinity);
    });
  }

  void _onDragEnd(DragEndDetails d) {
    if (!mounted) return;
    final velocity = d.primaryVelocity ?? 0;
    if (_dragY > 120 || velocity > 700) {
      FocusManager.instance.primaryFocus?.unfocus();
      Navigator.pop(context);
    } else {
      setState(() {
        _dragging = false;
        _dragY = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final enabled = widget.saveEnabled;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedContainer(
        duration: _dragging ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _dragY, 0),
        margin: EdgeInsets.only(top: topInset + 8),
        child: SurfacePanel(
          radius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Column(
            children: [
              // Handle: drag down to close
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: _onDragUpdate,
                onVerticalDragEnd: _onDragEnd,
                child: SizedBox(
                  width: double.infinity,
                  height: 24,
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: P.ov(0.24),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),

              // Header: Cancel | Title | ✓
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _edge),
                child: SizedBox(
                  height: 40,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 84),
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: P.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            if (widget.onCancel != null) {
                              widget.onCancel!();
                            } else {
                              Navigator.pop(context);
                            }
                          },
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: P.textSec,
                            fixedSize: const Size(76, 36),
                            padding: EdgeInsets.zero,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            tr('cancel'),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: IconButton(
                          onPressed: enabled ? widget.onSave : null,
                          icon: LivaIconView(
                            LivaIcons.check,
                            color: enabled ? P.onAccent : P.textDim,
                            size: 21,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: enabled ? P.text : P.raised,
                            disabledBackgroundColor: P.raised,
                            fixedSize: const Size(40, 40),
                            minimumSize: const Size(40, 40),
                            padding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Body
              Expanded(
                child: Theme(
                  // Keep text selection monochrome.
                  data: Theme.of(context).copyWith(
                    textSelectionTheme: TextSelectionThemeData(
                      cursorColor: P.text,
                      selectionColor: P.ov(0.24),
                      selectionHandleColor: P.text,
                    ),
                  ),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    child: widget.child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared form pieces
// ---------------------------------------------------------------------------

const Color kFormError = Color(0xFFFF7777);

/// Filled, borderless text field decoration used by every form.
InputDecoration formInput(String hint, {String? suffix}) {
  OutlineInputBorder b(Color? c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: c == null ? BorderSide.none : BorderSide(color: c),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: P.textSec),
    suffixText: suffix,
    suffixStyle: TextStyle(color: P.textSec),
    filled: true,
    fillColor: P.field,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
    border: b(null),
    enabledBorder: b(null),
    focusedBorder: b(null), // no colored outline on focus
    errorBorder: b(kFormError),
    focusedErrorBorder: b(kFormError),
    errorStyle: const TextStyle(color: kFormError),
  );
}

/// One row of a grouped list:  Label ........ value  ›
class FormRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool first;
  final bool last;
  final bool dim;
  final Color? dot;
  final Widget? valueIcon;
  final Widget? trailing;

  const FormRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.first = true,
    this.last = true,
    this.dim = false,
    this.dot,
    this.valueIcon,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final radius = radiusFor(first, last);
    final chevron = AppSettings.instance.isFa
        ? LivaIcons.chevronLeft
        : LivaIcons.chevronRight;

    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 2),
      child: PressScale(
        scale: 0.985,
        child: Material(
        color: P.field,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
            child: Row(
              children: [
                Text(label, style: TextStyle(color: P.text, fontSize: 16)),
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (dot != null) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dot,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (valueIcon != null) ...[
                        valueIcon!,
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: dim ? P.textDim : P.textSec,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                trailing ?? LivaIconView(chevron, color: P.textSec, size: 22),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

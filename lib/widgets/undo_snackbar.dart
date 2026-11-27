import 'package:material_ui/material_ui.dart';

import '../core/l10n/strings.dart';
import '../core/theme/palette.dart';
import '../core/utils/layout.dart';

/// Snack bar shown after a delete: message + Undo, gone after 3 seconds.
/// Floats above the bottom bar. Used by every list page.
void showUndoSnack(
  BuildContext context, {
  required String message,
  required VoidCallback onUndo,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final bottom = MediaQuery.of(context).viewPadding.bottom;

  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        // A snack bar with an action would otherwise stay until dismissed.
        persist: false,
        behavior: SnackBarBehavior.floating,
        backgroundColor: P.raised,
        margin: EdgeInsets.fromLTRB(18, 0, 18, kNavBarSpace + bottom + 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Text(message, style: TextStyle(color: P.text, fontSize: 14)),
        action: SnackBarAction(
          label: tr('undo'),
          textColor: P.text,
          onPressed: onUndo,
        ),
      ),
    );
}

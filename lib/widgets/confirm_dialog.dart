import 'package:material_ui/material_ui.dart';

import '../core/l10n/strings.dart';
import '../core/settings/app_settings.dart';
import '../core/theme/palette.dart';

/// Delete confirmation used by every page. Texts follow the app language.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String body,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: AppSettings.instance.direction,
      child: AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              tr('cancel'),
              style: TextStyle(color: P.textSec),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              tr('delete'),
              style: TextStyle(color: P.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
  return result ?? false;
}

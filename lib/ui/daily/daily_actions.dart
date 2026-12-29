import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';

import '../../core/l10n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../data/stores/daily_store.dart';
import '../../widgets/undo_snackbar.dart';
import '../../widgets/glass_panel.dart';

enum _DeleteChoice { cancel, single, series }

/// Asks before deleting an activity (repeating ones can be deleted for one
/// day or for every repeat) and deletes it. Returns true when deleted.
Future<bool> deleteActivity(
  BuildContext context, {
  required Jalali date,
  required DailyTask task,
}) async {
  final isSeries = task.seriesId != null;

  final choice = await showDialog<_DeleteChoice>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: AppSettings.instance.direction,
      child: GlassDialog(
        title: Text(isSeries ? tr('delete_series') : tr('delete_activity')),
        content: Text(
          isSeries ? tr('delete_series_body') : tr('delete_activity_body'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DeleteChoice.cancel),
            child: Text(tr('cancel'), style: TextStyle(color: P.textSec)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, _DeleteChoice.single),
            child: Text(
              isSeries ? tr('only_this_day') : tr('delete'),
              style: TextStyle(color: P.red),
            ),
          ),
          if (isSeries)
            TextButton(
              onPressed: () => Navigator.pop(ctx, _DeleteChoice.series),
              child: Text(
                tr('all_repeats'),
                style: TextStyle(color: P.red, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    ),
  );

  if (choice == null || choice == _DeleteChoice.cancel) return false;

  final store = DailyStore.instance;
  final List<(Jalali, DailyTask)> removed;
  if (choice == _DeleteChoice.series) {
    removed = store.seriesEntries(task.seriesId!);
    store.removeSeries(task.seriesId!);
  } else {
    removed = [(date, task)];
    store.removeFromDate(date, task);
  }
  HapticFeedback.mediumImpact();

  if (context.mounted) {
    showUndoSnack(
      context,
      message: tr('activity_deleted'),
      onUndo: () => store.restoreEntries(removed),
    );
  }
  return true;
}

/// Asks, then deletes a collection together with all of its activities
/// (with undo). Returns true when deleted.
Future<bool> deleteCollection(
  BuildContext context,
  DailyCollection collection,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: AppSettings.instance.direction,
      child: GlassDialog(
        title: Text(tr('delete_collection')),
        content: Text(tr('delete_collection_body')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('cancel'), style: TextStyle(color: P.textSec)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('delete'), style: TextStyle(color: P.red)),
          ),
        ],
      ),
    ),
  );
  if (ok != true) return false;

  final store = DailyStore.instance;
  final removed = store.collectionEntries(collection.id);
  store.removeCollection(collection.id);
  HapticFeedback.mediumImpact();

  if (context.mounted) {
    showUndoSnack(
      context,
      message: tr('collection_deleted'),
      onUndo: () => store.restoreCollection(collection, removed),
    );
  }
  return true;
}

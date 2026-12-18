import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/calendar/liva_calendar.dart';

import '../../core/l10n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/format.dart';
import '../../data/stores/daily_store.dart';
import '../../widgets/detail_parts.dart';
import 'add_page.dart';
import 'daily_actions.dart';
import '../../widgets/liva_icons.dart';

/// "Activity details": same layout as the deadline details page.
class DailyDetailView extends StatelessWidget {
  final String taskId;
  final Jalali date;

  const DailyDetailView({super.key, required this.taskId, required this.date});

  @override
  Widget build(BuildContext context) {
    final store = DailyStore.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([store, AppSettings.instance]),
      builder: (context, _) {
        DailyTask? found;
        for (final item in store.tasksFor(date)) {
          if (item.id == taskId) {
            found = item;
            break;
          }
        }

        // Deleted: empty page while the route is popping.
        if (found == null) return Scaffold(backgroundColor: P.bg);
        final task = found;

        return DetailScaffold(
          title: tr('activity_details'),
          actions: DetailActions(
            primaryLabel: task.done ? tr('mark_undone') : tr('mark_done'),
            onPrimary: () {
              HapticFeedback.selectionClick();
              store.toggle(task);
            },
            editLabel: tr('edit'),
            onEdit: () => AddPage.open(context, task: task, date: date),
            deleteLabel: tr('delete'),
            onDelete: () async {
              final ok = await deleteActivity(
                context,
                date: date,
                task: task,
              );
              if (ok && context.mounted) Navigator.pop(context);
            },
          ),
          children: [
            DetailSummary(
              icon: LivaIcons.checkCircle,
              title: task.title,
              headline: task.done ? tr('completed') : null,
            ),
            const SizedBox(height: 22),
            DetailSectionLabel(tr('activity_info')),
            InfoGroup(
              items: [
                InfoItem(tr('date'), fmtJalali(date)),
                InfoItem(
                  tr('time'),
                  task.time == null ? tr('not_set') : fmtTime24(task.time!),
                  dim: task.time == null,
                ),
                InfoItem(tr('category'), task.priority.label),
                InfoItem(
                  tr('reminder'),
                  task.reminder.label,
                  dim: task.reminder == DailyReminder.none,
                ),
                InfoItem(
                  tr('repeat'),
                  task.repeat.label,
                  dim: task.repeat == DailyRepeat.none,
                ),
                InfoItem(
                  tr('status'),
                  task.done ? tr('completed') : tr('pending'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            DetailSectionLabel(tr('description')),
            DetailNote(
              text: task.note.trim().isEmpty
                  ? tr('no_description')
                  : task.note,
              empty: task.note.trim().isEmpty,
            ),
          ],
        );
      },
    );
  }
}

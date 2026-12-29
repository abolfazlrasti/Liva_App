import 'package:material_ui/material_ui.dart' show TimeOfDay;

import '../../data/stores/daily_store.dart';
import '../../data/stores/deadline_store.dart';
import '../l10n/strings.dart';
import 'notif_model.dart';

/// Decides WHAT should be scheduled. Pure: reads the stores, returns the
/// list of future notifications, touches nothing.
///
///  - Daily task → notification with sound (at time / 10 / 30 / 60 min before)
///  - Deadline   → rings like an alarm at the due time or 1 hour before
abstract final class NotifPlanner {
  /// Android keeps a limited number of alarms per app; plan the next ones.
  static const int maxReminders = 120;

  static DateTime _at(DateTime day, TimeOfDay time) =>
      DateTime(day.year, day.month, day.day, time.hour, time.minute);

  static List<Notif> build(DateTime now) {
    final all = <Notif>[..._tasks(now), ..._deadlines(now)]
      ..sort((a, b) => a.at!.compareTo(b.at!));
    return all.length > maxReminders ? all.sublist(0, maxReminders) : all;
  }

  static Iterable<Notif> _tasks(DateTime now) sync* {
    for (final (date, task) in DailyStore.instance.pendingWithTime()) {
      if (task.reminder == DailyReminder.none) continue;

      final (Duration before, String body) = switch (task.reminder) {
        DailyReminder.min10 => (const Duration(minutes: 10), tr('n_in10')),
        DailyReminder.min30 => (const Duration(minutes: 30), tr('n_in30')),
        DailyReminder.hour1 => (const Duration(hours: 1), tr('n_in1h')),
        _ => (Duration.zero, tr('n_now')),
      };
      final at = _at(date.toDateTime(), task.time!).subtract(before);
      if (!at.isAfter(now)) continue;

      yield Notif(
        idKey:
            'task|${DailyStore.keyOf(date)}|${task.id}|${task.reminder.name}',
        kind: NotifKind.task,
        title: task.title,
        body: body,
        at: at,
      );
    }
  }

  static Iterable<Notif> _deadlines(DateTime now) sync* {
    for (final d in DeadlineStore.instance.items) {
      if (d.done || d.alert == DeadlineAlert.none) continue;

      final due = _at(
        d.date.toDateTime(),
        d.time ?? const TimeOfDay(hour: 9, minute: 0),
      );
      final early = d.alert == DeadlineAlert.hour1;
      final at = early ? due.subtract(const Duration(hours: 1)) : due;
      if (!at.isAfter(now)) continue;

      yield Notif(
        idKey: 'deadline|${d.id}|${d.alert.name}',
        kind: NotifKind.alarm,
        title: d.title,
        body: early ? tr('n_deadline_1h') : tr('n_deadline_now'),
        at: at,
      );
    }
  }
}

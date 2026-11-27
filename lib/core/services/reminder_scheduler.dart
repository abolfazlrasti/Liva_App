import 'dart:async';

import 'package:material_ui/material_ui.dart' show TimeOfDay;

import '../../data/storage/app_storage.dart';
import '../../data/stores/daily_store.dart';
import '../../data/stores/deadline_store.dart';
import '../l10n/strings.dart';
import '../settings/app_settings.dart';
import 'notification_service.dart';

class _Job {
  final DateTime at;
  final String title;
  final String body;
  final bool alarm;

  const _Job(this.at, this.title, this.body, this.alarm);

  String get signature =>
      '${at.millisecondsSinceEpoch}|$title|$body|$alarm';
}

/// Keeps the scheduled notifications in sync with the data:
///  - Daily tasks      → normal notification (at time / 10 / 30 / 60 min before)
///  - Daily "Alarm"    → rings at the task time (e.g. "wake up 09:00")
///  - Deadlines        → ring at the due time or 1 hour before
class ReminderScheduler {
  ReminderScheduler._();
  static final ReminderScheduler instance = ReminderScheduler._();

  /// Android keeps a limited number of alarms per app; plan the next ones.
  static const int _maxJobs = 120;

  Timer? _debounce;
  bool _started = false;
  String _lastSignature = '';

  void start() {
    if (_started) return;
    _started = true;
    DailyStore.instance.addListener(requestSync);
    DeadlineStore.instance.addListener(requestSync);
    AppSettings.instance.addListener(requestSync);
    AppStorage.revision.addListener(requestSync);
    requestSync();
  }

  /// Re-schedules everything even if the data did not change (used when the
  /// app returns from the system settings after a permission was granted).
  void forceSync() {
    _lastSignature = '';
    requestSync();
  }

  /// Debounced: many edits in a row cause a single re-schedule.
  void requestSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), _sync);
  }

  Future<void> _sync() async {
    final service = NotificationService.instance;
    final settings = AppSettings.instance;

    if (!settings.notificationsEnabled) {
      if (_lastSignature != 'off') {
        _lastSignature = 'off';
        await service.cancelAllPending();
      }
      return;
    }

    final jobs = _collect();
    final signature = jobs.map((j) => j.signature).join('\n');
    if (signature == _lastSignature) return; // nothing changed
    _lastSignature = signature;

    await service.cancelAllPending();
    var allScheduled = true;
    for (var i = 0; i < jobs.length; i++) {
      final job = jobs[i];
      final ok = await service.schedule(
        id: i + 1,
        at: job.at,
        title: job.title,
        body: job.body,
        alarm: job.alarm,
      );
      if (!ok) allScheduled = false;
    }
    // Do not remember a failed attempt, so the next sync tries again.
    if (!allScheduled) _lastSignature = '';
  }

  DateTime _at(DateTime day, TimeOfDay time) =>
      DateTime(day.year, day.month, day.day, time.hour, time.minute);

  List<_Job> _collect() {
    final now = DateTime.now();
    final jobs = <_Job>[];

    for (final (date, task) in DailyStore.instance.pendingWithTime()) {
      final base = _at(date.toDateTime(), task.time!);

      final (Duration before, String body, bool alarm) = switch (task.reminder) {
        DailyReminder.none => (Duration.zero, '', false),
        DailyReminder.atTime => (Duration.zero, tr('n_now'), false),
        DailyReminder.min10 => (const Duration(minutes: 10), tr('n_in10'), false),
        DailyReminder.min30 => (const Duration(minutes: 30), tr('n_in30'), false),
        DailyReminder.hour1 => (const Duration(hours: 1), tr('n_in1h'), false),
        DailyReminder.alarm => (Duration.zero, tr('n_alarm'), true),
      };
      if (task.reminder == DailyReminder.none) continue;

      final at = base.subtract(before);
      if (at.isAfter(now)) jobs.add(_Job(at, task.title, body, alarm));
    }

    for (final d in DeadlineStore.instance.items) {
      if (d.done || d.alert == DeadlineAlert.none) continue;

      final time = d.time ?? const TimeOfDay(hour: 9, minute: 0);
      final due = _at(d.date.toDateTime(), time);
      final at = d.alert == DeadlineAlert.hour1
          ? due.subtract(const Duration(hours: 1))
          : due;
      final body = d.alert == DeadlineAlert.hour1
          ? tr('n_deadline_1h')
          : tr('n_deadline_now');

      if (at.isAfter(now)) jobs.add(_Job(at, d.title, body, true));
    }

    jobs.sort((a, b) => a.at.compareTo(b.at));
    return jobs.length > _maxJobs ? jobs.sublist(0, _maxJobs) : jobs;
  }
}

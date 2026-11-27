import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../core/l10n/strings.dart';
import '../storage/app_storage.dart';

enum DailyRepeat {
  none('rep_none'),
  daily('rep_daily'),
  weekly('rep_weekly'),
  monthly('rep_monthly'),
  yearly('rep_yearly');

  final String _key;

  const DailyRepeat(this._key);

  /// Name in the current app language.
  String get label => tr(_key);

  /// Kept for older call sites: also follows the current language.
  String get en => tr(_key);
}

enum DailyReminder {
  none('rem_none'),
  atTime('rem_attime'),
  min10('rem_10'),
  min30('rem_30'),
  hour1('rem_1h'),

  /// Rings like an alarm clock at the task time (new values go last: the
  /// saved data stores the enum index).
  alarm('rem_alarm');

  final String _key;

  const DailyReminder(this._key);

  String get label => tr(_key);
  String get en => tr(_key);
}

enum DailyPriority {
  high('pri_high', Color(0xFFFF7777)),
  medium('pri_medium', Color(0xFFFBBF24)),
  normal('pri_normal', null);

  final String _key;
  final Color? color;

  const DailyPriority(this._key, this.color);

  String get label => tr(_key);
  String get en => tr(_key);

  Color get dotColor => color ?? const Color(0xFF6C6C70);
}

T _enumAt<T>(List<T> values, Object? index, T fallback) {
  if (index is int && index >= 0 && index < values.length) {
    return values[index];
  }

  return fallback;
}

class DailyTask {
  final String id;
  final String? seriesId;
  String title;
  TimeOfDay? time;
  bool done;
  DailyPriority priority;
  DailyReminder reminder;
  DailyRepeat repeat;
  String note;

  DailyTask({
    required this.id,
    required this.title,
    this.seriesId,
    this.time,
    this.done = false,
    this.priority = DailyPriority.normal,
    this.reminder = DailyReminder.none,
    this.repeat = DailyRepeat.none,
    this.note = '',
  });

  Map<String, dynamic> toJson() {
    final taskTime = time;

    return {
      'id': id,
      'seriesId': seriesId,
      'title': title,
      'time': taskTime == null ? null : taskTime.hour * 60 + taskTime.minute,
      'done': done,
      'priority': priority.index,
      'reminder': reminder.index,
      'repeat': repeat.index,
      'note': note,
    };
  }

  factory DailyTask.fromJson(Map<String, dynamic> json) {
    final rawTime = json['time'];
    final minutes = rawTime is int && rawTime >= 0 && rawTime < 1440
        ? rawTime
        : null;

    final rawId = json['id'];
    final id = rawId is String && rawId.isNotEmpty
        ? rawId
        : DateTime.now().microsecondsSinceEpoch.toString();

    final rawSeriesId = json['seriesId'];
    final rawTitle = json['title'];
    final rawNote = json['note'];

    return DailyTask(
      id: id,
      seriesId: rawSeriesId is String ? rawSeriesId : null,
      title: rawTitle is String ? rawTitle : '',
      time: minutes == null
          ? null
          : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      done: json['done'] is bool ? json['done'] as bool : false,
      priority: _enumAt(
        DailyPriority.values,
        json['priority'],
        DailyPriority.normal,
      ),
      reminder: _enumAt(
        DailyReminder.values,
        json['reminder'],
        DailyReminder.none,
      ),
      repeat: _enumAt(
        DailyRepeat.values,
        json['repeat'],
        DailyRepeat.none,
      ),
      note: rawNote is String ? rawNote : '',
    );
  }
}

class DailyStore extends ChangeNotifier {
  DailyStore._();

  static final DailyStore instance = DailyStore._();

  static const String _prefsKey = 'daily_tasks_v1';

  final Map<String, List<DailyTask>> _byDate = {};

  Future<void> _saveQueue = Future<void>.value();
  int _idCounter = 0;
  bool _isLoading = false;

  Future<void> load() async {
    if (_isLoading) return;

    _isLoading = true;

    try {
      final raw = await AppStorage.read(_prefsKey);

      if (raw == null || raw.isEmpty) {
        _byDate.clear();
        return;
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('Invalid daily tasks data.');
      }

      final restored = <String, List<DailyTask>>{};

      for (final entry in decoded.entries) {
        final key = entry.key;
        final value = entry.value;

        if (key is! String || value is! List) continue;

        final tasks = <DailyTask>[];

        for (final item in value) {
          if (item is! Map) continue;

          try {
            final task = DailyTask.fromJson(
              Map<String, dynamic>.from(item),
            );

            if (task.title.trim().isNotEmpty) {
              tasks.add(task);
            }
          } catch (error) {
            debugPrint('DailyStore: skipped an invalid task: $error');
          }
        }

        if (tasks.isNotEmpty) {
          restored[key] = tasks;
        }
      }

      _byDate
        ..clear()
        ..addAll(restored);
    } catch (error, stackTrace) {
      debugPrint('DailyStore.load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// True when at least one activity exists on any day.
  bool get hasAny => _byDate.values.any((tasks) => tasks.isNotEmpty);

  Future<void> _save() {
    final snapshot = <String, dynamic>{
      for (final entry in _byDate.entries)
        if (entry.value.isNotEmpty)
          entry.key: entry.value.map((task) => task.toJson()).toList(),
    };

    final encoded = jsonEncode(snapshot);

    _saveQueue = _saveQueue
        .then((_) async {
          await AppStorage.write(_prefsKey, encoded);
        })
        .catchError((Object error, StackTrace stackTrace) {
          debugPrint('DailyStore.save failed: $error');
          debugPrintStack(stackTrace: stackTrace);
        });

    return _saveQueue;
  }

  void _changed() {
    notifyListeners();
    unawaited(_save());
  }

  static String keyOf(Jalali date) {
    return '${date.year}/${date.month}/${date.day}';
  }

  List<DailyTask> tasksFor(Jalali date) {
    return _byDate.putIfAbsent(keyOf(date), () => <DailyTask>[]);
  }

  /// Every unfinished task that has a time and a reminder (used by the
  /// reminder scheduler).
  List<(Jalali, DailyTask)> pendingWithTime() {
    final out = <(Jalali, DailyTask)>[];
    _byDate.forEach((key, tasks) {
      final parts = key.split('/');
      if (parts.length != 3) return;
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y == null || m == null || d == null) return;

      final Jalali date;
      try {
        date = Jalali(y, m, d);
      } catch (_) {
        return;
      }

      for (final task in tasks) {
        if (!task.done &&
            task.time != null &&
            task.reminder != DailyReminder.none) {
          out.add((date, task));
        }
      }
    });
    return out;
  }

  bool hasPending(Jalali date) {
    return (_byDate[keyOf(date)] ?? const <DailyTask>[])
        .any((task) => !task.done);
  }

  int countFor(Jalali date) {
    return (_byDate[keyOf(date)] ?? const <DailyTask>[]).length;
  }

  int pendingCountFor(Jalali date) {
    return (_byDate[keyOf(date)] ?? const <DailyTask>[])
        .where((task) => !task.done)
        .length;
  }

  static List<Jalali> occurrences(Jalali start, DailyRepeat repeat) {
    switch (repeat) {
      case DailyRepeat.none:
        return [start];
      case DailyRepeat.daily:
        return [for (var i = 0; i < 60; i++) start.addDays(i)];
      case DailyRepeat.weekly:
        return [for (var i = 0; i < 26; i++) start.addDays(i * 7)];
      case DailyRepeat.monthly:
        return [for (var i = 0; i < 12; i++) _shiftMonths(start, i)];
      case DailyRepeat.yearly:
        return [for (var i = 0; i < 5; i++) _shiftMonths(start, i * 12)];
    }
  }

  static Jalali _shiftMonths(Jalali start, int months) {
    final index = start.year * 12 + start.month - 1 + months;
    final year = index ~/ 12;
    final month = index % 12 + 1;
    final monthLength = Jalali(year, month, 1).monthLength;

    return Jalali(year, month, math.min(start.day, monthLength));
  }

  String _createId() {
    _idCounter++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  void add({
    required String title,
    required Jalali date,
    required TimeOfDay? time,
    required DailyPriority priority,
    required DailyReminder reminder,
    required DailyRepeat repeat,
    required String note,
  }) {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;

    final baseId = _createId();
    final dates = occurrences(date, repeat);
    final seriesId = dates.length > 1 ? baseId : null;
    final cleanNote = note.trim();

    for (var index = 0; index < dates.length; index++) {
      tasksFor(dates[index]).add(
        DailyTask(
          id: '${baseId}_$index',
          seriesId: seriesId,
          title: cleanTitle,
          time: time,
          priority: priority,
          reminder: reminder,
          repeat: repeat,
          note: cleanNote,
        ),
      );
    }

    _changed();
  }

  void update(
    DailyTask task, {
    required Jalali oldDate,
    required Jalali newDate,
    required String title,
    required TimeOfDay? time,
    required DailyPriority priority,
    required DailyReminder reminder,
    required String note,
  }) {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;

    task
      ..title = cleanTitle
      ..time = time
      ..priority = priority
      ..reminder = reminder
      ..note = note.trim();

    if (keyOf(oldDate) != keyOf(newDate)) {
      _byDate[keyOf(oldDate)]?.removeWhere(
        (item) => item.id == task.id,
      );

      tasksFor(newDate).add(task);
    }

    _removeEmptyDates();
    _changed();
  }

  void toggle(DailyTask task) {
    task.done = !task.done;
    _changed();
  }

  void setDone(DailyTask task, bool done) {
    if (task.done == done) return;

    task.done = done;
    _changed();
  }

  /// Every (date, task) of a repeating series (used to undo a delete).
  List<(Jalali, DailyTask)> seriesEntries(String seriesId) {
    final out = <(Jalali, DailyTask)>[];
    _byDate.forEach((key, tasks) {
      final parts = key.split('/');
      if (parts.length != 3) return;
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y == null || m == null || d == null) return;
      for (final task in tasks) {
        if (task.seriesId == seriesId) out.add((Jalali(y, m, d), task));
      }
    });
    return out;
  }

  /// Puts removed tasks back (undo).
  void restoreEntries(List<(Jalali, DailyTask)> entries) {
    for (final (date, task) in entries) {
      final list = tasksFor(date);
      if (list.any((item) => item.id == task.id)) continue;
      list.add(task);
    }
    _changed();
  }

  void removeFromDate(Jalali date, DailyTask task) {
    _byDate[keyOf(date)]?.removeWhere(
      (item) => item.id == task.id,
    );

    _removeEmptyDates();
    _changed();
  }

  void removeSeries(String seriesId) {
    for (final tasks in _byDate.values) {
      tasks.removeWhere((task) => task.seriesId == seriesId);
    }

    _removeEmptyDates();
    _changed();
  }

  void _removeEmptyDates() {
    _byDate.removeWhere((_, tasks) => tasks.isEmpty);
  }

  Future<void> waitForPendingWrites() => _saveQueue;
}
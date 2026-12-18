import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import '../../core/calendar/liva_calendar.dart';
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

  /// The collection (e.g. a trip) this activity belongs to, if any.
  String? collectionId;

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
    this.collectionId,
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
      'collectionId': collectionId,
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
    final rawCollection = json['collectionId'];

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
      collectionId: rawCollection is String ? rawCollection : null,
    );
  }
}

/// A named group of activities ("Trip": pack bags, buy snacks…). The
/// activities themselves are normal [DailyTask]s that point at it, so
/// reminders, progress and backups keep working unchanged.
class DailyCollection {
  final String id;
  String title;

  /// Day it was created for (it is always shown on that day).
  final String dateKey;

  /// Optional description.
  String note;

  DailyCollection({
    required this.id,
    required this.title,
    required this.dateKey,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'dateKey': dateKey,
    'note': note,
  };

  static DailyCollection? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    final dateKey = json['dateKey'];
    final note = json['note'];
    if (id is! String || id.isEmpty) return null;
    if (title is! String || title.trim().isEmpty) return null;
    return DailyCollection(
      id: id,
      title: title,
      dateKey: dateKey is String ? dateKey : '',
      note: note is String ? note : '',
    );
  }
}

/// An activity that is still being filled in inside the "New collection"
/// form. It becomes a real [DailyTask] when the collection is created.
class TaskDraft {
  String title;
  Jalali date;
  TimeOfDay? time;
  DailyPriority priority;
  DailyReminder reminder;
  DailyRepeat repeat;
  String note;

  TaskDraft({
    required this.title,
    required this.date,
    this.time,
    this.priority = DailyPriority.normal,
    this.reminder = DailyReminder.none,
    this.repeat = DailyRepeat.none,
    this.note = '',
  });
}

class DailyStore extends ChangeNotifier {
  DailyStore._();

  static final DailyStore instance = DailyStore._();

  static const String _prefsKey = 'daily_tasks_v1';
  static const String _collectionsKey = 'daily_collections_v1';

  final Map<String, List<DailyTask>> _byDate = {};
  final List<DailyCollection> _collections = [];

  Future<void> _saveQueue = Future<void>.value();
  int _idCounter = 0;
  bool _isLoading = false;

  Future<void> load() async {
    if (_isLoading) return;

    _isLoading = true;

    try {
      await _loadCollections();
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
  bool get hasAny =>
      _collections.isNotEmpty ||
      _byDate.values.any((tasks) => tasks.isNotEmpty);

  Future<void> _save() {
    final snapshot = <String, dynamic>{
      for (final entry in _byDate.entries)
        if (entry.value.isNotEmpty)
          entry.key: entry.value.map((task) => task.toJson()).toList(),
    };

    final encoded = jsonEncode(snapshot);
    final encodedCollections = jsonEncode(
      _collections.map((c) => c.toJson()).toList(),
    );

    _saveQueue = _saveQueue
        .then((_) async {
          await AppStorage.write(_prefsKey, encoded);
          await AppStorage.write(_collectionsKey, encodedCollections);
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

  /// Unfinished tasks of a day, timed ones first (by time).
  List<DailyTask> pendingFor(Jalali date) {
    final list = (_byDate[keyOf(date)] ?? const <DailyTask>[])
        .where((task) => !task.done)
        .toList();
    int minutes(DailyTask t) =>
        t.time == null ? 24 * 60 : t.time!.hour * 60 + t.time!.minute;
    list.sort((a, b) => minutes(a).compareTo(minutes(b)));
    return list;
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
    String? collectionId,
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
          collectionId: collectionId,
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
    String? collectionId,
  }) {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;

    task
      ..collectionId = collectionId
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

  // ---- collections --------------------------------------------------------

  Future<void> _loadCollections() async {
    _collections.clear();
    final raw = await AppStorage.read(_collectionsKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final item in decoded) {
        final c = DailyCollection.fromJson(item);
        if (c != null) _collections.add(c);
      }
    } catch (error) {
      debugPrint('DailyStore: collections skipped: $error');
    }
  }

  List<DailyCollection> get collections => List.unmodifiable(_collections);

  DailyCollection? collectionById(String? id) {
    if (id == null) return null;
    for (final c in _collections) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Collections shown on [date]: the ones created for that day plus the
  /// ones that have an activity on it.
  List<DailyCollection> collectionsOn(Jalali date) {
    final key = keyOf(date);
    final used = <String>{
      for (final t in _byDate[key] ?? const <DailyTask>[])
        if (t.collectionId != null) t.collectionId!,
    };
    return [
      for (final c in _collections)
        if (c.dateKey == key || used.contains(c.id)) c,
    ];
  }

  /// Activities of one collection on one day.
  List<DailyTask> tasksOfCollection(String id, Jalali date) => [
    for (final t in _byDate[keyOf(date)] ?? const <DailyTask>[])
      if (t.collectionId == id) t,
  ];

  /// Creates a collection and all its first activities in one go.
  String addCollection({
    required String title,
    required Jalali date,
    String note = '',
    List<TaskDraft> tasks = const [],
  }) {
    final id = _createId();
    _collections.add(
      DailyCollection(
        id: id,
        title: title.trim(),
        dateKey: keyOf(date),
        note: note.trim(),
      ),
    );
    for (final d in tasks) {
      add(
        title: d.title,
        date: d.date,
        time: d.time,
        priority: d.priority,
        reminder: d.time == null ? DailyReminder.none : d.reminder,
        repeat: d.repeat,
        note: d.note,
        collectionId: id,
      );
    }
    _changed();
    return id;
  }

  /// Every (date, task) inside a collection (used to undo a delete).
  List<(Jalali, DailyTask)> collectionEntries(String id) {
    final out = <(Jalali, DailyTask)>[];
    _byDate.forEach((key, tasks) {
      final parts = key.split('/');
      if (parts.length != 3) return;
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y == null || m == null || d == null) return;
      for (final task in tasks) {
        if (task.collectionId == id) out.add((Jalali(y, m, d), task));
      }
    });
    return out;
  }

  /// Deletes the collection together with all its activities.
  void removeCollection(String id) {
    _collections.removeWhere((c) => c.id == id);
    for (final tasks in _byDate.values) {
      tasks.removeWhere((t) => t.collectionId == id);
    }
    _removeEmptyDates();
    _changed();
  }

  /// Puts a deleted collection back (undo).
  void restoreCollection(
    DailyCollection collection,
    List<(Jalali, DailyTask)> entries,
  ) {
    if (_collections.every((c) => c.id != collection.id)) {
      _collections.add(collection);
    }
    for (final (date, task) in entries) {
      final list = tasksFor(date);
      if (list.every((item) => item.id != task.id)) list.add(task);
    }
    _changed();
  }

  Future<void> waitForPendingWrites() => _saveQueue;
}
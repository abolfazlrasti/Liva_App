import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';
import '../../core/l10n/strings.dart';
import '../storage/app_storage.dart';
import 'debt_store.dart';

// ---------------------------------------------------------------------------
// Enums
// ---------------------------------------------------------------------------

/// Alarm for a deadline: rings at the due time or one hour before.
enum DeadlineAlert {
  none('dl_alert_none'),
  atTime('dl_alert_at'),
  hour1('dl_alert_1h');

  final String _key;
  const DeadlineAlert(this._key);

  String get label => tr(_key);
  String get en => tr(_key);
}

enum DeadlineRepeat {
  none('rep_none'),
  daily('rep_daily'),
  weekly('rep_weekly'),
  monthly('rep_monthly'),
  yearly('rep_yearly');

  final String _key;
  const DeadlineRepeat(this._key);

  String get label => tr(_key);
}

T _enumAt<T>(List<T> values, Object? index, T fallback) {
  if (index is int && index >= 0 && index < values.length) {
    return values[index];
  }
  return fallback;
}

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

class Deadline {
  final String id;
  String title;

  /// Free text the user made up (empty = no category).
  String category;
  Jalali date;
  TimeOfDay? time;
  int? amount;
  DeadlineRepeat repeat;
  String note;
  DeadlineAlert alert;
  bool done;

  /// A repeating deadline creates its next occurrence once, when completed.
  bool nextCreated;

  Deadline({
    required this.id,
    required this.title,
    required this.date,
    this.category = '',
    this.time,
    this.amount,
    this.repeat = DeadlineRepeat.none,
    this.note = '',
    this.alert = DeadlineAlert.none,
    this.done = false,
    this.nextCreated = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'cat': category,
    'date': [date.year, date.month, date.day],
    'time': time == null ? null : time!.hour * 60 + time!.minute,
    'amount': amount,
    'repeat': repeat.index,
    'note': note,
    'alert': alert.index,
    'done': done,
    'nextCreated': nextCreated,
  };

  factory Deadline.fromJson(Map<String, dynamic> j) {
    final rawDate = j['date'];
    if (rawDate is! List || rawDate.length != 3) {
      throw const FormatException('Invalid deadline date');
    }

    final year = rawDate[0];
    final month = rawDate[1];
    final day = rawDate[2];

    if (year is! int || month is! int || day is! int) {
      throw const FormatException('Invalid deadline date values');
    }

    final rawTime = j['time'];
    final minutes = rawTime is num ? rawTime.toInt() : null;
    final safeTime = minutes != null && minutes >= 0 && minutes < 1440
        ? TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60)
        : null;

    final rawAmount = j['amount'];

    return Deadline(
      id: (j['id'] as String?)?.trim().isNotEmpty == true
          ? (j['id'] as String).trim()
          : DateTime.now().microsecondsSinceEpoch.toString(),
      title: (j['title'] as String?) ?? '',
      // Older saves stored a fixed category index under 'category'; those
      // presets are gone, so they simply load as "no category".
      category: ((j['cat'] as String?) ?? '').trim(),
      date: Jalali(year, month, day),
      time: safeTime,
      amount: rawAmount is num ? rawAmount.toInt() : null,
      repeat: _enumAt(DeadlineRepeat.values, j['repeat'], DeadlineRepeat.none),
      note: (j['note'] as String?) ?? '',
      alert: _enumAt(DeadlineAlert.values, j['alert'], DeadlineAlert.none),
      done: (j['done'] as bool?) ?? false,
      nextCreated: (j['nextCreated'] as bool?) ?? false,
    );
  }
}

// ---------------------------------------------------------------------------
// Store
// ---------------------------------------------------------------------------

class DeadlineStore extends ChangeNotifier {
  DeadlineStore._();

  static final DeadlineStore instance = DeadlineStore._();
  static const String _prefsKey = 'deadlines_v1';

  final List<Deadline> _items = [];

  bool _loaded = false;
  Future<void>? _loadFuture;
  Future<void> _saveQueue = Future<void>.value();

  List<Deadline> get items => List.unmodifiable(_items);

  /// The categories the user has made, most used first.
  List<String> get categories {
    final counts = <String, int>{};
    for (final d in _items) {
      if (d.category.isNotEmpty) {
        counts[d.category] = (counts[d.category] ?? 0) + 1;
      }
    }
    final list = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return list;
  }

  bool get isLoaded => _loaded;

  Deadline? byId(String id) {
    for (final deadline in _items) {
      if (deadline.id == id) return deadline;
    }
    return null;
  }

  /// Reads the disk again (after importing a backup).
  Future<void> reload() {
    _loaded = false;
    _loadFuture = null;
    return load();
  }

  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _loadFromDisk();
  }

  Future<void> _loadFromDisk() async {
    try {
      final raw = await AppStorage.read(_prefsKey);

      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);

        if (decoded is List) {
          final restored = <Deadline>[];

          for (final value in decoded) {
            if (value is! Map) continue;

            try {
              restored.add(Deadline.fromJson(Map<String, dynamic>.from(value)));
            } catch (error) {
              debugPrint('DeadlineStore: skipped invalid item: $error');
            }
          }

          _items
            ..clear()
            ..addAll(restored);
        }
      }

      _loaded = true;
    } catch (error) {
      debugPrint('DeadlineStore.load failed: $error');
      _loadFuture = null;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<void> _save() {
    final snapshot = jsonEncode(
      _items.map((deadline) => deadline.toJson()).toList(),
    );

    final operation = _saveQueue.then((_) async {
      await AppStorage.write(_prefsKey, snapshot);
    });

    _saveQueue = operation.catchError((Object error, StackTrace stackTrace) {
      debugPrint('DeadlineStore.save failed: $error');
    });

    return _saveQueue;
  }

  Future<void> waitForPendingWrites() => _saveQueue;

  void _changed() {
    notifyListeners();
    _save();
  }

  static Jalali _shiftMonths(Jalali start, int months) {
    final index = start.year * 12 + start.month - 1 + months;
    final year = index ~/ 12;
    final month = index % 12 + 1;
    final length = Jalali(year, month, 1).monthLength;
    return Jalali(year, month, math.min(start.day, length));
  }

  static Jalali nextDate(Jalali date, DeadlineRepeat repeat) {
    switch (repeat) {
      case DeadlineRepeat.none:
        return date;
      case DeadlineRepeat.daily:
        return date.addDays(1);
      case DeadlineRepeat.weekly:
        return date.addDays(7);
      case DeadlineRepeat.monthly:
        return _shiftMonths(date, 1);
      case DeadlineRepeat.yearly:
        return _shiftMonths(date, 12);
    }
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  void add({
    required String title,
    String category = '',
    required Jalali date,
    required TimeOfDay? time,
    required int? amount,
    required DeadlineRepeat repeat,
    required String note,
    DeadlineAlert alert = DeadlineAlert.none,
  }) {
    _items.add(
      Deadline(
        id: _newId(),
        title: title.trim(),
        category: category.trim(),
        date: date,
        time: time,
        amount: amount,
        repeat: repeat,
        note: note.trim(),
        alert: alert,
      ),
    );
    _changed();
  }

  void update(
    Deadline deadline, {
    required String title,
    String category = '',
    required Jalali date,
    required TimeOfDay? time,
    required int? amount,
    required DeadlineRepeat repeat,
    required String note,
    DeadlineAlert? alert,
  }) {
    deadline
      ..title = title.trim()
      ..category = category.trim()
      ..date = date
      ..time = time
      ..amount = amount
      ..repeat = repeat
      ..note = note.trim()
      ..alert = alert ?? deadline.alert;

    _changed();
  }

  /// Replaces the deadlines generated from loans and debts.
  void syncDebts(List<Deadline> debts) {
    _items
      ..removeWhere((d) => d.id.startsWith('debt_'))
      ..addAll(debts);
    _changed();
  }

  void toggleDone(Deadline deadline) {
    // Ticking an installment records the payment; the store then moves it on.
    if (deadline.id.startsWith('debt_')) {
      DebtStore.pay(deadline.id.substring(5));
      return;
    }
    deadline.done = !deadline.done;

    if (deadline.done &&
        deadline.repeat != DeadlineRepeat.none &&
        !deadline.nextCreated) {
      deadline.nextCreated = true;

      _items.add(
        Deadline(
          id: _newId(),
          title: deadline.title,
          category: deadline.category,
          date: nextDate(deadline.date, deadline.repeat),
          time: deadline.time,
          amount: deadline.amount,
          repeat: deadline.repeat,
          note: deadline.note,
          alert: deadline.alert,
        ),
      );
    }

    _changed();
  }

  /// Puts a removed deadline back (undo).
  void restore(Deadline deadline) {
    if (_items.any((item) => item.id == deadline.id)) return;
    _items.add(deadline);
    _changed();
  }

  void remove(Deadline deadline) {
    _items.removeWhere((item) => item.id == deadline.id);
    _changed();
  }
}

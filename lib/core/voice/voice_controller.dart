import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/storage/app_storage.dart';
import '../../data/stores/daily_store.dart';
import '../../data/stores/deadline_store.dart';
import '../../data/stores/money_store.dart';
import '../../data/stores/shopping_store.dart';
import '../../ui/dashboard/dashboard_data.dart' show dashboardRefresh;
import '../calendar/liva_calendar.dart';
import '../settings/app_settings.dart';
import 'asr_engine.dart';
import 'voice_parser.dart';

String voiceText(String fa, String en) => AppSettings.instance.isFa ? fa : en;

enum VoicePhase { idle, starting, recording, working, review }

class VoiceDraft {
  VoiceDraft(this.item, this.date);

  final VoiceItem item;
  Jalali date;

  bool get isMoney =>
      item.kind == VoiceKind.expense || item.kind == VoiceKind.income;

  bool get valid =>
      isMoney ? (item.amount ?? 0) > 0 : item.title.trim().isNotEmpty;
}

/// Hold «+» to speak → cards → ✓. Nothing is saved before the ✓.
class VoiceController extends ChangeNotifier {
  VoicePhase phase = VoicePhase.idle;
  final List<VoiceDraft> drafts = [];
  String transcript = '';
  String? message;

  /// Microphone level 0..1 while recording.
  final ValueNotifier<double> level = ValueNotifier(0);

  /// True while the finger is dragged up: releasing then cancels.
  bool willCancel = false;

  Timer? _meter;
  bool _released = false;

  /// Recording started from the panel: it ends with «stop», not by lifting.
  bool handsFree = false;
  bool _saving = false;
  int _run = 0;

  bool get active => phase != VoicePhase.idle;
  bool get canSave =>
      phase == VoicePhase.review &&
      drafts.isNotEmpty &&
      drafts.every((d) => d.valid);

  void _set(VoicePhase next, [String? text]) {
    phase = next;
    message = text;
    notifyListeners();
  }

  /// Back to where we were before this recording.
  void _rest([String? text]) => _set(
    drafts.isEmpty && text == null ? VoicePhase.idle : VoicePhase.review,
    text,
  );

  Future<void> press({bool fromPanel = false}) async {
    if (phase != VoicePhase.idle && phase != VoicePhase.review) return;
    final run = ++_run;
    _released = false;
    handsFree = fromPanel;
    willCancel = false;
    HapticFeedback.mediumImpact();
    _set(VoicePhase.starting);
    try {
      if (!await AsrEngine.requestMic()) {
        if (run == _run) {
          _rest(voiceText('اجازه‌ی میکروفون داده نشد.', 'Microphone denied.'));
        }
        return;
      }
      if (run != _run) return;
      await AsrEngine.start();
      if (run != _run || _released) {
        await AsrEngine.cancel();
        if (run == _run) {
          _rest(
            voiceText(
              'دکمه‌ی + را نگه دار و حرف بزن.',
              'Hold + while you speak.',
            ),
          );
        }
        return;
      }
      _meter = Timer.periodic(const Duration(milliseconds: 90), (_) async {
        final v = await AsrEngine.level();
        if (phase == VoicePhase.recording) level.value = v;
      });
      _set(VoicePhase.recording);
    } catch (e) {
      if (run == _run) _rest('$e');
    }
  }

  void drag(double dy) {
    final next = dy < -80;
    if (next == willCancel || phase != VoicePhase.recording) return;
    willCancel = next;
    HapticFeedback.selectionClick();
    notifyListeners();
  }

  Future<void> release() async {
    _released = true;
    if (phase != VoicePhase.recording) return;
    _meter?.cancel();
    level.value = 0;
    final run = _run;
    if (willCancel) {
      await AsrEngine.cancel();
      if (run == _run) _rest();
      return;
    }
    HapticFeedback.lightImpact();
    _set(VoicePhase.working);
    try {
      final text = await AsrEngine.stopAndTranscribe();
      if (run != _run) return; // closed meanwhile
      transcript = text;
      final today = Jalali.now();
      final items = parseVoice(text);
      // A second recording adds to the cards already there.
      drafts.addAll(items.map((i) => VoiceDraft(i, _dateOf(i, today))));
      HapticFeedback.mediumImpact();
      _set(
        VoicePhase.review,
        items.isEmpty
            ? voiceText(
                'چیزی تشخیص داده نشد. دوباره نگه دار و بگو.',
                'Nothing recognised. Hold and try again.',
              )
            : null,
      );
    } catch (e) {
      if (run == _run) _rest('$e');
    }
  }

  void close() {
    _run++;
    _meter?.cancel();
    if (phase == VoicePhase.recording) AsrEngine.cancel();
    drafts.clear();
    transcript = '';
    _set(VoicePhase.idle);
  }

  void remove(VoiceDraft d) {
    drafts.remove(d);
    HapticFeedback.selectionClick();
    if (drafts.isEmpty) {
      close();
    } else {
      notifyListeners();
    }
  }

  void changed() => notifyListeners();

  /// Money was already spent (look back); everything else is ahead.
  Jalali _dateOf(VoiceItem i, Jalali today) {
    final past = i.kind == VoiceKind.expense || i.kind == VoiceKind.income;
    if (i.month == null && i.monthDay != null) {
      // Day of a month: the coming one, or [monthShift] months ahead.
      Jalali at(int shift) {
        final m = today.month - 1 + shift;
        final year = today.year + m ~/ 12, month = m % 12 + 1;
        final length = Jalali(year, month, 1).monthLength;
        final day = i.monthDay == 0 ? today.day : i.monthDay!;
        return Jalali(year, month, day.clamp(1, length));
      }

      final date = at(i.monthShift);
      final gone = date.julianDayNumber < today.julianDayNumber;
      return gone && !past ? at(i.monthShift + 1) : date;
    }
    if (i.month != null) {
      Jalali at(int year) {
        final length = Jalali(year, i.month!, 1).monthLength;
        return Jalali(year, i.month!, i.monthDay!.clamp(1, length));
      }

      final date = at(today.year);
      final diff = date.julianDayNumber - today.julianDayNumber;
      if (!past && diff < 0) return at(today.year + 1);
      if (past && diff > 0) return at(today.year - 1);
      return date;
    }
    if (i.weekday != null) {
      final ahead = (i.weekday! - today.weekDay + 7) % 7;
      return today.addDays(past && ahead > 0 ? ahead - 7 : ahead);
    }
    return today.addDays(i.dayOffset ?? 0);
  }

  TimeOfDay? _time(VoiceItem i) => i.minutes == null
      ? null
      : TimeOfDay(hour: i.minutes! ~/ 60, minute: i.minutes! % 60);

  Future<void> save() async {
    if (_saving || !canSave) return;
    _saving = true;
    final txs = <Tx>[];
    final now = DateTime.now();
    try {
      final groups = <String, List<VoiceDraft>>{};
      for (final d in drafts) {
        if (d.item.kind == VoiceKind.activity && d.item.group != null) {
          (groups[d.item.group!] ??= []).add(d);
        }
      }
      for (final e in groups.entries) {
        DailyStore.instance.addCollection(
          title: e.key,
          date: e.value.first.date,
          tasks: [
            for (final d in e.value)
              TaskDraft(
                title: d.item.title.trim(),
                date: d.date,
                time: _time(d.item),
                reminder: d.item.minutes == null
                    ? DailyReminder.none
                    : DailyReminder.values[d.item.remind],
                repeat: DailyRepeat.values[d.item.repeat],
              ),
          ],
        );
      }
      // Reversed: the shopping list puts the newest item on top.
      for (final (n, d) in drafts.reversed.indexed) {
        final i = d.item;
        final title = i.title.trim();
        final time = _time(i);
        if (i.kind == VoiceKind.activity && i.group != null) continue;
        switch (i.kind) {
          case VoiceKind.activity:
            DailyStore.instance.add(
              title: title,
              date: d.date,
              time: time,
              priority: DailyPriority.normal,
              reminder: time == null
                  ? DailyReminder.none
                  : DailyReminder.values[i.remind],
              repeat: DailyRepeat.values[i.repeat],
              note: '',
            );
          case VoiceKind.shopping:
            ShoppingStore.instance.add(
              name: title,
              quantity: i.quantity,
              unit: ShopUnit.values.byName(i.unit),
            );
          case VoiceKind.deadline:
            DeadlineStore.instance.add(
              title: title,
              date: d.date,
              time: time,
              amount: i.amount,
              repeat: DeadlineRepeat.values[i.repeat],
              alert: switch (i.remind) {
                0 => DeadlineAlert.none,
                4 => DeadlineAlert.hour1,
                _ => DeadlineAlert.atTime,
              },
              note: '',
            );
          case VoiceKind.expense || VoiceKind.income:
            final g = d.date.toDateTime();
            txs.add(
              Tx(
                id: '${now.microsecondsSinceEpoch}_$n',
                kind: i.kind == VoiceKind.income ? Kind.income : Kind.expense,
                category: i.category,
                title: title,
                amount: i.amount!.toDouble(),
                date: DateTime(g.year, g.month, g.day, now.hour, now.minute),
              ),
            );
        }
      }
      if (txs.isNotEmpty) {
        final money = MoneyStore();
        await money.save([...await money.load(), ...txs]);
        AppStorage.revision.value++;
        dashboardRefresh.value++;
      }
      HapticFeedback.heavyImpact();
      close();
    } catch (e) {
      _set(VoicePhase.review, '$e');
    } finally {
      _saving = false;
    }
  }

  @override
  void dispose() {
    _meter?.cancel();
    level.dispose();
    super.dispose();
  }
}

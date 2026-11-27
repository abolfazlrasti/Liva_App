import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../data/stores/daily_store.dart';
import '../../core/utils/format.dart';
import '../../widgets/glass_panel.dart' show SurfacePanel;
import '../../widgets/pickers.dart' show showDateTimeSheet;
import '../../widgets/sheet_frame.dart';
import '../calender/calendar_view.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../Routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';

// ---------------------------------------------------------------------------
// Palette
// ---------------------------------------------------------------------------

Color get _text => P.text;
Color get _textSec => P.textSec;
Color get _textDim => P.textDim;

Color get _hairline => P.line;

class _OptionTile<T> extends StatelessWidget {
  final T value;
  final String title;
  final bool selected;
  final Color? dotColor;
  final IconData? icon;
  final bool showDivider;
  final VoidCallback onTap;

  const _OptionTile({
    required this.value,
    required this.title,
    required this.selected,
    required this.showDivider,
    required this.onTap,
    this.dotColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? P.fieldSel : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Column(
            children: [
              Row(
                children: [
                  if (dotColor != null)
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    )
                  else
                    Icon(
                      icon ?? Icons.circle_outlined,
                      size: 19,
                      color: selected ? P.text : _textSec,
                    ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: selected ? P.text : _text,
                        fontSize: 15,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 21,
                    height: 21,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? P.text : Colors.transparent,
                      border: Border.all(
                        color: selected ? P.text : _textDim,
                        width: selected ? 0 : 1.2,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: P.onAccent,
                          )
                        : null,
                  ),
                ],
              ),
              if (showDivider && !selected)
                Padding(
                  padding: EdgeInsets.only(top: 13, left: 32),
                  child: Divider(height: 1, thickness: 0.6, color: _hairline),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------

class AddPage extends StatefulWidget {
  /// When set, the page edits this task instead of creating a new one.
  final DailyTask? task;

  /// New: initial date (defaults to the Calendar's selected date).
  /// Edit: the date the task currently lives on.
  final Jalali? date;

  const AddPage({super.key, this.task, this.date});

  /// Simple bottom-sheet style route (used for editing and for the empty
  /// state button). The nav bar keeps using its own iOS-style transition.
  static Future<void> open(
    BuildContext context, {
    DailyTask? task,
    Jalali? date,
  }) {
    return showIosSheet<void>(context, AddPage(task: task, date: date));
  }

  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  /// Holiday lookups are not cheap (Hijri conversion), so they are cached.
  final Map<String, bool> _holidayCache = {};
  final Jalali _today = Jalali.now();

  late Jalali _date;
  TimeOfDay? _time;
  DailyPriority _priority = DailyPriority.normal;
  DailyReminder _reminder = DailyReminder.none;
  DailyRepeat _repeat = DailyRepeat.none;

  bool get _editing => widget.task != null;

  @override
  void initState() {
    super.initState();
    _date = widget.date ?? CalendarView.sharedSelectedDate.value;

    final task = widget.task;
    if (task != null) {
      _nameCtrl.text = task.title;
      _descCtrl.text = task.note;
      _time = task.time;
      _priority = task.priority;
      _reminder = task.reminder;
      _repeat = task.repeat;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  bool _isHoliday(Jalali d) {
    return _holidayCache.putIfAbsent(
      '${d.year}/${d.month}/${d.day}',
      () => OccasionData.forDate(d).any((o) => o.type == OccasionType.holiday),
    );
  }

  // ---------- actions ----------

  /// Date / time picker: opens from the bottom of the screen.
  Future<void> _openPicker({required bool startAtTime}) async {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();

    final result = await showDateTimeSheet(
      context,
      date: _date,
      time: _time,
      today: _today,
      isHoliday: _isHoliday,
      startAtTime: startAtTime,
    );

    if (result == null || !mounted) return;
    setState(() {
      _date = result.date;
      if (result.setTime) _time = result.time;
    });
  }

  Future<T?> _pickOption<T>({
    required String title,
    required String subtitle,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    Color Function(T)? dot,
    IconData Function(T)? leadingIcon,
  }) {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      elevation: 0,
      builder: (ctx) => Directionality(
        textDirection: AppSettings.instance.direction,
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: SurfacePanel(
            radius: BorderRadius.circular(28),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 34,
                      height: 4,
                      decoration: BoxDecoration(
                        color: P.ov(0.24),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    title,
                    style: TextStyle(
                      color: _text,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: _textSec,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (var i = 0; i < values.length; i++)
                    _OptionTile<T>(
                      value: values[i],
                      title: label(values[i]),
                      selected: values[i] == selected,
                      dotColor: dot?.call(values[i]),
                      icon: leadingIcon?.call(values[i]),
                      showDivider: i != values.length - 1,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.pop(ctx, values[i]);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Future<void> _chooseCategory() async {
    final v = await _pickOption<DailyPriority>(
      title: tr('category'),
      subtitle: tr('priority_sub'),
      values: DailyPriority.values,
      selected: _priority,
      label: (p) => p.en,
      dot: (p) => p.dotColor,
      leadingIcon: (p) => switch (p) {
        DailyPriority.high => Icons.priority_high_rounded,
        DailyPriority.medium => Icons.flag_rounded,
        DailyPriority.normal => Icons.remove_rounded,
      },
    );
    if (v != null && mounted) setState(() => _priority = v);
  }

  Future<void> _chooseRepeat() async {
    final v = await _pickOption<DailyRepeat>(
      title: tr('repeat'),
      subtitle: tr('repeat_activity_sub'),
      values: DailyRepeat.values,
      selected: _repeat,
      label: (r) => r.en,
      leadingIcon: (r) => switch (r) {
        DailyRepeat.none => Icons.do_not_disturb_on_outlined,
        DailyRepeat.daily => Icons.today_rounded,
        DailyRepeat.weekly => Icons.view_week_rounded,
        DailyRepeat.monthly => Icons.calendar_month_rounded,
        DailyRepeat.yearly => Icons.event_repeat_rounded,
      },
    );
    if (v != null && mounted) setState(() => _repeat = v);
  }

  Future<void> _chooseReminder() async {
    final v = await _pickOption<DailyReminder>(
      title: tr('reminder'),
      subtitle: tr('reminder_sub'),
      values: DailyReminder.values,
      selected: _reminder,
      label: (r) => r.en,
      leadingIcon: (r) => switch (r) {
        DailyReminder.none => Icons.notifications_off_outlined,
        DailyReminder.atTime => Icons.notifications_active_outlined,
        DailyReminder.min10 => Icons.alarm_rounded,
        DailyReminder.min30 => Icons.alarm_on_rounded,
        DailyReminder.hour1 => Icons.schedule_rounded,
        DailyReminder.alarm => Icons.alarm_add_rounded,
      },
    );
    if (v != null && mounted) setState(() => _reminder = v);
  }

  void _clearTime() {
    HapticFeedback.selectionClick();
    setState(() {
      _time = null;
      _reminder = DailyReminder.none;
    });
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final title = _nameCtrl.text.trim();
    final note = _descCtrl.text.trim();
    final reminder = _time == null ? DailyReminder.none : _reminder;
    final store = DailyStore.instance;

    if (_editing) {
      store.update(
        widget.task!,
        oldDate: widget.date ?? _date,
        newDate: _date,
        title: title,
        time: _time,
        priority: _priority,
        reminder: reminder,
        note: note,
      );
    } else {
      store.add(
        title: title,
        date: _date,
        time: _time,
        priority: _priority,
        reminder: reminder,
        repeat: _repeat,
        note: note,
      );
    }

    // Jump to the day the task was saved on, so it is visible right away.
    if (!sameJalali(CalendarView.sharedSelectedDate.value, _date)) {
      CalendarView.sharedSelectedDate.value = _date;
    }

    HapticFeedback.lightImpact();
    if (mounted) Navigator.pop(context);
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final timeSet = _time != null;
    final isToday = sameJalali(_date, _today);
    final dateValue =
        '${isToday ? '${tr('today')} · ' : ''}${fmtJalali(_date, year: false)}';

    return SheetFrame(
      title: _editing ? tr('edit_activity') : tr('now_activity'),
      onSave: _save,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameCtrl,
              cursorColor: P.text,
              cursorErrorColor: kFormError,
              style: TextStyle(color: _text, fontSize: 17),
              textInputAction: TextInputAction.done,
              maxLength: 80,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
              onFieldSubmitted: (_) => _save(),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? tr('enter_name') : null,
              decoration: formInput(tr('activity_name')),
            ),
            const SizedBox(height: 14),
            FormRow(
              label: tr('date'),
              value: dateValue,
              last: false,
              onTap: () => _openPicker(startAtTime: false),
            ),
            FormRow(
              label: tr('time'),
              value: timeSet ? fmtTime24(_time!) : tr('not_set'),
              dim: !timeSet,
              first: false,
              onTap: () => _openPicker(startAtTime: true),
              trailing: timeSet
                  ? GestureDetector(
                      onTap: _clearTime,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(Icons.close_rounded, size: 20, color: _textSec),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 14),
            FormRow(
              label: tr('category'),
              value: _priority.label,
              dot: _priority.dotColor,
              last: _editing,
              onTap: _chooseCategory,
            ),
            if (!_editing)
              FormRow(
                label: tr('repeat'),
                value: _repeat.label,
                dim: _repeat == DailyRepeat.none,
                first: false,
                onTap: _chooseRepeat,
              ),
            const SizedBox(height: 14),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: timeSet ? 1 : 0.4,
              child: IgnorePointer(
                ignoring: !timeSet,
                child: FormRow(
                  label: tr('reminder'),
                  value: _reminder.label,
                  dim: _reminder == DailyReminder.none,
                  onTap: _chooseReminder,
                ),
              ),
            ),
            if (!timeSet)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                child: Text(
                  tr('set_time_first'),
                  style: TextStyle(color: _textDim, fontSize: 12),
                ),
              ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descCtrl,
              minLines: 4,
              maxLines: 6,
              maxLength: 500,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              cursorColor: P.text,
              style: TextStyle(color: _text, fontSize: 16),
              decoration: formInput(tr('description')),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom sheet: "Pick a date" -> "Pick a time" (24-hour)
// ---------------------------------------------------------------------------

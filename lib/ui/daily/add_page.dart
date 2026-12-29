import '../../core/voice/voice_controller.dart';
import '../../core/settings/fx.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/calendar/liva_calendar.dart';

import '../../data/stores/daily_store.dart';
import '../../core/utils/format.dart';
import '../../widgets/glass_panel.dart' show SurfacePanel;
import '../../widgets/pickers.dart' show showDateTimeSheet;
import '../../widgets/sheet_frame.dart';
import '../calendar/calendar_view.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../../widgets/liva_icons.dart';
import '../money/money_widgets.dart' show Segmented;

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
  final LivaIcon? icon;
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
                    LivaIconView(
                      icon ?? LivaIcons.circle,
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
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: Fx.d(160),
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
                        ? LivaIconView(
                            LivaIcons.check,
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

  /// New activity that goes straight into this collection (the form then
  /// has no Plan / Collection switch).
  final String? collectionId;

  /// Filled from a voice card; [onSaved] removes that card.
  final VoiceDraft? voice;
  final VoidCallback? onSaved;

  const AddPage({
    super.key,
    this.task,
    this.date,
    this.collectionId,
    this.voice,
    this.onSaved,
  });

  /// Simple bottom-sheet style route (used for editing and for the empty
  /// state button). The nav bar keeps using its own iOS-style transition.
  static Future<void> open(
    BuildContext context, {
    DailyTask? task,
    Jalali? date,
    String? collectionId,
  }) {
    return showIosSheet<void>(
      context,
      AddPage(task: task, date: date, collectionId: collectionId),
    );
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

  /// Creating a collection instead of a single plan.
  bool _isCollection = false;
  String? _collectionId;

  bool get _editing => widget.task != null;

  /// The Plan / Collection switch only exists when creating from scratch.
  bool get _showKindSwitch =>
      !_editing && widget.collectionId == null && _editingDraft == null;

  /// A task of the new collection whose details are being edited. The sheet
  /// swaps its content in place (no second sheet on top).
  TaskDraft? _editingDraft;
  _CollectionStash? _stash;

  // New collection form
  static const int _maxTasks = 10;
  final _collNoteCtrl = TextEditingController();
  final _taskCtrl = TextEditingController();
  final List<TaskDraft> _drafts = [];

  @override
  void initState() {
    super.initState();
    _date = widget.date ?? CalendarView.sharedSelectedDate.value;
    _collectionId = widget.collectionId;

    final task = widget.task;
    if (task != null) {
      _nameCtrl.text = task.title;
      _descCtrl.text = task.note;
      _time = task.time;
      _priority = task.priority;
      _reminder = task.reminder;
      _repeat = task.repeat;
      _collectionId = task.collectionId;
    }

    final v = widget.voice;
    if (v != null) {
      final m = v.item.minutes;
      _nameCtrl.text = v.item.title;
      _date = v.date;
      if (m != null) _time = TimeOfDay(hour: m ~/ 60, minute: m % 60);
      _reminder = DailyReminder.values[v.item.remind];
      _repeat = DailyRepeat.values[v.item.repeat];
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _collNoteCtrl.dispose();
    _taskCtrl.dispose();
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
    LivaIcon Function(T)? leadingIcon,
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
        DailyPriority.high => LivaIcons.priority,
        DailyPriority.medium => LivaIcons.flag,
        DailyPriority.normal => LivaIcons.minus,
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
        DailyRepeat.none => LivaIcons.minusCircle,
        DailyRepeat.daily => LivaIcons.today,
        DailyRepeat.weekly => LivaIcons.viewWeek,
        DailyRepeat.monthly => LivaIcons.calendar,
        DailyRepeat.yearly => LivaIcons.calendarRepeat,
      },
    );
    if (v != null && mounted) setState(() => _repeat = v);
  }

  Future<void> _chooseReminder() async {
    final v = await _pickOption<DailyReminder>(
      title: tr('reminder'),
      subtitle: tr('reminder_sub'),
      values: [
        for (final r in DailyReminder.values)
          if (r != DailyReminder.alarm) r,
      ],
      selected: _reminder == DailyReminder.alarm
          ? DailyReminder.atTime
          : _reminder,
      label: (r) => r.en,
      leadingIcon: (r) => switch (r) {
        DailyReminder.none => LivaIcons.bellOff,
        DailyReminder.atTime => LivaIcons.bellRing,
        DailyReminder.min10 => LivaIcons.alarm,
        DailyReminder.min30 => LivaIcons.alarmOn,
        DailyReminder.hour1 => LivaIcons.clock,
        DailyReminder.alarm => LivaIcons.alarmAdd,
      },
    );
    if (v != null && mounted) setState(() => _reminder = v);
  }

  Future<void> _chooseCollection() async {
    final store = DailyStore.instance;
    final v = await _pickOption<String>(
      title: tr('collection'),
      subtitle: tr('collection_sub'),
      values: ['', ...store.collections.map((c) => c.id)],
      selected: _collectionId ?? '',
      label: (id) => id.isEmpty
          ? tr('collection_none')
          : (store.collectionById(id)?.title ?? ''),
      leadingIcon: (id) =>
          id.isEmpty ? LivaIcons.minusCircle : LivaIcons.briefcase,
    );
    if (v != null && mounted) {
      setState(() => _collectionId = v.isEmpty ? null : v);
    }
  }

  // ---------- New collection: tasks ----------

  void _addDraft({bool silent = false}) {
    final text = _taskCtrl.text.trim();
    if (text.isEmpty || _drafts.length >= _maxTasks) return;
    if (!silent) HapticFeedback.selectionClick();
    final draft = TaskDraft(title: text, date: _date);
    if (silent) {
      _drafts.add(draft);
      _taskCtrl.clear();
    } else {
      setState(() {
        _drafts.add(draft);
        _taskCtrl.clear();
      });
    }
  }

  void _removeDraft(TaskDraft draft) {
    HapticFeedback.selectionClick();
    setState(() => _drafts.remove(draft));
  }

  /// Shows the normal activity form (date, time, reminder, repeat, priority,
  /// description…) for one task of the new collection, in place.
  void _enterDraft(TaskDraft draft) {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    _stash = _CollectionStash(
      name: _nameCtrl.text,
      note: _descCtrl.text,
      date: _date,
      time: _time,
      priority: _priority,
      reminder: _reminder,
      repeat: _repeat,
    );
    setState(() {
      _editingDraft = draft;
      _nameCtrl.text = draft.title;
      _descCtrl.text = draft.note;
      _date = draft.date;
      _time = draft.time;
      _priority = draft.priority;
      _reminder = draft.reminder;
      _repeat = draft.repeat;
    });
  }

  /// Back to the collection form (✓ keeps the changes, Cancel drops them).
  void _leaveDraft() {
    final stash = _stash;
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _editingDraft = null;
      if (stash != null) {
        _nameCtrl.text = stash.name;
        _descCtrl.text = stash.note;
        _date = stash.date;
        _time = stash.time;
        _priority = stash.priority;
        _reminder = stash.reminder;
        _repeat = stash.repeat;
      }
      _stash = null;
    });
  }

  InputDecoration _bare(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: _textDim, fontSize: 17),
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
    filled: false,
    isDense: true,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(vertical: 14),
    errorStyle: TextStyle(color: kFormError, fontSize: 12),
  );

  String _draftSummary(TaskDraft d) {
    final parts = <String>[
      if (!sameJalali(d.date, _date)) fmtJalali(d.date, year: false),
      if (d.time != null) fmtTime24(d.time!),
      if (d.note.trim().isNotEmpty) d.note.trim().split('\n').first,
    ];
    return parts.join('  ·  ');
  }

  Widget _draftRow(TaskDraft d) {
    final summary = _draftSummary(d);
    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _enterDraft(d),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: d.priority.dotColor, width: 2),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: _text,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (summary.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _textSec, fontSize: 13),
                        ),
                      ],
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => _removeDraft(d),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: LivaIconView(
                      LivaIcons.close,
                      size: 19,
                      color: _textSec,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Divider(height: 1, thickness: 0.6, color: _hairline),
      ],
    );
  }

  /// "New collection": a card for the title + optional description, a card
  /// for the tasks (type one, tap +, repeat; tap a task for its details).
  List<Widget> _collectionForm(String dateValue) {
    final full = _drafts.length >= _maxTasks;
    final canAdd = _taskCtrl.text.trim().isNotEmpty && !full;

    return [
      _FormCard(
        label: tr('collection'),
        children: [
          TextFormField(
            controller: _nameCtrl,
            cursorColor: P.text,
            cursorErrorColor: kFormError,
            style: TextStyle(color: _text, fontSize: 17),
            textInputAction: TextInputAction.next,
            maxLength: 80,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? tr('enter_name') : null,
            decoration: _bare(tr('collection_name')),
          ),
          Divider(height: 1, thickness: 0.6, color: _hairline),
          TextField(
            controller: _collNoteCtrl,
            cursorColor: P.text,
            style: TextStyle(color: _text, fontSize: 16),
            minLines: 1,
            maxLines: 4,
            maxLength: 300,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: _bare(tr('collection_desc')),
          ),
        ],
      ),
      const SizedBox(height: 14),
      _FormCard(
        label: tr('collection_tasks'),
        children: [
          for (final d in _drafts) _draftRow(d),
          if (!full)
            Row(
              children: [
                GestureDetector(
                  onTap: canAdd ? _addDraft : null,
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: Fx.d(160),
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: canAdd ? P.text : P.ov(0.12),
                    ),
                    child: LivaIconView(
                      LivaIcons.add,
                      size: 17,
                      color: canAdd ? P.onAccent : _textSec,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: TextField(
                    controller: _taskCtrl,
                    cursorColor: P.text,
                    style: TextStyle(color: _text, fontSize: 16),
                    maxLength: 80,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addDraft(),
                    decoration: _bare(tr('task_hint')),
                  ),
                ),
              ],
            ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
        child: Text(
          full
              ? trp('tasks_limit', {'n': _maxTasks})
              : trp('tasks_more', {'n': _maxTasks - _drafts.length}),
          style: TextStyle(color: _textDim, fontSize: 13),
        ),
      ),
      const SizedBox(height: 14),
      FormRow(
        label: tr('date'),
        value: dateValue,
        onTap: () => _openPicker(startAtTime: false),
      ),
    ];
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

    // Editing a task of the new collection: keep the details in the draft
    // and go back to the collection form (nothing is saved yet).
    final draft = _editingDraft;
    if (draft != null) {
      draft
        ..title = title
        ..date = _date
        ..time = _time
        ..priority = _priority
        ..reminder = reminder
        ..repeat = _repeat
        ..note = note;
      HapticFeedback.lightImpact();
      _leaveDraft();
      return;
    }

    if (_isCollection && _showKindSwitch) {
      // A task typed but not added yet still counts.
      _addDraft(silent: true);
      store.addCollection(
        title: title,
        date: _date,
        note: _collNoteCtrl.text,
        tasks: _drafts,
      );
      widget.onSaved?.call();
      if (!sameJalali(CalendarView.sharedSelectedDate.value, _date)) {
        CalendarView.sharedSelectedDate.value = _date;
      }
      HapticFeedback.lightImpact();
      if (mounted) Navigator.pop(context);
      return;
    }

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
        collectionId: _collectionId,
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
        collectionId: _collectionId,
      );
    }

    // Jump to the day the task was saved on, so it is visible right away.
    if (!sameJalali(CalendarView.sharedSelectedDate.value, _date)) {
      CalendarView.sharedSelectedDate.value = _date;
    }

    widget.onSaved?.call();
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

    final collectionMode = _isCollection && _showKindSwitch;
    final inCollection = DailyStore.instance.collectionById(_collectionId);
    final showCollectionRow =
        !collectionMode &&
        widget.collectionId == null &&
        _editingDraft == null &&
        (inCollection != null || DailyStore.instance.collections.isNotEmpty);

    return SheetFrame(
      title: _editing || _editingDraft != null
          ? tr('edit_activity')
          : collectionMode
          ? tr('new_collection')
          : widget.collectionId != null
          ? tr('add_to_collection')
          : tr('new_activity'),
      onSave: _save,
      onCancel: _editingDraft != null ? _leaveDraft : null,
      child: Form(
        key: _formKey,
        child: AnimatedSwitcher(
          duration: Fx.d(240),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, ?current],
          ),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.05, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: Column(
            key: ValueKey(_editingDraft != null),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_showKindSwitch) ...[
                Segmented(
                  labels: [tr('kind_plan'), tr('kind_collection')],
                  index: _isCollection ? 1 : 0,
                  idle: P.field,
                  selected: P.fieldSel,
                  selectedText: P.text,
                  onChanged: (i) {
                    HapticFeedback.selectionClick();
                    setState(() => _isCollection = i == 1);
                  },
                ),
                const SizedBox(height: 14),
              ],
              if (widget.collectionId != null && inCollection != null) ...[
                _CollectionChip(title: inCollection.title),
                const SizedBox(height: 14),
              ],
              if (collectionMode)
                ..._collectionForm(dateValue)
              else ...[
                TextFormField(
                  controller: _nameCtrl,
                  cursorColor: P.text,
                  cursorErrorColor: kFormError,
                  style: TextStyle(color: _text, fontSize: 17),
                  textInputAction: TextInputAction.done,
                  maxLength: 80,
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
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
                            child: LivaIconView(
                              LivaIcons.close,
                              size: 20,
                              color: _textSec,
                            ),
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
                  duration: Fx.d(200),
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
                  buildCounter: (
                    _, {
                    required currentLength,
                    required isFocused,
                    maxLength,
                  }) => null,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  cursorColor: P.text,
                  style: TextStyle(color: _text, fontSize: 16),
                  decoration: formInput(tr('description')),
                ),
                if (showCollectionRow) ...[
                  const SizedBox(height: 14),
                  FormRow(
                    label: tr('collection'),
                    value: inCollection?.title ?? tr('collection_none'),
                    dim: inCollection == null,
                    onTap: _chooseCollection,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Collection-level values parked while one task's details are edited.
class _CollectionStash {
  final String name;
  final String note;
  final Jalali date;
  final TimeOfDay? time;
  final DailyPriority priority;
  final DailyReminder reminder;
  final DailyRepeat repeat;

  const _CollectionStash({
    required this.name,
    required this.note,
    required this.date,
    required this.time,
    required this.priority,
    required this.reminder,
    required this.repeat,
  });
}

/// Shows which collection a new activity is being added to.
class _CollectionChip extends StatelessWidget {
  final String title;

  const _CollectionChip({required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: P.field,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          LivaIconView(LivaIcons.briefcase, size: 20, color: _textSec),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _text,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom sheet: "Pick a date" -> "Pick a time" (24-hour)
// ---------------------------------------------------------------------------

/// A rounded card with a small label on top (like the Telegram poll form).
class _FormCard extends StatelessWidget {
  final String label;
  final List<Widget> children;

  const _FormCard({required this.label, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 2),
      decoration: BoxDecoration(
        color: P.field,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: _textSec,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          ...children,
        ],
      ),
    );
  }
}

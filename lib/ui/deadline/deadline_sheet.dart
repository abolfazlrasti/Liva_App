import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../core/utils/format.dart';
import '../../data/stores/deadline_store.dart';
import '../../widgets/sheet_frame.dart';
import '../../widgets/pickers.dart';
import '../../core/theme/palette.dart';
import '../../routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../calendar/calendar_view.dart'; // OccasionData / OccasionType


/// Keeps only digits (Persian / Arabic digits are converted) and groups them
/// by thousands while typing: 10000000 -> 10,000,000
class _ThousandsFormatter extends TextInputFormatter {
  static String toLatin(String s) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final c in s.runes) {
      final ch = String.fromCharCode(c);
      final i = fa.indexOf(ch);
      final j = ar.indexOf(ch);
      b.write(i >= 0 ? '$i' : (j >= 0 ? '$j' : ch));
    }
    return b.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = toLatin(newValue.text).replaceAll(RegExp(r'[^0-9]'), '');
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    final text = buf.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class DeadlineSheet extends StatefulWidget {
  /// When set, the sheet edits this deadline instead of creating a new one.
  final Deadline? deadline;

  const DeadlineSheet({super.key, this.deadline});

  /// Slides up from the bottom, like the Daily "New Page" sheet.
  static Future<void> open(BuildContext context, {Deadline? deadline}) {
    return showIosSheet<void>(context, DeadlineSheet(deadline: deadline));
  }

  @override
  State<DeadlineSheet> createState() => _DeadlineSheetState();
}

class _DeadlineSheetState extends State<DeadlineSheet> {
  static const _edge = 12.0;

  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  final Map<String, bool> _holidayCache = {};
  final Jalali _today = Jalali.now();

  late Jalali _date;
  TimeOfDay? _time;
  DeadlineCategory _category = DeadlineCategory.other;
  DeadlineRepeat _repeat = DeadlineRepeat.none;
  DeadlineAlert _alert = DeadlineAlert.none;

  bool get _editing => widget.deadline != null;

  @override
  void initState() {
    super.initState();
    final d = widget.deadline;
    _date = d?.date ?? _today;
    if (d != null) {
      _titleCtrl.text = d.title;
      _noteCtrl.text = d.note;
      _time = d.time;
      _category = d.category;
      _repeat = d.repeat;
      _alert = d.alert;
      if (d.amount != null) {
        _amountCtrl.text = _ThousandsFormatter()
            .formatEditUpdate(
              TextEditingValue.empty,
              TextEditingValue(text: '${d.amount}'),
            )
            .text;
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  bool _isHoliday(Jalali d) {
    return _holidayCache.putIfAbsent(
      '${d.year}/${d.month}/${d.day}',
      () => OccasionData.forDate(d).any((o) => o.type == OccasionType.holiday),
    );
  }

  // ---------- actions ----------

  Future<void> _openPicker({required bool startAtTime}) async {
    final result = await showDateTimeSheet(
      context,
      date: _date,
      time: _time,
      today: _today,
      isHoliday: _isHoliday,
      startAtTime: startAtTime,
      dateTitle: tr('date_deadline'),
      timeTitle: tr('time_deadline'),
      doneLabel: tr('confirm'),
      dateSummary: (d) => trp('dl_sum_date', {'d': fmtJalali(d)}),
      timeSummary: (d, t) =>
          trp('dl_sum_time', {'d': fmtJalali(d), 't': fmtTime24(t)}),
    );

    if (result == null || !mounted) return;
    setState(() {
      _date = result.date;
      if (result.setTime) _time = result.time;
    });
  }

  Future<void> _chooseCategory() async {
    final v = await showGlassOptions<DeadlineCategory>(
      context: context,
      title: tr('category'),
      subtitle: tr('deadline_category_sub'),
      values: DeadlineCategory.values,
      selected: _category,
      label: (c) => c.label,
      leading: (c) => Icon(c.icon, color: P.text, size: 22),
    );
    if (v != null && mounted) setState(() => _category = v);
  }

  Future<void> _chooseAlert() async {
    final v = await showGlassOptions<DeadlineAlert>(
      context: context,
      title: tr('alarm'),
      subtitle: tr('alarm_sub'),
      values: DeadlineAlert.values,
      selected: _alert,
      label: (a) => a.label,
      leading: (a) => Icon(
        a == DeadlineAlert.none ? Icons.alarm_off_rounded : Icons.alarm_rounded,
        color: P.text,
        size: 22,
      ),
    );
    if (v != null && mounted) setState(() => _alert = v);
  }

  Future<void> _chooseRepeat() async {
    final v = await showGlassOptions<DeadlineRepeat>(
      context: context,
      title: tr('repeat'),
      subtitle: tr('repeat_sub'),
      values: DeadlineRepeat.values,
      selected: _repeat,
      label: (r) => r.label,
    );
    if (v != null && mounted) setState(() => _repeat = v);
  }

  void _clearTime() {
    HapticFeedback.selectionClick();
    setState(() => _time = null);
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final title = _titleCtrl.text.trim();
    final note = _noteCtrl.text.trim();
    final digits = _ThousandsFormatter.toLatin(
      _amountCtrl.text,
    ).replaceAll(RegExp(r'[^0-9]'), '');
    final amount = digits.isEmpty ? null : int.tryParse(digits);
    final store = DeadlineStore.instance;

    if (_editing) {
      store.update(
        widget.deadline!,
        title: title,
        category: _category,
        date: _date,
        time: _time,
        amount: amount,
        repeat: _repeat,
        note: note,
        alert: _alert,
      );
    } else {
      store.add(
        title: title,
        category: _category,
        date: _date,
        time: _time,
        amount: amount,
        repeat: _repeat,
        note: note,
        alert: _alert,
      );
    }

    HapticFeedback.lightImpact();
    Navigator.pop(context);
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final timeSet = _time != null;
    final days = daysBetween(_today, _date);
    final dateValue = '${fmtJalali(_date, year: false)} · ${daysText(days)}';

    return SheetFrame(
      title: _editing ? tr('edit_deadline') : tr('new_deadline'),
      onSave: _save,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _titleCtrl,
              cursorColor: P.text,
              style: TextStyle(color: P.text, fontSize: 16),
              textInputAction: TextInputAction.done,
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? tr('enter_title') : null,
              decoration: formInput(tr('deadline_title_hint')),
            ),
            const SizedBox(height: 14),
            FormRow(
              label: tr('category'),
              value: _category.label,
              valueIcon: Icon(_category.icon, size: 18, color: P.textSec),
              last: false,
              onTap: _chooseCategory,
            ),
            FormRow(
              label: tr('due_date'),
              value: dateValue,
              first: false,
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
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: P.textSec,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amountCtrl,
              cursorColor: P.text,
              keyboardType: TextInputType.number,
              inputFormatters: [_ThousandsFormatter()],
              style: TextStyle(color: P.text, fontSize: 16),
              decoration: formInput(
                tr('amount_optional'),
                suffix: tr('toman'),
              ),
            ),
            const SizedBox(height: 14),
            FormRow(
              label: tr('alarm'),
              value: _alert.label,
              dim: _alert == DeadlineAlert.none,
              onTap: _chooseAlert,
            ),
            const SizedBox(height: 14),
            FormRow(
              label: tr('repeat'),
              value: _repeat.label,
              dim: _repeat == DeadlineRepeat.none,
              onTap: _chooseRepeat,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _noteCtrl,
              minLines: 4,
              maxLines: 6,
              keyboardType: TextInputType.multiline,
              cursorColor: P.text,
              style: TextStyle(color: P.text, fontSize: 15),
              decoration: formInput(tr('optional_description')),
            ),
          ],
        ),
      ),
    );
  }
}

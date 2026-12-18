import '../core/settings/fx.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPicker;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../core/calendar/liva_calendar.dart';

import '../core/l10n/strings.dart';
import '../core/settings/app_settings.dart';
import '../core/theme/palette.dart';
import '../core/utils/format.dart';
import 'glass_panel.dart';
import 'liva_icons.dart';

Color get kBackground => P.bg;
Color get kText => P.text;
Color get kTextSec => P.textSec;
Color get kTextDim => P.textDim;
const kError = Color(0xFFFF7777);
Color get kField => P.field;
Color get kGlassBorder => P.line;
Color get _selectedField => P.fieldSel;

// ---------------------------------------------------------------------------

Future<T?> showGlassOptions<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  required List<T> values,
  required T selected,
  required String Function(T) label,
  Widget Function(T)? leading,
  TextDirection? textDirection,
}) {
  FocusScope.of(context).unfocus();
  HapticFeedback.selectionClick();

  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    elevation: 0,
    builder: (ctx) => Directionality(
      textDirection: textDirection ?? AppSettings.instance.direction,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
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
                                            color: kText,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                                                color: kTextSec,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  for (var i = 0; i < values.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i == values.length - 1 ? 0 : 2,
                      ),
                      child: Material(
                        color: values[i] == selected
                            ? _selectedField
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.pop(ctx, values[i]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 13,
                            ),
                            child: Row(
                              children: [
                                if (leading != null) ...[
                                  leading(values[i]),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  child: Text(
                                    label(values[i]),
                                    style: TextStyle(
                                                                            color: kText,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                AnimatedContainer(
                                  duration: Fx.d(160),
                                  width: 21,
                                  height: 21,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: values[i] == selected
                                        ? P.text
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: values[i] == selected
                                          ? P.text
                                          : kTextDim,
                                      width: values[i] == selected ? 0 : 1.2,
                                    ),
                                  ),
                                  child: values[i] == selected
                                      ? LivaIconView(
                                          LivaIcons.check,
                                          size: 14,
                                          color: P.onAccent,
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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

// ---------------------------------------------------------------------------
// Date -> time bottom sheet (24-hour)
// ---------------------------------------------------------------------------

class PickResult {
  final Jalali date;
  final TimeOfDay? time;

  /// true when the user finished on the time step (time is valid).
  final bool setTime;

  const PickResult(this.date, this.time, this.setTime);
}

Future<PickResult?> showDateTimeSheet(
  BuildContext context, {
  required Jalali date,
  TimeOfDay? time,
  required Jalali today,
  required bool startAtTime,
  bool Function(Jalali)? isHoliday,
  String? dateTitle,
  String? timeTitle,
  String? doneLabel,
  String Function(Jalali)? dateSummary,
  String Function(Jalali, TimeOfDay)? timeSummary,
}) {
  FocusScope.of(context).unfocus();
  HapticFeedback.selectionClick();

  return showModalBottomSheet<PickResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    elevation: 0,
    builder: (_) => _DateTimeSheet(
      initialDate: date,
      initialTime: time,
      today: today,
      isHoliday: isHoliday ?? (_) => false,
      startAtTime: startAtTime,
      dateTitle: dateTitle ?? tr('pick_date'),
      timeTitle: timeTitle ?? tr('pick_time'),
      doneLabel: doneLabel ?? tr('done'),
      dateSummary:
          dateSummary ?? (d) => trp('act_sum_date', {'d': fmtJalali(d)}),
      timeSummary:
          timeSummary ??
          (d, t) => trp('act_sum_time', {'d': fmtJalali(d), 't': fmtTime24(t)}),
    ),
  );
}

class _DateTimeSheet extends StatefulWidget {
  final Jalali initialDate;
  final TimeOfDay? initialTime;
  final Jalali today;
  final bool Function(Jalali) isHoliday;
  final bool startAtTime;
  final String dateTitle;
  final String timeTitle;
  final String doneLabel;
  final String Function(Jalali) dateSummary;
  final String Function(Jalali, TimeOfDay) timeSummary;

  const _DateTimeSheet({
    required this.initialDate,
    required this.initialTime,
    required this.today,
    required this.isHoliday,
    required this.startAtTime,
    required this.dateTitle,
    required this.timeTitle,
    required this.doneLabel,
    required this.dateSummary,
    required this.timeSummary,
  });

  @override
  State<_DateTimeSheet> createState() => _DateTimeSheetState();
}

class _DateTimeSheetState extends State<_DateTimeSheet> {
  static const double _itemExtent = 48;

  late Jalali _date = widget.initialDate;
  int _step = 0; // 0 = date, 1 = time

  late int _hour; // 0..23
  late int _minute; // 0..59

  FixedExtentScrollController? _hourCtrl;
  FixedExtentScrollController? _minCtrl;

  @override
  void initState() {
    super.initState();
    final t = widget.initialTime ?? TimeOfDay.now();
    _hour = t.hour;
    _minute = t.minute;

    if (widget.startAtTime) {
      _step = 1;
      _createControllers();
    }
  }

  @override
  void dispose() {
    _hourCtrl?.dispose();
    _minCtrl?.dispose();
    super.dispose();
  }

  void _createControllers() {
    _hourCtrl?.dispose();
    _minCtrl?.dispose();
    _hourCtrl = FixedExtentScrollController(initialItem: _hour);
    _minCtrl = FixedExtentScrollController(initialItem: _minute);
  }

  void _goTo(int step) {
    HapticFeedback.selectionClick();
    if (step == 1) _createControllers();
    setState(() => _step = step);
  }

  TimeOfDay get _pickedTime => TimeOfDay(hour: _hour, minute: _minute);

  void _done() {
    final isTime = _step == 1;
    Navigator.pop(
      context,
      PickResult(_date, isTime ? _pickedTime : null, isTime),
    );
  }

  Widget _wheel({
    required FixedExtentScrollController controller,
    required int count,
    required ValueChanged<int> onChanged,
  }) {
    return Expanded(
      child: CupertinoPicker(
        scrollController: controller,
        itemExtent: _itemExtent,
        looping: true,
        diameterRatio: 1.7,
        squeeze: 1.1,
        useMagnifier: true,
        magnification: 1.12,
        selectionOverlay: const SizedBox.shrink(),
        onSelectedItemChanged: (i) {
          HapticFeedback.selectionClick();
          onChanged(((i % count) + count) % count);
        },
        children: [
          for (var i = 0; i < count; i++)
            Center(
              child: Text(
                i.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontFamily: 'inter',
fontFamilyFallback: const ['Vazirmatn'],
                  fontSize: 26,
                  fontWeight: FontWeight.w500,
                  color: kText,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _wheels() {
    final line = BorderSide(color: P.ov(0.2), width: 1);

    return SizedBox(
      height: 216,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: _itemExtent,
            decoration: BoxDecoration(
              border: Border.symmetric(horizontal: line),
            ),
          ),
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                P.onAccent,
                P.onAccent,
                Colors.transparent,
              ],
              stops: [0, 0.32, 0.68, 1],
            ).createShader(rect),
            child: Row(
              children: [
                _wheel(
                  controller: _hourCtrl!,
                  count: 24,
                  onChanged: (i) => setState(() => _hour = i),
                ),
                SizedBox(
                  width: 28,
                  child: Center(
                    child: Text(
                      ':',
                      style: TextStyle(
                        fontFamily: 'inter',
fontFamilyFallback: const ['Vazirmatn'],
                        fontSize: 26,
                        fontWeight: FontWeight.w500,
                        color: kText,
                      ),
                    ),
                  ),
                ),
                _wheel(
                  controller: _minCtrl!,
                  count: 60,
                  onChanged: (i) => setState(() => _minute = i),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isTime = _step == 1;
    final summary = isTime
        ? widget.timeSummary(_date, _pickedTime)
        : widget.dateSummary(_date);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SurfacePanel(
            radius: BorderRadius.circular(32),
            child: AnimatedSize(
              duration: Fx.d(220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                      child: SizedBox(
                        height: 56,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 48,
                              child: isTime
                                  ? IconButton(
                                      onPressed: () => _goTo(0),
                                      icon: LivaIconView(
                                        LivaIcons.chevronLeft,
                                        color: kText,
                                        size: 20,
                                      ),
                                    )
                                  : null,
                            ),
                            Expanded(
                              child: Center(
                                child: Text(
                                  isTime ? widget.timeTitle : widget.dateTitle,
                                  style: TextStyle(
                                                                        color: kText,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 48,
                              child: IconButton(
                                onPressed: () => Navigator.pop(context),
                                icon: LivaIconView(
                                  LivaIcons.close,
                                  color: kText,
                                  size: 24,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Container(
                      height: 1,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      color: kGlassBorder,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: kField,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          summary,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                                                        color: kText,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    if (!isTime)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 4, 22, 0),
                        child: _MiniCalendar(
                          selected: _date,
                          today: widget.today,
                          isHoliday: widget.isHoliday,
                          onSelect: (d) {
                            HapticFeedback.selectionClick();
                            setState(() => _date = d);
                          },
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 56),
                        child: _wheels(),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                      child: SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: Material(
                          color: P.text,
                          borderRadius: BorderRadius.circular(27),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(27),
                            onTap: _done,
                            child: Center(
                              child: Text(
                                widget.doneLabel,
                                style: TextStyle(
                                                                    color: P.onAccent,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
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
}

class _MiniCalendar extends StatefulWidget {
  final Jalali selected;
  final Jalali today;
  final bool Function(Jalali) isHoliday;
  final ValueChanged<Jalali> onSelect;

  const _MiniCalendar({
    required this.selected,
    required this.today,
    required this.isHoliday,
    required this.onSelect,
  });

  @override
  State<_MiniCalendar> createState() => _MiniCalendarState();
}

class _MiniCalendarState extends State<_MiniCalendar> {
  late Jalali _month = Jalali(widget.selected.year, widget.selected.month, 1);

  void _shift(int delta) {
    HapticFeedback.selectionClick();
    final index = _month.year * 12 + _month.month - 1 + delta;
    setState(() => _month = Jalali(index ~/ 12, index % 12 + 1, 1));
  }

  Widget _arrow(LivaIcon icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: LivaIconView(icon, size: 26, color: P.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final offset = _month.weekDay - 1;
    final length = _month.monthLength;
    final rows = ((offset + length) / 7).ceil();

    return Column(
      children: [
        // Month + year, Today shortcut and month navigation.
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    jMonth(_month),
                    style: TextStyle(
                                            fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: kText,
                    ),
                  ),
                  Text(
                    '${_month.year}',
                    style: TextStyle(
                      fontFamily: 'inter',
fontFamilyFallback: const ['Vazirmatn'],
                      fontSize: 11,
                      color: kTextSec,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() => _month = Jalali(widget.today.year, widget.today.month, 1));
                widget.onSelect(widget.today);
              },
              style: TextButton.styleFrom(
                foregroundColor: kTextSec,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 34),
              ),
              child: Text(
                tr('today'),
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(width: 4),
            _arrow(LivaIcons.chevronLeft, () => _shift(1)),
            _arrow(LivaIcons.chevronRight, () => _shift(-1)),
          ],
        ),
        const SizedBox(height: 10),
        Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Text(
                          weekdayLetter(i + 1),
                          style: TextStyle(
                                                        fontSize: 14,
                            color: i == 6 ? kError : kText,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              for (var r = 0; r < rows; r++)
                Row(
                  children: [
                    for (var c = 0; c < 7; c++)
                      Expanded(child: _cell(r * 7 + c - offset + 1, length)),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(int day, int length) {
    if (day < 1 || day > length) return const SizedBox(height: 46);

    final date = Jalali(_month.year, _month.month, day);
    final selected = sameJalali(date, widget.selected);
    final today = sameJalali(date, widget.today);
    final holiday = widget.isHoliday(date);

    return GestureDetector(
      onTap: () => widget.onSelect(date),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 46,
        child: Center(
          child: AnimatedContainer(
            duration: Fx.d(160),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? P.text : P.field,
              border: today && !selected
                  ? Border.all(color: P.ov(0.3))
                  : null,
            ),
            child: Center(
              child: Text(
                '$day',
                style: TextStyle(
                  fontFamily: 'inter',
fontFamilyFallback: const ['Vazirmatn'],
                  fontSize: 16,
                  fontWeight: selected || today
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: holiday
                      ? kError
                      : selected
                      ? P.onAccent
                      : kText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
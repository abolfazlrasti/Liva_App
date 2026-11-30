import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../../core/utils/layout.dart';
import '../../data/stores/daily_store.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/collapsible_header.dart';
import '../calendar/calendar_view.dart';
import 'add_page.dart';
import 'daily_detail_view.dart';
import '../../core/theme/palette.dart';
import '../../core/l10n/strings.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/swipe_tile.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/format.dart';
import 'daily_actions.dart';


Color get _background => P.bg;
Color get _card => P.surface;
Color get _primary => P.text;
Color get _secondary => P.textSec;
Color get _muted => P.textDim;
const _red = Color(0xFFFF7777);




enum _Filter {
  all(null),
  high(DailyPriority.high),
  medium(DailyPriority.medium),
  normal(DailyPriority.normal);

  final DailyPriority? priority;
  const _Filter(this.priority);

  String get label => priority == null ? tr('all') : priority!.label;
}

class DailyView extends StatefulWidget {
  static const String routeName = '/Daily';

  const DailyView({super.key});

  @override
  State<DailyView> createState() => _DailyViewState();
}

class _DailyViewState extends State<DailyView> {
  final DailyStore _store = DailyStore.instance;

  static final Map<String, bool> _holidayCache = {};

  static const double _pullThreshold = 40;
  static const double _tileGap = 7;

  late Jalali _today;
  late Jalali _selectedDate;
  late Jalali _displayedMonth;

  int _slideDir = 1;
  int _pendingShift = 0;
  double _tileWidth = 43;
  double _stripPadding = 18;

  double _headerHeight = 230;

  final ScrollController _stripController = ScrollController();

  bool _showCompleted = false;
  _Filter _filter = _Filter.all;


  String _dateKey(Jalali d) => '${d.year}/${d.month}/${d.day}';
  bool _sameDay(Jalali a, Jalali b) => _dateKey(a) == _dateKey(b);
  bool _isToday(Jalali d) => _sameDay(d, _today);
  int _monthIndex(Jalali d) => d.year * 12 + d.month - 1;
  bool _sameMonth(Jalali a, Jalali b) => _monthIndex(a) == _monthIndex(b);

  List<DailyTask> _tasksFor(Jalali date) => _store.tasksFor(date);

  List<DailyTask> get _tasks => _tasksFor(_selectedDate);

  bool _hasPending(Jalali date) => _store.hasPending(date);

  List<Jalali> get _monthDays {
    return List.generate(
      _displayedMonth.monthLength,
      (i) => Jalali(_displayedMonth.year, _displayedMonth.month, i + 1),
    );
  }

  bool _isHoliday(Jalali date) {
    return _holidayCache.putIfAbsent(
      _dateKey(date),
      () =>
          OccasionData.forDate(date).any((o) => o.type == OccasionType.holiday),
    );
  }

  String _timeText(TimeOfDay? t) => t == null ? '' : fmtTime24(t);


  @override
  void initState() {
    super.initState();

    _today = Jalali.now();
    _selectedDate = CalendarView.sharedSelectedDate.value;
    _displayedMonth = Jalali(_selectedDate.year, _selectedDate.month, 1);

    CalendarView.sharedSelectedDate.addListener(_onSharedDateChanged);
    _store.addListener(_onStoreChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToSelectedDate(animate: false);
    });
  }

  @override
  void dispose() {
    CalendarView.sharedSelectedDate.removeListener(_onSharedDateChanged);
    _store.removeListener(_onStoreChanged);
    _stripController.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }


  void _onSharedDateChanged() {
    if (!mounted) return;

    final date = CalendarView.sharedSelectedDate.value;
    final target = Jalali(date.year, date.month, 1);
    final monthChanged = !_sameMonth(target, _displayedMonth);

    setState(() {
      if (monthChanged) {
        _slideDir = _monthIndex(target) > _monthIndex(_displayedMonth) ? 1 : -1;
      }
      _selectedDate = date;
      _displayedMonth = target;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToSelectedDate(animate: !monthChanged);
    });
  }

  void _selectDate(Jalali date) {
    HapticFeedback.selectionClick();
    CalendarView.sharedSelectedDate.value = date;
  }

  void _goToToday() {
    HapticFeedback.selectionClick();
    final target = Jalali(_today.year, _today.month, 1);
    setState(() {
      _slideDir = _monthIndex(target) > _monthIndex(_displayedMonth) ? 1 : -1;
      _displayedMonth = target;
      _selectedDate = _today;
    });
    CalendarView.sharedSelectedDate.value = _today;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToSelectedDate(animate: false);
    });
  }


  void _scrollToSelectedDate({required bool animate}) {
    if (!_stripController.hasClients) return;
    if (!_sameMonth(_selectedDate, _displayedMonth)) return;

    final index = _selectedDate.day - 1;
    final position =
        _stripPadding +
        index * (_tileWidth + _tileGap) -
        _stripController.position.viewportDimension / 2 +
        _tileWidth / 2;

    final target = position.clamp(
      0.0,
      _stripController.position.maxScrollExtent,
    );

    if (animate) {
      _stripController.animateTo(
        target,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _stripController.jumpTo(target);
    }
  }

  bool _onStripScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.horizontal) return false;

    if (n is ScrollUpdateNotification) {
      if (n.dragDetails != null) {
        final m = n.metrics;
        final pastStart = m.minScrollExtent - m.pixels;
        final pastEnd = m.pixels - m.maxScrollExtent;
        final next = pastStart > _pullThreshold
            ? -1
            : pastEnd > _pullThreshold
            ? 1
            : 0;
        if (next != 0 && next != _pendingShift) {
          HapticFeedback.selectionClick();
        }
        _pendingShift = next;
      } else if (_pendingShift != 0) {
        final dir = _pendingShift;
        _pendingShift = 0;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _shiftMonth(dir);
        });
      }
    } else if (n is ScrollEndNotification) {
      _pendingShift = 0;
    }

    return false;
  }

  void _shiftMonth(int dir) {
    final index = _monthIndex(_displayedMonth) + dir;
    final month = Jalali(index ~/ 12, index % 12 + 1, 1);

    HapticFeedback.lightImpact();

    setState(() {
      _slideDir = dir;
      _displayedMonth = month;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_stripController.hasClients) return;
      final pos = _stripController.position;
      _stripController.jumpTo(
        dir > 0 ? pos.minScrollExtent : pos.maxScrollExtent,
      );
    });
  }


  bool _isOverdue(DailyTask task) {
    if (task.done || task.time == null) return false;

    final s = _selectedDate.toDateTime();
    final t = _today.toDateTime();

    final selectedDay = DateTime(s.year, s.month, s.day);
    final todayDay = DateTime(t.year, t.month, t.day);

    if (selectedDay.isBefore(todayDay)) return true;
    if (selectedDay.isAfter(todayDay)) return false;

    final now = TimeOfDay.now();
    return task.time!.hour * 60 + task.time!.minute <
        now.hour * 60 + now.minute;
  }

  int _compare(DailyTask a, DailyTask b) {
    if (a.time == null && b.time != null) return 1;
    if (a.time != null && b.time == null) return -1;

    if (a.time != null && b.time != null) {
      final am = a.time!.hour * 60 + a.time!.minute;
      final bm = b.time!.hour * 60 + b.time!.minute;
      if (am != bm) return am.compareTo(bm);
    }

    return a.priority.index.compareTo(b.priority.index);
  }

  void _toggleTask(DailyTask task) {
    HapticFeedback.selectionClick();
    _store.toggle(task); // saves to disk and notifies
  }

  Future<void> _deleteTask(DailyTask task) async {
    await deleteActivity(context, date: _selectedDate, task: task);
  }

  int _countFor(List<DailyTask> all, _Filter f) {
    return all
        .where(
          (t) => !t.done && (f.priority == null || t.priority == f.priority),
        )
        .length;
  }


  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final height = media.size.height;

    final compact = width < 360 || height < 680;
    final hp = width < 360 ? 12.0 : 18.0;

    _tileWidth = compact ? 39 : 43;
    _stripPadding = hp;

    final all = _tasks;
    final days = _monthDays;

    final showToday =
        !_isToday(_selectedDate) || !_sameMonth(_displayedMonth, _today);

    final listBottom = 18 + kNavBarSpace + media.viewPadding.bottom;

    return Scaffold(
      backgroundColor: _background,
      body: HeaderCollapse(child: Stack(
        children: [
          Positioned.fill(
            child: all.isEmpty
                ? Padding(
                    padding: EdgeInsets.only(top: _headerHeight),
                    child: _EmptyDaily(
                      onAdd: () => AddPage.open(context, date: _selectedDate),
                    ),
                  )
                : ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      hp,
                      _headerHeight + kHeaderGap,
                      hp,
                      listBottom,
                    ),
                    children: _buildListChildren(all),
                  ),
          ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: CollapsibleHeader(child: MeasureSize(
              onChange: (size) {
                if (!mounted) return;
                if ((size.height - _headerHeight).abs() > 0.5) {
                  setState(() => _headerHeight = size.height);
                }
              },
              child: BlurHeader(
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(hp, compact ? 8 : 12, hp, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tr('daily'),
                                    style: TextStyle(
                                      fontFamily: AppSettings.instance.isFa ? 'Vazirmatn' : 'inter',
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      color: _primary,
                                      letterSpacing: -0.8,
                                    ),
                                  ),
                                  if (_store.hasAny) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      fmtJalali(_selectedDate, year: false),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _secondary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (showToday)
                              IconButton(
                                onPressed: _goToToday,
                                tooltip: tr('today'),
                                style: IconButton.styleFrom(
                                  backgroundColor: _card,
                                  foregroundColor: _primary,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 22,
                                ),
                              ),
                          ],
                        ),
                      ),

                      if (_store.hasAny) ...[
                        Padding(
                          padding: EdgeInsets.fromLTRB(hp, compact ? 14 : 20, hp, 8),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: _buildMonthLabel(),
                          ),
                        ),
                        NotificationListener<ScrollNotification>(
                          onNotification: _onStripScroll,
                          child: SizedBox(
                            height: compact ? 56 : 64,
                            child: ListView.separated(
                              controller: _stripController,
                              padding: EdgeInsets.symmetric(horizontal: hp),
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: days.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: _tileGap),
                              itemBuilder: (context, index) {
                                return _DayTile(
                                  date: days[index],
                                  width: _tileWidth,
                                  compact: compact,
                                  selected: _sameDay(days[index], _selectedDate),
                                  today: _isToday(days[index]),
                                  holiday: _isHoliday(days[index]),
                                  hasTasks: _hasPending(days[index]),
                                  onTap: () => _selectDate(days[index]),
                                );
                              },
                            ),
                          ),
                        ),
                      ],

                      if (all.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.fromLTRB(hp, 14, hp, 0),
                          child: Row(
                            children: [
                              for (var i = 0; i < _Filter.values.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: _FilterChip(
                                    filter: _Filter.values[i],
                                    count: _countFor(all, _Filter.values[i]),
                                    selected: _filter == _Filter.values[i],
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _filter = _Filter.values[i]);
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
            )),
          ),
        ],
      )),
    );
  }

  List<Widget> _buildListChildren(List<DailyTask> all) {
    final visible = _filter.priority == null
        ? all
        : all.where((t) => t.priority == _filter.priority).toList();

    final pending = visible.where((t) => !t.done).toList()..sort(_compare);
    final completed = visible.where((t) => t.done).toList()..sort(_compare);

    final children = <Widget>[];

    if (pending.isEmpty) {
      children.add(
        _AllDone(
          text: _filter == _Filter.all
              ? tr('all_acts_done')
              : completed.isEmpty
              ? trp('none_in_cat', {'c': _filter.label})
              : trp('all_cat_done', {'c': _filter.label}),
          showIcon: _filter == _Filter.all,
        ),
      );
    } else {
      children.add(_buildGroup(pending));
    }

    if (completed.isNotEmpty) {
      children.add(const SizedBox(height: 14));
      children.add(
        _CompletedHeader(
          expanded: _showCompleted,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _showCompleted = !_showCompleted);
          },
        ),
      );
      children.add(
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _showCompleted
              ? Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _buildGroup(completed),
                )
              : const SizedBox(width: double.infinity),
        ),
      );
    }

    return children;
  }

  Widget _buildMonthLabel() {
    final key = ValueKey(_monthIndex(_displayedMonth));

    final label = Row(
      key: key,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          jMonth(_displayedMonth),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _primary,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          faDigits('${_displayedMonth.year}'),
          style: TextStyle(
            fontFamily: 'inter',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: _secondary,
          ),
        ),
      ],
    );

    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (current, previous) => Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) {
          final incoming = child.key == key;
          final dx = (incoming ? 0.5 : -0.5) * _slideDir;
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(dx, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: label,
      ),
    );
  }

  Widget _buildGroup(List<DailyTask> tasks) {
    return Column(
      children: [
        for (final task in tasks)
          _TaskTile(
            key: ValueKey(task.id),
            task: task,
            timeText: _timeText(task.time),
            overdue: _isOverdue(task),
            onToggle: () => _toggleTask(task),
            onEdit: () => Navigator.of(context).push(
              SlideFadeRoute<void>(
                builder: (_) => DailyDetailView(taskId: task.id, date: _selectedDate),
              ),
            ),
            onDelete: () => _deleteTask(task),
          ),
      ],
    );
  }
}


class _FilterChip extends StatelessWidget {
  final _Filter filter;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.filter,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dot = filter.priority?.dotColor;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        height: 38,
        decoration: BoxDecoration(
          color: selected ? P.text : P.surface,
          borderRadius: BorderRadius.circular(13),
          border: selected || !P.light
              ? null
              : Border.all(color: P.ov(0.07)),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dot != null) ...[
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: dot,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    filter.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? P.onAccent : _primary,
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Text(
                      faDigits('$count'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: selected ? P.onAccent.withValues(alpha: 0.6) : _muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _DayTile extends StatelessWidget {
  final Jalali date;
  final double width;
  final bool compact;
  final bool selected;
  final bool today;
  final bool holiday;
  final bool hasTasks;
  final VoidCallback onTap;

  const _DayTile({
    required this.date,
    required this.width,
    required this.compact,
    required this.selected,
    required this.today,
    required this.holiday,
    required this.hasTasks,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        width: width,
        decoration: BoxDecoration(
          color: selected ? P.text : P.surface,
          borderRadius: BorderRadius.circular(13),
          border: today && !selected
              ? Border.all(color: P.ov(0.34), width: 1)
              : (selected || !P.light)
              ? null
              : Border.all(color: P.ov(0.07)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  weekdayLetter(date.weekDay),
                  style: TextStyle(
                    fontSize: 10,
                    color: selected
                        ? P.onAccent.withValues(alpha: 0.6)
                        : holiday
                        ? _red
                        : _secondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  faDigits('${date.day}'),
                  style: TextStyle(
                    fontSize: compact ? 15 : 17,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? holiday
                              ? _red
                              : P.onAccent
                        : holiday
                        ? _red
                        : _primary,
                  ),
                ),
              ],
            ),
            if (hasTasks)
              Positioned(
                bottom: 4,
                child: Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? P.onAccent.withValues(alpha: 0.5) : P.ov(0.7),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}


class _TaskTile extends StatelessWidget {
  final DailyTask task;
  final String timeText;
  final bool overdue;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TaskTile({
    super.key,
    required this.task,
    required this.timeText,
    required this.overdue,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final done = task.done;
    final hasTime = timeText.isNotEmpty;
    final note = task.note.trim().split('\n').first;
    final hasNote = note.isNotEmpty;
    final boxColor = task.priority.dotColor;

    return SwipeTile(
      id: task.id,
      radius: 16,
      done: done,
      onDelete: onDelete,
      onToggle: onToggle,
      child: Material(
        color: _background,
        child: InkWell(
          onTap: onEdit,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onToggle,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(4, 14, 16, 14),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(7),
                        color: done ? P.text : Colors.transparent,
                        border: Border.all(
                          color: done ? P.text : boxColor,
                          width: 2,
                        ),
                      ),
                      child: popCheck(done, Icon(Icons.check_rounded, color: P.onAccent, size: 17)),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: AnimatedDefaultTextStyle(
                                duration: const Duration(milliseconds: 180),
                                style: TextStyle(
                                  fontFamily:
                                      AppSettings.instance.isFa ? 'Vazirmatn' : 'inter',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: done ? P.textSec : _primary,
                                ),
                                child: Text(
                                  task.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            if (task.repeat != DailyRepeat.none) ...[
                              const SizedBox(width: 8),
                              Icon(Icons.cached_rounded, size: 17, color: _muted),
                            ],
                          ],
                        ),
                        if (hasTime || hasNote) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              if (hasTime)
                                Text(
                                  timeText,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: overdue ? _red : _secondary,
                                  ),
                                ),
                              if (hasTime && hasNote) const SizedBox(width: 8),
                              if (hasNote)
                                Flexible(
                                  child: Text(
                                    note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12.5, color: _muted),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompletedHeader extends StatelessWidget {
  final bool expanded;
  final VoidCallback onTap;

  const _CompletedHeader({required this.expanded, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('completed'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _primary,
                ),
              ),
            ),
            AnimatedRotation(
              turns: expanded ? 0 : 0.25,
              duration: const Duration(milliseconds: 180),
              child: Icon(Icons.expand_more_rounded, color: _secondary, size: 24),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllDone extends StatelessWidget {
  final String text;
  final bool showIcon;

  const _AllDone({required this.text, required this.showIcon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Column(
        children: [
          if (showIcon) ...[
            Icon(
              Icons.check_circle_outline_rounded,
              color: P.text,
              size: 32,
            ),
            const SizedBox(height: 10),
          ],
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _secondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyDaily extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyDaily({required this.onAdd});

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.event_note_rounded,
    title: tr('empty_daily_title'),
    subtitle: tr('empty_daily_sub'),
    actionLabel: tr('now_activity'),
    onAction: onAdd,
  );
}

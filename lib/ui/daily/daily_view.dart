import '../../core/settings/fx.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/calendar/liva_calendar.dart';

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
import '../../widgets/glass_panel.dart' show radiusFor;
import '../../widgets/swipe_tile.dart';
import '../../core/settings/app_settings.dart';
import '../../core/utils/format.dart';
import 'daily_actions.dart';
import '../../widgets/liva_icons.dart';

Color get _background => P.bg;
Color get _card => P.surface;
Color get _primary => P.text;
Color get _secondary => P.textSec;
Color get _muted => P.textDim;
const _red = Color(0xFFFF7777);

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

  int _pendingShift = 0;
  double _tileWidth = 43;
  double _stripPadding = 18;

  double _headerHeight = 230;

  final ScrollController _stripController = ScrollController();

  bool _showCompleted = false;

  /// Collections whose activities are currently shown (collapsed by default).
  final Set<String> _openCollections = <String>{};

  String _dateKey(Jalali d) => '${d.year}/${d.month}/${d.day}';
  bool _sameDay(Jalali a, Jalali b) => _dateKey(a) == _dateKey(b);
  bool _isToday(Jalali d) => _sameDay(d, _today);
  int _monthIndex(Jalali d) => d.year * 12 + d.month - 1;
  bool _sameMonth(Jalali a, Jalali b) => _monthIndex(a) == _monthIndex(b);

  List<DailyTask> _tasksFor(Jalali date) => _store.tasksFor(date);

  List<DailyTask> get _tasks => _tasksFor(_selectedDate);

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
        duration: Fx.d(280),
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
      body: HeaderCollapse(
        child: Stack(
          children: [
            Positioned.fill(
              child: all.isEmpty && _store.collectionsOn(_selectedDate).isEmpty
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
                        _headerHeight + 14,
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
              child: CollapsibleHeader(
                child: MeasureSize(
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
                            padding: EdgeInsets.fromLTRB(
                              hp,
                              compact ? 8 : 12,
                              hp,
                              0,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tr('todo_title'),
                                        style: TextStyle(
                                          fontFamily: 'inter',
                                          fontFamilyFallback: const [
                                            'Vazirmatn',
                                          ],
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
                                    icon: const LivaIconView(
                                      LivaIcons.refresh,
                                      size: 26,
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          if (_store.hasAny) ...[
                            SizedBox(height: compact ? 12 : 16),
                            NotificationListener<ScrollNotification>(
                              onNotification: _onStripScroll,
                              child: SizedBox(
                                height: compact ? 82 : 88,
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
                                      selected: _sameDay(
                                        days[index],
                                        _selectedDate,
                                      ),
                                      today: _isToday(days[index]),
                                      holiday: _isHoliday(days[index]),
                                      total: _store.countFor(days[index]),
                                      pending: _store.pendingCountFor(
                                        days[index],
                                      ),
                                      onTap: () => _selectDate(days[index]),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],

                          if (_store.hasAny)
                            Padding(
                              padding: EdgeInsets.fromLTRB(hp, 12, hp, 0),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  _isToday(_selectedDate)
                                      ? tr('today_plans')
                                      : trp('plans_of', {
                                          'd': fmtJalali(
                                            _selectedDate,
                                            year: false,
                                          ),
                                        }),
                                  style: TextStyle(
                                    fontFamily: 'inter',
                                    fontFamilyFallback: const ['Vazirmatn'],
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: _primary,
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildListChildren(List<DailyTask> all) {
    final loose = all.where((t) => t.collectionId == null).toList();
    final pending = loose.where((t) => !t.done).toList()..sort(_compare);
    final completed = loose.where((t) => t.done).toList()..sort(_compare);
    final collections = _store.collectionsOn(_selectedDate);

    final children = <Widget>[];

    // Collections and plain tasks are ONE tight list (collections first), so
    // they sit together exactly like the task rows do.
    final anyPending = all.any((t) => !t.done);
    final items = <Widget>[
      for (final collection in collections) ..._collectionItems(collection),
      for (final task in pending) _taskTile(task),
    ];
    if (items.isNotEmpty) {
      children.add(
        AnimatedSize(
          duration: Fx.d(220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: GroupedColumn(children: items),
        ),
      );
    }
    if (all.isNotEmpty && !anyPending) {
      if (items.isNotEmpty) children.add(const SizedBox(height: 14));
      children.add(_AllDone(text: tr('all_acts_done')));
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
          duration: Fx.d(220),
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

  Widget _taskTile(DailyTask task, {double indent = 0}) {
    return _TaskTile(
      key: ValueKey(task.id),
      task: task,
      indent: indent,
      timeText: _timeText(task.time),
      overdue: _isOverdue(task),
      onToggle: () => _toggleTask(task),
      onEdit: () => Navigator.of(context).push(
        SlideFadeRoute<void>(
          builder: (_) => DailyDetailView(taskId: task.id, date: _selectedDate),
        ),
      ),
      onDelete: () => _deleteTask(task),
    );
  }

  /// The collection title row, followed by its activities when it is open.
  List<Widget> _collectionItems(DailyCollection collection) {
    final tasks = _store.tasksOfCollection(collection.id, _selectedDate)
      ..sort((a, b) {
        if (a.done != b.done) return a.done ? 1 : -1;
        return _compare(a, b);
      });
    final open = _openCollections.contains(collection.id);
    final doneCount = tasks.where((t) => t.done).length;

    Future<void> addTask() async {
      await AddPage.open(
        context,
        date: _selectedDate,
        collectionId: collection.id,
      );
      if (mounted) setState(() => _openCollections.add(collection.id));
    }

    return [
      _CollectionTile(
        key: ValueKey('c_${collection.id}'),
        collection: collection,
        open: open,
        done: doneCount,
        total: tasks.length,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            if (!_openCollections.remove(collection.id)) {
              _openCollections.add(collection.id);
            }
          });
        },
        onAdd: addTask,
        onDelete: () => deleteCollection(context, collection),
      ),
      if (open && tasks.isEmpty) _CollectionEmpty(text: tr('collection_empty')),
      if (open)
        for (final task in tasks) _taskTile(task, indent: 24),
    ];
  }

  Widget _buildGroup(List<DailyTask> tasks) {
    return GroupedColumn(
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
                builder: (_) =>
                    DailyDetailView(taskId: task.id, date: _selectedDate),
              ),
            ),
            onDelete: () => _deleteTask(task),
          ),
      ],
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
  final int total;
  final int pending;
  final VoidCallback onTap;

  const _DayTile({
    required this.date,
    required this.width,
    required this.compact,
    required this.selected,
    required this.today,
    required this.holiday,
    required this.total,
    required this.pending,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ring = compact ? 26.0 : 30.0;
    final letterColor = holiday ? _red : (selected ? _primary : _muted);
    final numberColor = holiday ? _red : (selected ? _primary : _secondary);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Only the selected day gets a box (behind its weekday letter).
            AnimatedContainer(
              duration: Fx.d(180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? P.ov(0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                weekdayLetter(date.weekDay),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: letterColor,
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Status circle: the arc shows how much of the day is done.
            CustomPaint(
              size: Size.square(ring),
              painter: _StatusRing(
                total: total,
                pending: pending,
                today: today,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              faDigits('${date.day}'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: numberColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small day circle. Its colour follows the progress of the day:
///   • nothing done yet  → red
///   • partly done       → yellow, with an arc for the done part
///   • everything done   → green, full ring
///   • no activities     → faint empty circle
class _StatusRing extends CustomPainter {
  final int total;
  final int pending;
  final bool today;

  const _StatusRing({
    required this.total,
    required this.pending,
    required this.today,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    const stroke = 3.0;

    if (total == 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = P.ov(today ? 0.10 : 0.06),
      );
      return;
    }

    final done = (total - pending) / total;
    final allDone = pending == 0;
    final color = allDone ? P.green : (done > 0 ? P.yellow : _red);
    final rect = Rect.fromCircle(center: center, radius: radius - stroke / 2);

    Paint ring(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..color = c;

    if (allDone) {
      // All done: full green ring.
      canvas.drawArc(rect, 0, 6.2831853, false, ring(color));
    } else if (done > 0) {
      // Partly done: yellow arc over a faint yellow track.
      canvas.drawArc(
        rect,
        0,
        6.2831853,
        false,
        ring(color.withValues(alpha: 0.2)),
      );
      canvas.drawArc(rect, -1.5707963, 6.2831853 * done, false, ring(color));
    } else {
      // Nothing done yet: soft red disc with a small red dash on its edge.
      canvas.drawCircle(
        center,
        radius,
        Paint()..color = color.withValues(alpha: 0.16),
      );
      canvas.drawArc(rect, -1.5707963 - 0.14, 0.28, false, ring(color));
    }
  }

  @override
  bool shouldRepaint(_StatusRing old) =>
      old.total != total || old.pending != pending || old.today != today;
}

class _TaskTile extends StatelessWidget {
  final DailyTask task;

  /// Extra space before the checkbox (activities inside a collection sit
  /// further in than the collection title).
  final double indent;
  final String timeText;
  final bool overdue;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _TaskTile({
    super.key,
    required this.task,
    this.indent = 0,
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
      radius: 20,
      done: done,
      onDelete: onDelete,
      onToggle: onToggle,
      child: Material(
        color: _card,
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
                    padding: EdgeInsetsDirectional.fromSTEB(
                      16 + indent,
                      14,
                      14,
                      14,
                    ),
                    child: AnimatedContainer(
                      duration: Fx.d(180),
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
                      child: popCheck(
                        done,
                        LivaIconView(
                          LivaIcons.check,
                          color: P.onAccent,
                          size: 17,
                        ),
                      ),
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
                                duration: Fx.d(180),
                                style: TextStyle(
                                  fontFamily: 'inter',
                                  fontFamilyFallback: const ['Vazirmatn'],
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
                              LivaIconView(
                                LivaIcons.repeat,
                                size: 17,
                                color: _muted,
                              ),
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
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: _muted,
                                    ),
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

/// Title row of a collection: a bold, larger title with an arrow in front.
/// Swipe left to add activities (edit icon), swipe right to delete it.
class _CollectionTile extends StatelessWidget {
  final DailyCollection collection;
  final bool open;
  final int done;
  final int total;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onDelete;

  const _CollectionTile({
    super.key,
    required this.collection,
    required this.open,
    required this.done,
    required this.total,
    required this.onTap,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // Closed: the arrow points to where the content is (right in English,
    // left in Persian); open: it points down.
    final closedTurns = AppSettings.instance.isFa ? 0.25 : -0.25;
    final complete = total > 0 && done == total;

    return SwipeTile(
      id: 'c_${collection.id}',
      radius: 20,
      actionIcon: LivaIcons.edit,
      onToggle: onAdd,
      onDelete: onDelete,
      child: Material(
        color: _card,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 66),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 18, 12),
              child: Row(
                children: [
                  AnimatedRotation(
                    turns: open ? 0 : closedTurns,
                    duration: Fx.d(200),
                    curve: Curves.easeOutCubic,
                    child: LivaIconView(
                      LivaIcons.chevronDown,
                      size: 24,
                      color: _secondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          collection.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'inter',
                            fontFamilyFallback: const ['Vazirmatn'],
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: complete ? _secondary : _primary,
                          ),
                        ),
                        if (collection.note.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            collection.note.trim().split('\n').first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: _muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (total > 0) ...[
                    const SizedBox(width: 10),
                    Text(
                      faDigits('$done/$total'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: complete ? P.green : _muted,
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

class _CollectionEmpty extends StatelessWidget {
  final String text;

  const _CollectionEmpty({required this.text});

  @override
  Widget build(BuildContext context) {
    final slot = GroupSlot.maybeOf(context);
    return ClipRRect(
      borderRadius: slot == null
          ? BorderRadius.circular(20)
          : radiusFor(slot.first, slot.last),
      child: Material(
        color: _card,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: _muted, height: 1.4),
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
              duration: Fx.d(180),
              child: LivaIconView(
                LivaIcons.chevronDown,
                color: _secondary,
                size: 24,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllDone extends StatelessWidget {
  final String text;

  const _AllDone({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 26),
      child: Column(
        children: [
          LivaIconView(LivaIcons.checkCircle, color: P.text, size: 32),
          const SizedBox(height: 10),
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
    icon: LivaIcons.calendarNote,
    title: tr('empty_daily_title'),
    subtitle: tr('empty_daily_sub'),
    actionLabel: tr('now_activity'),
    onAction: onAdd,
  );
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';

import '../../core/utils/format.dart';
import '../../core/utils/layout.dart';
import '../../data/stores/daily_store.dart';
import '../../data/stores/deadline_store.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/collapsible_header.dart';
import 'dashboard_data.dart';
import '../../core/settings/fx.dart';
import '../../core/theme/palette.dart';
import '../../core/l10n/strings.dart';
import '../../widgets/empty_state.dart';
import '../daily/add_page.dart';
import '../../widgets/liva_icons.dart';

class _C {
  static Color get bg => P.bg;
  static Color get raised => P.line;
  static Color get text => P.text;
  static Color get sub => P.textSec;
  static Color get dim => P.textDim;
  static const red = Color(0xFFFF7777);
  static const green = Color(0xFF64D9A0);
  static Color get divider => P.line;
}

TextStyle _t(
  double size, {
  FontWeight weight = FontWeight.normal,
  Color? color,
  double? height,
}) {
  return TextStyle(
    fontFamily: 'inter',
    fontFamilyFallback: const ['Vazirmatn'],
    fontSize: size,
    fontWeight: weight,
    color: color ?? _C.text,
    height: height,
  );
}

String _fmt(num value) {
  return faDigits(
    value.round().abs().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    ),
  );
}

String _hm(TimeOfDay time) => fmtTime24(time);

class DashboardView extends StatefulWidget {
  static String routeName = '/Dashboard';

  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  final _daily = DailyStore.instance;
  final _deadlines = DeadlineStore.instance;

  DashFinance? _fin;
  double _headerHeight = 100;

  @override
  void initState() {
    super.initState();
    _daily.addListener(_rebuild);
    _deadlines.addListener(_rebuild);
    dashboardRefresh.addListener(_loadFinance);
    _loadFinance();
  }

  @override
  void dispose() {
    _daily.removeListener(_rebuild);
    _deadlines.removeListener(_rebuild);
    dashboardRefresh.removeListener(_loadFinance);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _loadFinance() async {
    final finance = await loadDashFinance();
    if (mounted) setState(() => _fin = finance);
  }

  bool _isPast(TimeOfDay time) {
    final now = TimeOfDay.now();
    return time.hour * 60 + time.minute < now.hour * 60 + now.minute;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final horizontalPadding = media.size.width < 360 ? 12.0 : 16.0;
    final today = Jalali.now();

    final tasks = _daily.tasksFor(today);
    final completedCount = tasks.where((task) => task.done).length;

    int taskMinutes(DailyTask task) {
      if (task.time == null) return 1 << 20;
      return task.time!.hour * 60 + task.time!.minute;
    }

    final todayTasks = [...tasks]
      ..sort((a, b) {
        if (a.done != b.done) return a.done ? 1 : -1;
        return taskMinutes(a).compareTo(taskMinutes(b));
      });

    final visibleTasks = todayTasks.take(5).toList();

    final daysUntilFriday = (5 - DateTime.now().weekday + 7) % 7;
    final deadlines =
        _deadlines.items
            .where(
              (deadline) =>
                  !deadline.done &&
                  daysBetween(today, deadline.date) <= daysUntilFriday,
            )
            .toList()
          ..sort((a, b) => a.date.toDateTime().compareTo(b.date.toDateTime()));

    return Scaffold(
      backgroundColor: _C.bg,
      body: HeaderCollapse(
        child: Stack(
          children: [
            Positioned.fill(
              child:
                  tasks.isEmpty && deadlines.isEmpty && (_fin?.isEmpty ?? true)
                  ? Padding(
                      padding: EdgeInsets.only(
                        top: _headerHeight,
                        bottom: kNavBarSpace + media.viewPadding.bottom,
                      ),
                      child: EmptyState(
                        icon: LivaIcons.dashboard,
                        title: tr('empty_overview_title'),
                        subtitle: tr('empty_overview_sub'),
                        actionLabel: tr('now_activity'),
                        onAction: () => AddPage.open(context, date: today),
                      ),
                    )
                  : ListView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        _headerHeight + kHeaderGap,
                        horizontalPadding,
                        20 + kNavBarSpace + media.viewPadding.bottom,
                      ),
                      children: [
                        _card([
                          _sectionHeader(
                            tr('dash_today'),
                            count: tasks.isEmpty
                                ? null
                                : faDigits('$completedCount/${tasks.length}'),
                          ),
                          if (visibleTasks.isEmpty)
                            _emptyMessage(tr('dash_nothing_today'))
                          else ...[
                            if (completedCount == tasks.length)
                              _emptyMessage(tr('dash_all_done')),
                            for (
                              var index = 0;
                              index < visibleTasks.length;
                              index++
                            )
                              _taskRow(
                                visibleTasks[index],
                                showDivider: index != visibleTasks.length - 1,
                              ),
                            if (tasks.length > visibleTasks.length)
                              _moreLink(
                                trp('dash_more_daily', {
                                  'n': tasks.length - visibleTasks.length,
                                }),
                              ),
                          ],
                          if (tasks.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 12,
                                bottom: 2,
                              ),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                  end: completedCount / tasks.length,
                                ),
                                duration: Fx.d(420),
                                curve: Curves.easeOutCubic,
                                builder: (context, value, _) =>
                                    LinearProgressIndicator(
                                      value: value,
                                      minHeight: 6,
                                      borderRadius: BorderRadius.circular(3),
                                      color: _C.green,
                                      backgroundColor: P.ov(0.08),
                                    ),
                              ),
                            ),
                        ]),
                        const SizedBox(height: 14),
                        _card([
                          _sectionHeader(
                            tr('dash_deadlines'),
                            count: deadlines.isEmpty
                                ? null
                                : faDigits('${deadlines.length}'),
                            hint: tr('dash_this_week'),
                          ),
                          if (deadlines.isEmpty)
                            _emptyMessage(tr('dash_no_deadlines'))
                          else ...[
                            for (
                              var index = 0;
                              index < deadlines.take(4).length;
                              index++
                            )
                              _deadlineRow(
                                deadlines[index],
                                today,
                                showDivider:
                                    index != deadlines.take(4).length - 1,
                              ),
                            if (deadlines.length > 4)
                              _moreLink(
                                trp('dash_more_deadline', {
                                  'n': deadlines.length - 4,
                                }),
                              ),
                          ],
                        ]),
                        const SizedBox(height: 14),
                        _card([
                          _sectionHeader(
                            tr('dash_finance'),
                            hint: jMonth(today),
                          ),
                          _finance(),
                        ]),
                      ],
                    ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: CollapsibleHeader(
                child: MeasureSize(
                  onChange: (size) {
                    if (mounted && (size.height - _headerHeight).abs() > 0.5) {
                      setState(() => _headerHeight = size.height);
                    }
                  },
                  child: XStyleHeader(
                    child: SafeArea(
                      bottom: false,
                      child: _header(
                        horizontalPadding,
                        today,
                        completedCount,
                        tasks.length,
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

  Widget _header(
    double horizontalPadding,
    Jalali today,
    int completed,
    int total,
  ) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        13,
        horizontalPadding,
        15,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('dash_title'),
                  style: _t(
                    29,
                    weight: FontWeight.w700,
                  ).copyWith(letterSpacing: -0.8),
                ),
                const SizedBox(height: 5),
                Text(
                  total == 0
                      ? tr('dash_sub_empty')
                      : trp('dash_sub_done', {'a': completed, 'b': total}),
                  style: _t(13, color: _C.sub),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                faDigits('${today.day}'),
                style: _t(
                  34,
                  weight: FontWeight.w700,
                ).copyWith(height: 1, letterSpacing: -1),
              ),
              const SizedBox(height: 4),
              Text(
                jMonth(today),
                style: _t(12, weight: FontWeight.w600, color: _C.sub),
              ),
              Text(faDigits('${today.year}'), style: _t(11, color: _C.dim)),
            ],
          ),
        ],
      ),
    );
  }

  /// One dashboard section on its own soft card.
  Widget _card(List<Widget> children) => Material(
    color: P.light ? Colors.white : P.surface,
    borderRadius: BorderRadius.circular(26),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _sectionHeader(String title, {String? count, String? hint}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(title, style: _t(19, weight: FontWeight.w700)),
          if (count != null) ...[
            const SizedBox(width: 8),
            Text(
              count,
              style: _t(12, weight: FontWeight.w600, color: _C.dim),
            ),
          ],
          const Spacer(),
          if (hint != null) Text(hint, style: _t(12, color: _C.dim)),
        ],
      ),
    );
  }

  Widget _emptyMessage(String message) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 5, 2, 2),
      child: Text(message, style: _t(13, color: _C.sub)),
    );
  }

  Widget _moreLink(String label) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 2, top: 10),
      child: Text(
        label,
        style: _t(12, weight: FontWeight.w500, color: _C.sub),
      ),
    );
  }

  Widget _taskRow(DailyTask task, {required bool showDivider}) {
    final overdue = !task.done && task.time != null && _isPast(task.time!);

    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _daily.toggle(task);
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(2, 12, 14, 12),
                  child: AnimatedContainer(
                    duration: Fx.d(180),
                    curve: Curves.easeOut,
                    width: 25,
                    height: 25,
                    decoration: BoxDecoration(
                      color: task.done ? P.text : Colors.transparent,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: task.done ? P.text : task.priority.dotColor,
                        width: 1.8,
                      ),
                    ),
                    child: task.done
                        ? LivaIconView(
                            LivaIcons.check,
                            size: 17,
                            color: P.onAccent,
                          )
                        : null,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          _t(
                            16,
                            weight: FontWeight.w500,
                            color: task.done ? _C.sub : _C.text,
                          ).copyWith(
                            decoration: task.done
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: _C.sub,
                          ),
                    ),
                    if (task.time != null && !task.done) ...[
                      const SizedBox(height: 3),
                      Text(
                        _hm(task.time!),
                        style: _t(
                          13,
                          weight: FontWeight.w500,
                          color: overdue ? _C.red : _C.sub,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Padding(
            padding: EdgeInsetsDirectional.only(start: 41),
            child: Divider(height: 1, thickness: 0.6, color: _C.divider),
          ),
      ],
    );
  }

  Widget _deadlineRow(
    Deadline deadline,
    Jalali today, {
    required bool showDivider,
  }) {
    final days = daysBetween(today, deadline.date);
    final label = days < 0 ? trp('overdue_d', {'n': -days}) : daysText(days);
    final urgency = urgencyColor(days);

    return Column(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 30,
                margin: const EdgeInsetsDirectional.only(start: 3, end: 16),
                decoration: BoxDecoration(
                  color: urgency,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      deadline.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _t(16, weight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _t(
                              13,
                              weight: FontWeight.w500,
                              color: days <= 3 ? urgency : _C.sub,
                            ),
                          ),
                        ),
                        if (deadline.amount != null) ...[
                          Text('  ·  ', style: _t(13, color: _C.dim)),
                          Flexible(
                            child: Text(
                              '${_fmt(deadline.amount!)} ${tr('toman')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _t(13, color: _C.sub),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Padding(
            padding: EdgeInsetsDirectional.only(start: 22),
            child: Divider(height: 1, thickness: 0.6, color: _C.divider),
          ),
      ],
    );
  }

  Widget _finance() {
    final finance = _fin;

    if (finance == null) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: SizedBox(
          height: 24,
          width: 24,
          child: CircularProgressIndicator(strokeWidth: 2, color: _C.sub),
        ),
      );
    }

    if (finance.isEmpty) {
      return _emptyMessage(tr('dash_no_tx'));
    }

    final spentShare = finance.income <= 0
        ? 0.0
        : (finance.expense / finance.income).clamp(0.0, 1.0).toDouble();

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('dash_balance'), style: _t(12, color: _C.sub)),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${finance.balance < 0 ? '−' : ''}${_fmt(finance.balance)}',
                    style: _t(30, weight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: '  ${tr('toman')}',
                    style: _t(13, color: _C.sub),
                  ),
                ],
              ),
            ),
          ),
          if (finance.income > 0) ...[
            const SizedBox(height: 17),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: spentShare,
                minHeight: 4,
                backgroundColor: _C.raised,
                color: finance.expense > finance.income ? _C.red : P.text,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              _financeStat(tr('dash_income'), finance.income, _C.green),
              const SizedBox(width: 20),
              _financeStat(tr('dash_spent'), finance.expense, _C.text),
            ],
          ),
        ],
      ),
    );
  }

  Widget _financeStat(String label, double value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _t(11.5, color: _C.sub)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              _fmt(value),
              style: _t(16, weight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class XStyleHeader extends StatelessWidget {
  final Widget child;

  const XStyleHeader({super.key, required this.child});

  // Same one-piece glass header as every other page.
  @override
  Widget build(BuildContext context) => BlurHeader(child: child);
}

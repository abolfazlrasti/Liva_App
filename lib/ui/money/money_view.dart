import '../../core/settings/fx.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';

import '../../core/navigation/page_actions.dart';
import '../../core/utils/layout.dart';
import '../../data/storage/app_storage.dart';
import '../../data/stores/money_store.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/collapsible_header.dart';
import '../dashboard/dashboard_data.dart';
import 'money_sheets.dart';
import '../../data/stores/debt_store.dart';
import 'debts_view.dart';
import 'money_kit.dart';
import 'tx_detail.dart';
import '../../data/stores/market.dart';
import 'overview_view.dart';
import 'sms_view.dart';
import 'money_widgets.dart';
import '../../core/theme/palette.dart';
import '../../core/settings/app_settings.dart';
import '../../core/l10n/strings.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/swipe_tile.dart';
import '../../widgets/undo_snackbar.dart';
import '../../core/utils/format.dart' show jMonth, jWeekday;
import '../../widgets/liva_icons.dart';

Jalali _monthStart(Jalali j) => Jalali(j.year, j.month, 1);

class Moneyview extends StatefulWidget {
  static String routeName = '/Money';

  const Moneyview({super.key, this.reportOnly = false});

  /// Only the report, for embedding in the dashboard.
  final bool reportOnly;

  @override
  State<Moneyview> createState() => _MoneyviewState();
}

class _MoneyviewState extends State<Moneyview> {
  static const _reportKinds = [Kind.expense, Kind.income, Kind.saving];
  static List<String> get _reportLabels => [
    tr('rep_expenses'),
    tr('rep_incomes'),
    tr('rep_savings'),
  ];
  static List<String> get _weekLabels =>
      const ['1–7', '8–14', '15–21', '22–28', '29–31'].map(numText).toList();

  final MoneyStore _store = MoneyStore();

  List<Tx> _all = [];
  bool _loading = true;
  bool _hidden = false;
  final int _tab = 0;
  Kind _kind = Kind.expense;
  Jalali _month = _monthStart(Jalali.now());
  double _headerHeight = 150;

  @override
  void initState() {
    super.initState();
    _countSms();
    Market.refresh();
    _loadTransactions();
    AppStorage.revision.addListener(_loadTransactions);
    if (!widget.reportOnly) {
      PageActions.register(Moneyview.routeName, _openSheet);
    }
  }

  @override
  void dispose() {
    AppStorage.revision.removeListener(_loadTransactions);
    if (!widget.reportOnly) {
      PageActions.unregister(Moneyview.routeName, _openSheet);
    }
    super.dispose();
  }

  Future<void> _loadTransactions() async {
    try {
      final list = await _store.load();
      if (!mounted) return;
      setState(() {
        _all = list;
        _loading = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Money load failed: $error\n$stackTrace');
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  bool _inMonth(Tx x, Jalali month) =>
      x.jalali.year == month.year && x.jalali.month == month.month;

  double _sum(Iterable<Tx> list, Kind kind) {
    return list
        .where((x) => x.kind == kind)
        .fold(0.0, (sum, x) => sum + x.amount);
  }

  double get _balance =>
      _sum(_all, Kind.income) -
      _sum(_all, Kind.expense) -
      _sum(_all, Kind.saving);

  Future<void> _save() async {
    try {
      await _store.save(_all);
      dashboardRefresh.value++;
    } catch (error, stackTrace) {
      debugPrint('Money save failed: $error\n$stackTrace');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: C.raised,
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(
              18,
              0,
              18,
              kNavBarSpace + MediaQuery.of(context).viewPadding.bottom + 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            content: Directionality(
              textDirection: AppSettings.instance.direction,
              child: Text(tr('save_failed'), style: t(13)),
            ),
          ),
        );
    }
  }

  void _upsert(Tx transaction) {
    setState(() {
      final index = _all.indexWhere((item) => item.id == transaction.id);
      if (index >= 0) {
        _all[index] = transaction;
      } else {
        _all.add(transaction);
      }
    });
    _save();
  }

  void _openSheet({Tx? edit}) {
    HapticFeedback.selectionClick();
    showAddTransaction(context, edit: edit, onSave: _upsert);
  }

  void _remove(Tx transaction) {
    setState(() {
      _all.removeWhere((item) => item.id == transaction.id);
    });
    _save();
    HapticFeedback.mediumImpact();

    showUndoSnack(
      context,
      message: tr('tx_deleted'),
      onUndo: () => _upsert(transaction),
    );
  }

  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();

    var month = _month.month + delta;
    var year = _month.year;

    if (month > 12) {
      month = 1;
      year++;
    } else if (month < 1) {
      month = 12;
      year--;
    }

    setState(() => _month = Jalali(year, month, 1));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reportOnly) {
      return _loading
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _reportTab(),
            );
    }
    final media = MediaQuery.of(context);
    final horizontalPadding = media.size.width < 360 ? 14.0 : 20.0;

    final listPadding = EdgeInsets.fromLTRB(
      horizontalPadding,
      _headerHeight + kHeaderGap,
      horizontalPadding,
      20 + kNavBarSpace + media.viewPadding.bottom,
    );

    return Scaffold(
      backgroundColor: C.bg,
      body: _loading
          ? Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(color: P.text, strokeWidth: 2),
              ),
            )
          : HeaderCollapse(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Directionality(
                      textDirection: AppSettings.instance.direction,
                      // Lazy list: only the rows on screen are laid out, so a
                      // long transaction history stays smooth.
                      child: Builder(
                        builder: (_) {
                          final rows = _transactionsTab();
                          return ListView.builder(
                            key: PageStorageKey('money_$_tab'),
                            physics: const BouncingScrollPhysics(),
                            padding: listPadding,
                            itemCount: rows.length,
                            itemBuilder: (_, i) => rows[i],
                          );
                        },
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: CollapsibleHeader(
                      child: MeasureSize(
                        onChange: (size) {
                          if (!mounted ||
                              (size.height - _headerHeight).abs() <= 0.5) {
                            return;
                          }
                          setState(() => _headerHeight = size.height);
                        },
                        child: BlurHeader(
                          child: SafeArea(
                            bottom: false,
                            child: _header(horizontalPadding),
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

  Widget _header(double horizontalPadding) {
    final now = Jalali.now();
    final monthCount = _all.where((x) => _inMonth(x, now)).length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            12,
            horizontalPadding,
            0,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('money'),
                      style: TextStyle(
                        fontFamily: 'inter',
                        fontFamilyFallback: const ['Vazirmatn'],
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: P.text,
                        letterSpacing: -0.9,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      monthCount == 0
                          ? tr('no_tx_month')
                          : trp('n_tx_in', {'n': monthCount, 'm': jMonth(now)}),
                      style: t(12, color: C.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  List<Widget> _transactionsTab() {
    final items = [..._all]..sort((a, b) => b.date.compareTo(a.date));

    // One box per day, exactly like the shopping list: a small date label,
    // then the day's transactions in a single rounded box with dividers.
    final days = <(String, List<Tx>)>[];
    for (final transaction in items.take(80)) {
      final date = transaction.jalali;
      final dayLabel =
          '${jWeekday(date)}${AppSettings.instance.isFa ? '،' : ','} ${fa(date.day)} ${jMonth(date)}';
      if (days.isEmpty || days.last.$1 != dayLabel) {
        days.add((dayLabel, <Tx>[]));
      }
      days.last.$2.add(transaction);
    }

    final rows = <Widget>[];
    for (var d = 0; d < days.length; d++) {
      rows.add(
        Padding(
          padding: EdgeInsetsDirectional.only(
            top: d == 0 ? 0 : 22,
            bottom: 8,
            start: 4,
          ),
          child: Text(
            days[d].$1,
            style: t(12, w: FontWeight.w600, color: C.muted),
          ),
        ),
      );
      rows.add(_dayBox(days[d].$2));
    }

    if (rows.isEmpty) {
      return [
        SizedBox(
          height: 420,
          child: EmptyState(
            icon: LivaIcons.receipt,
            title: tr('empty_money_title'),
            subtitle: tr('empty_money_sub'),
            actionLabel: tr('empty_money_action'),
            onAction: _openSheet,
          ),
        ),
      ];
    }

    return [
      _balanceCard(),
      const SizedBox(height: 18),
      _actions(),
      const SizedBox(height: 26),
      ...rows,
    ];
  }

  /// Centered balance, no card: label, a big amount whose last digits are
  /// dimmed, and a soft pill with this month's income / expenses and the
  /// show / hide button.
  int _smsCount = 0;
  Future<int?>? _usdRate;

  Future<void> _countSms() async {
    final n = await pendingSmsCount();
    if (mounted) setState(() => _smsCount = n);
  }

  Widget _actions() {
    void open(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        QuickAction(
          MoneyIcons.insight,
          debtText('گزارش', 'Report'),
          () => open(const OverviewView()),
        ),
        QuickAction(
          MoneyIcons.loan,
          debtText('وام و بدهی', 'Loans'),
          () => open(const DebtsView()),
        ),
        QuickAction(
          MoneyIcons.goal,
          debtText('پس‌انداز', 'Savings'),
          () => open(const OverviewView(section: 0)),
        ),
        QuickAction(
          MoneyIcons.cycle,
          debtText('اشتراک', 'Subs'),
          () => open(const OverviewView(section: 2)),
        ),
        QuickAction(MoneyIcons.message, debtText('پیامک', 'SMS'), () async {
          await Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const SmsView()));
          await _countSms();
        }, badge: _smsCount),
      ],
    );
  }

  Widget _balanceCard() {
    final thisMonth = _all.where((x) => _inMonth(x, Jalali.now()));

    String amount(double value) => _hidden ? '••••••' : grouped(value);

    final sep = AppSettings.instance.isFa ? '٬' : ',';
    final digits = grouped(_balance);
    final cut = digits.lastIndexOf(sep);
    final head = cut <= 0 ? digits : digits.substring(0, cut);
    final tail = cut <= 0 ? '' : digits.substring(cut);
    final bigStyle = t(46, w: FontWeight.w800);

    return Column(
      children: [
        const SizedBox(height: 6),
        Text(tr('total_balance'), style: t(14, color: C.muted)),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: Fx.d(220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: _hidden
              ? Text('••••••••', key: const ValueKey('hidden'), style: bigStyle)
              : FittedBox(
                  key: const ValueKey('shown'),
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      style: bigStyle,
                      children: [
                        if (_balance < 0) const TextSpan(text: '−'),
                        TextSpan(text: head),
                        TextSpan(
                          text: tail,
                          style: bigStyle.copyWith(color: C.muted),
                        ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ),
        ),
        const SizedBox(height: 4),
        // The currency sits under the amount (both languages).
        Text(
          tr('toman'),
          style: t(16, w: FontWeight.w600, color: C.muted),
        ),
        FutureBuilder<int?>(
          future: _usdRate ??= Market.quote(assetByKey('usd')!),
          builder: (context, rate) {
            if (rate.data == null || rate.data == 0) {
              return const SizedBox.shrink();
            }
            final net = _all.fold<double>(
              0,
              (sum, x) => sum + (x.kind == Kind.income ? x.amount : -x.amount),
            );
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '≈ ${numText((net / rate.data!).round())} \$',
                textDirection: TextDirection.ltr,
                style: t(13, color: C.muted),
              ),
            );
          },
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 9, 9, 9),
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            children: [
              _miniStat(
                tr('income_month'),
                amount(_sum(thisMonth, Kind.income)),
                C.green,
              ),
              Container(
                width: 1,
                height: 32,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                color: C.border,
              ),
              _miniStat(
                tr('expense_month'),
                amount(_sum(thisMonth, Kind.expense)),
                C.red,
              ),
              const SizedBox(width: 12),
              Material(
                color: P.text,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _hidden = !_hidden);
                  },
                  child: SizedBox(
                    width: 48,
                    height: 44,
                    child: LivaIconView(
                      _hidden ? LivaIcons.eyeOff : LivaIcons.eye,
                      size: 20,
                      color: P.onAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: t(11, color: C.muted)),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t(14, w: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _dayBox(List<Tx> list) {
    return GroupedColumn(children: [for (final tx in list) _tile(tx)]);
  }

  Widget _tile(Tx transaction) {
    final category = catOf(transaction.kind, transaction.category);
    final isIncome = transaction.kind == Kind.income;
    final hasTitle = transaction.title.isNotEmpty;

    return SwipeTile(
      key: ValueKey(transaction.id),
      id: transaction.id,
      radius: 0,
      animateRemoval: true,
      onDelete: () => _remove(transaction),
      child: Material(
        color: C.surface,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TxDetail(
                tx: transaction,
                onEdit: (t) => _openSheet(edit: t),
                onDelete: _remove,
                onChanged: _upsert,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
            child: Row(
              children: [
                Container(
                  width: 43,
                  height: 43,
                  decoration: BoxDecoration(
                    color: transaction.kind.color.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: LivaIconView(
                    category.icon,
                    size: 20,
                    color: transaction.kind.color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hasTitle ? transaction.title : category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(14, w: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        hasTitle ? category.label : transaction.kind.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t(11, color: C.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${isIncome ? '+' : '−'}${grouped(transaction.amount)}',
                  maxLines: 1,
                  style: t(
                    13.5,
                    w: FontWeight.w600,
                    color: isIncome ? C.green : C.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _reportTab() {
    final list = _all
        .where((x) => x.kind == _kind && _inMonth(x, _month))
        .toList();

    final total = list.fold(0.0, (sum, x) => sum + x.amount);
    final weeks = List<double>.filled(5, 0);
    final byCategory = <String, double>{};

    for (final transaction in list) {
      weeks[math.min((transaction.jalali.day - 1) ~/ 7, 4)] +=
          transaction.amount;

      final key = catOf(_kind, transaction.category).key;
      byCategory[key] = (byCategory[key] ?? 0) + transaction.amount;
    }

    final sorted = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return [
      _monthSwitcher(),
      const SizedBox(height: 16),
      Segmented(
        labels: _reportLabels,
        dots: [for (final kind in _reportKinds) kind.color],
        index: _reportKinds.indexOf(_kind),
        onChanged: (index) {
          HapticFeedback.selectionClick();
          setState(() => _kind = _reportKinds[index]);
        },
      ),
      const SizedBox(height: 16),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trp('total_of_month', {'k': _kind.label}),
              style: t(12, color: C.muted),
            ),
            const SizedBox(height: 6),
            Text(toman(total), style: t(25, w: FontWeight.w700)),
            const SizedBox(height: 4),
            Builder(
              builder: (_) {
                final prev = _month.month == 1
                    ? (_month.year - 1, 12)
                    : (_month.year, _month.month - 1);
                final last = _all
                    .where(
                      (x) =>
                          x.kind == _kind &&
                          x.jalali.year == prev.$1 &&
                          x.jalali.month == prev.$2,
                    )
                    .fold(0.0, (sum, x) => sum + x.amount);
                final daily = toman(total / _month.monthLength);
                final change = last == 0
                    ? ''
                    : ' · ${((total - last) / last * 100).round()}٪ ${debtText('نسبت به ماه قبل', 'vs last month')}';
                return Text(
                  '${debtText('روزانه', 'Daily')} $daily$change',
                  style: t(12, color: C.muted),
                );
              },
            ),
            const SizedBox(height: 22),
            _weekBars(weeks),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Panel(
        child: sorted.isEmpty
            ? _empty(
                LivaIcons.pieChart,
                tr('no_data_month'),
                tr('add_tx_for_report'),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('categories'), style: t(16, w: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final entry in sorted)
                    _catRow(catOf(_kind, entry.key), entry.value, total),
                ],
              ),
      ),
    ];
  }

  Widget _monthSwitcher() {
    final now = Jalali.now();
    final isCurrentMonth = _month.year == now.year && _month.month == now.month;

    ButtonStyle buttonStyle(bool enabled) {
      return IconButton.styleFrom(
        backgroundColor: C.surface,
        foregroundColor: enabled ? C.text : C.dim,
        fixedSize: const Size(42, 42),
        shape: CircleBorder(side: BorderSide(color: C.border)),
      );
    }

    return Row(
      children: [
        IconButton(
          onPressed: () => _shiftMonth(-1),
          style: buttonStyle(true),
          icon: LivaIconView(
            AppSettings.instance.isFa
                ? LivaIcons.chevronRight
                : LivaIcons.chevronLeft,
          ),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                jMonth(_month),
                textAlign: TextAlign.center,
                style: t(16, w: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(fa(_month.year), style: t(11, color: C.muted)),
            ],
          ),
        ),
        IconButton(
          onPressed: isCurrentMonth ? null : () => _shiftMonth(1),
          style: buttonStyle(!isCurrentMonth),
          icon: LivaIconView(
            AppSettings.instance.isFa
                ? LivaIcons.chevronLeft
                : LivaIcons.chevronRight,
          ),
        ),
      ],
    );
  }

  Widget _weekBars(List<double> weeks) {
    final peak = weeks.reduce(math.max);

    return SizedBox(
      height: 142,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var index = 0; index < weeks.length; index++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    weeks[index] == 0 ? '—' : _compactAmount(weeks[index]),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    style: t(9, color: C.muted),
                  ),
                  const SizedBox(height: 7),
                  AnimatedContainer(
                    duration: Fx.d(320),
                    curve: Curves.easeOutCubic,
                    height: 5 + (peak == 0 ? 0 : weeks[index] / peak * 82),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: weeks[index] == 0
                          ? C.raised
                          : _kind.color.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(_weekLabels[index], style: t(9, color: C.muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _compactAmount(double value) {
    if (value >= 1000000000) {
      return '${fa((value / 1000000000).toStringAsFixed(1))}B';
    }
    if (value >= 1000000) {
      return '${fa((value / 1000000).toStringAsFixed(1))}M';
    }
    if (value >= 1000) {
      return '${fa((value / 1000).round())}K';
    }
    return fa(value.round());
  }

  Widget _catRow(Cat category, double value, double total) {
    final progress = total == 0 ? 0.0 : value / total;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: LivaIconView(
                  category.icon,
                  size: 17,
                  color: _kind.color,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(category.label, style: t(13))),
              Text(toman(value), style: t(12, w: FontWeight.w600)),
              const SizedBox(width: 9),
              SizedBox(
                width: 38,
                child: Text(
                  '${fa((progress * 100).round())}${AppSettings.instance.isFa ? '٪' : '%'}',
                  textAlign: TextAlign.end,
                  style: t(11, color: C.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: C.raised,
              color: _kind.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(LivaIcon icon, String title, String hint) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      child: Center(
        child: Column(
          children: [
            LivaIconView(icon, size: 30, color: C.muted),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: t(14, w: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: t(12, color: C.muted),
            ),
          ],
        ),
      ),
    );
  }
}

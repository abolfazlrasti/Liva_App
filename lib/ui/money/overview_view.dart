import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/format.dart';
import '../../data/storage/app_storage.dart';
import '../../data/stores/debt_store.dart';
import '../../data/stores/money_store.dart';
import '../../routes/ios_sheet.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/liva_icons.dart';
import 'invest_detail.dart';
import 'invest_sheet.dart';
import 'money_kit.dart';
import 'money_view.dart';
import '../../data/stores/market.dart';
import '../../core/l10n/strings.dart';
import 'money_widgets.dart' show Segmented;
import '../../widgets/pickers.dart';
import '../../widgets/sheet_frame.dart';

enum _Type { goal, invest, sub }

String _title(_Type t) => switch (t) {
  _Type.goal => debtText('هدف‌های پس‌انداز', 'Savings goals'),
  _Type.invest => debtText('سرمایه‌گذاری', 'Investments'),
  _Type.sub => debtText('اشتراک‌ها و خرج ماهانه', 'Subscriptions'),
};

int _digits(String text) {
  var out = '';
  for (final u in text.runes) {
    if (u >= 0x30 && u <= 0x39) out += '${u - 0x30}';
    if (u >= 0x6F0 && u <= 0x6F9) out += '${u - 0x6F0}';
    if (u >= 0x660 && u <= 0x669) out += '${u - 0x660}';
  }
  return int.tryParse(out) ?? 0;
}

String _money(int v) => v < 0 ? '−${formatAmount(-v)}' : formatAmount(v);

/// Finance dashboard: totals, goals, investments and monthly subscriptions.
class OverviewView extends StatefulWidget {
  const OverviewView({super.key, this.section});

  /// Null shows the dashboard; otherwise a goal / invest / sub tab.
  final int? section;
  @override
  State<OverviewView> createState() => _OverviewViewState();
}

class _OverviewViewState extends State<OverviewView> {
  final _store = MoneyStore();
  List<Tx> _tx = [];
  List<Map<String, dynamic>> _plans = [];
  List<DebtState> _debts = [];
  late int _tab = widget.section ?? 0;

  @override
  void initState() {
    super.initState();
    AppStorage.revision.addListener(_load);
    _load();
    Market.refresh();
  }

  @override
  void dispose() {
    AppStorage.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final tx = await _store.load();
    final plans = await _store.loadMaps('plans');
    final debts = await DebtStore.load();
    if (!mounted) return;
    setState(() {
      _tx = tx;
      _plans = plans;
      _debts = debts;
    });
  }

  int _sum(Iterable<Tx> list) =>
      list.fold<double>(0, (s, t) => s + t.amount).round();
  int _linked(String id) => _sum(_tx.where((t) => t.link == id));

  /// Puts money into a goal or investment as a "saving" transaction.
  Future<void> _deposit(Map<String, dynamic> plan) async {
    if (plan['type'] == 'invest') return _edit(_Type.invest, plan);
    var typed = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(plan['name'] as String),
        content: TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: formInput(debtText('مبلغ (تومان)', 'Amount')),
          onChanged: (v) => typed = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(debtText('ثبت', 'Save')),
          ),
        ],
      ),
    );
    final amount = _digits(typed);
    if (ok != true || amount <= 0) return;
    final now = DateTime.now();
    await _store.save([
      ...await _store.load(),
      Tx(
        id: now.microsecondsSinceEpoch.toString(),
        kind: Kind.saving,
        category: 'General savings',
        title: plan['name'] as String,
        amount: amount.toDouble(),
        date: now,
        link: plan['id'] as String,
      ),
    ]);
    AppStorage.revision.value++;
  }

  Future<void> _delete(String name, Future<void> Function() remove) async {
    if (!await confirmDelete(
      context,
      title: name,
      body: debtText(
        'حذف شود؟ تراکنش‌ها می‌مانند.',
        'Delete it? Transactions stay.',
      ),
    )) {
      return;
    }
    await remove();
    await _load();
  }

  Widget _text(
    String v, {
    double size = 12.5,
    bool strong = false,
    Color? color,
  }) => Text(
    v,
    style: TextStyle(
      color: color ?? (strong ? P.text : P.textSec),
      fontSize: size,
      fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
    ),
  );

  Widget _investCard(Map<String, dynamic> p) {
    final cost = _linked(p['id'] as String);
    final value = p['value'] as int;
    final change = cost == 0 ? 0.0 : (value / cost - 1) * 100;
    final color = change >= 0 ? P.green : P.red;
    return MoneyCard(
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => InvestDetail(plan: p, cost: cost),
          ),
        );
        await _load();
      },
      onLongPress: () => _delete(
        p['name'] as String,
        () =>
            _store.savePlans(_plans.where((x) => x['id'] != p['id']).toList()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _text(p['name'] as String, size: 15, strong: true),
              ),
              Text(
                '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)}٪',
                textDirection: TextDirection.ltr,
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _text(_money(value), size: 22, strong: true),
          const SizedBox(height: 4),
          _text(
            '${value >= cost ? debtText('سود', 'Gain') : debtText('ضرر', 'Loss')} ${_money((value - cost).abs())}',
            color: color,
          ),
        ],
      ),
    );
  }

  Widget _plan(Map<String, dynamic> p) {
    final id = p['id'] as String;
    final invest = p['type'] == 'invest';
    final saved = _linked(id);
    // Investments: [value] is the current worth. Goals: the target.
    final value = p['value'] as int;
    final progress = value == 0 ? 0.0 : (saved / value).clamp(0.0, 1.0);
    return MoneyCard(
      onTap: () => _edit(invest ? _Type.invest : _Type.goal, p),
      onLongPress: () => _delete(
        p['name'] as String,
        () => _store.savePlans(_plans.where((x) => x['id'] != id).toList()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (invest)
                LivaIconView(MoneyIcons.insight, size: 28, color: P.text)
              else
                Ring(progress),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _text(p['name'] as String, size: 16, strong: true),
                    _text(
                      invest
                          ? '${debtText('خرید', 'Cost')} ${_money(saved)}'
                          : '${_money(saved)} ${debtText('از', 'of')} ${_money(value)}',
                    ),
                    if (invest)
                      _text(
                        '${_money(value)}  (${_money(value - saved)})',
                        size: 14,
                        strong: true,
                        color: value >= saved ? P.green : P.red,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (assetByKey(p['asset']) case final a?) ...[
            const SizedBox(height: 10),
            _text(
              '${numText('${p['qty']}'.replaceAll(RegExp(r'\.0$'), ''))} ${a.unit}${p['price'] == null ? ' · ${debtText('در انتظار اینترنت', 'waiting for internet')}' : ' · ${debtText('قیمت هر واحد', 'unit')} ${_money(p['price'] as int)}'}',
            ),
            if (p['week'] != null)
              _text(
                '${debtText('یک هفته‌ی اخیر', 'Past week')}: ${(p['week'] as num).toStringAsFixed(1)}٪',
                color: (p['week'] as num) >= 0 ? P.green : P.red,
              ),
            if (value != saved && saved > 0)
              _text(
                '${debtText('از زمان خرید', 'Since purchase')}: ${((value / saved - 1) * 100).toStringAsFixed(1)}٪',
                color: value >= saved ? P.green : P.red,
              ),
          ],
          const SizedBox(height: 14),
          PillButton(debtText('افزودن پول', 'Add money'), () => _deposit(p)),
        ],
      ),
    );
  }

  Widget _sub(DebtState s) => MoneyCard(
    onTap: () => _edit(_Type.sub, null, s),
    onLongPress: () => _delete(s.debt.name, () => DebtStore.remove(s.debt.id)),
    child: Row(
      children: [
        LivaIconView(MoneyIcons.cycle, size: 26, color: P.text),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _text(s.debt.name, size: 15, strong: true),
              _text(
                '${fmtJalali(s.nextDue, year: false)} · ${_money(s.nextAmount)}',
              ),
            ],
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            backgroundColor: P.ov(0.08),
            foregroundColor: P.text,
            shape: const StadiumBorder(),
          ),
          onPressed: () => DebtStore.pay(s.debt.id),
          child: Text(debtText('پرداخت', 'Pay')),
        ),
      ],
    ),
  );

  Widget _stat(String label, int value, [Color? color]) => Expanded(
    child: MoneyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _text(label),
          const SizedBox(height: 6),
          FittedBox(
            child: _text(_money(value), size: 16, strong: true, color: color),
          ),
        ],
      ),
    ),
  );

  Future<void> _edit(
    _Type type, [
    Map<String, dynamic>? plan,
    DebtState? sub,
  ]) async {
    await showIosSheet<void>(
      context,
      type == _Type.invest ? InvestSheet(plan: plan) : _Edit(type, plan, sub),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = Jalali.now();
    final month = _tx.where(
      (t) => t.jalali.year == now.year && t.jalali.month == now.month,
    );
    int kind(Iterable<Tx> list, Kind k) => _sum(list.where((t) => t.kind == k));
    final balance =
        kind(_tx, Kind.income) -
        kind(_tx, Kind.expense) -
        kind(_tx, Kind.saving);
    final owed = _debts
        .where((d) => !d.recurring)
        .fold<int>(0, (s, d) => s + d.left);
    final gains = _plans
        .where((p) => p['type'] == 'invest')
        .fold<int>(
          0,
          (s, p) => s + (p['value'] as int) - _linked(p['id'] as String),
        );
    final savings = kind(_tx, Kind.saving) + gains;
    final subs = _debts.where((d) => d.recurring).toList();
    final type = _Type.values[_tab];

    if (widget.section == null) {
      final upcoming = _debts.where((d) => !d.finished).toList()
        ..sort(
          (a, b) => a.nextDue.toDateTime().compareTo(b.nextDue.toDateTime()),
        );
      return MoneyPage(
        title: debtText('گزارش', 'Report'),
        children: [
          HeroFigure(
            debtText('دارایی خالص', 'Net worth'),
            _money(balance + savings - owed),
            hint: '${debtText('موجودی', 'Balance')} ${_money(balance)}',
          ),
          Row(
            children: [
              _stat(
                debtText('درآمد ماه', 'Income'),
                kind(month, Kind.income),
                P.green,
              ),
              const SizedBox(width: 10),
              _stat(
                debtText('هزینه ماه', 'Spent'),
                kind(month, Kind.expense),
                P.red,
              ),
            ],
          ),
          Row(
            children: [
              _stat(debtText('پس‌انداز', 'Savings'), savings),
              const SizedBox(width: 10),
              _stat(debtText('بدهی', 'Owed'), owed),
            ],
          ),
          if (upcoming.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 14, 6, 10),
              child: _text(
                debtText('پرداخت‌های پیش‌رو', 'Coming up'),
                size: 15,
                strong: true,
              ),
            ),
          for (final s in upcoming.take(4))
            MoneyCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _text(s.debt.name, size: 14.5, strong: true),
                        _text(fmtJalali(s.nextDue, year: false)),
                      ],
                    ),
                  ),
                  _text(_money(s.nextAmount), size: 14, strong: true),
                ],
              ),
            ),
          const SizedBox(height: 14),
          const Moneyview(reportOnly: true),
        ],
      );
    }

    final items = type == _Type.sub
        ? subs.map(_sub).toList()
        : _plans
              .where((p) => p['type'] == type.name)
              .map(type == _Type.invest ? _investCard : _plan)
              .toList();
    return MoneyPage(
      title: _title(type),
      action: debtText('مورد جدید', 'New'),
      onAction: () => _edit(type),
      children: [
        if (widget.section != 2)
          Segmented(
            labels: [debtText('هدف‌ها', 'Goals'), debtText('سرمایه', 'Invest')],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
        if (type == _Type.sub)
          HeroFigure(
            debtText('هزینه‌ی ماهانه', 'Per month'),
            _money(
              subs.fold<int>(0, (s, d) => s + d.nextAmount ~/ d.debt.every),
            ),
          )
        else
          const SizedBox(height: 14),
        ...items,
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: _text(debtText('هنوز چیزی اضافه نشده', 'Nothing yet')),
            ),
          ),
      ],
    );
  }
}

class _Edit extends StatefulWidget {
  const _Edit(this.type, this.plan, this.sub);
  final DebtState? sub;
  final _Type type;
  final Map<String, dynamic>? plan;
  @override
  State<_Edit> createState() => _EditState();
}

class _EditState extends State<_Edit> {
  late final _name = TextEditingController(
    text: widget.plan?['name'] as String? ?? '',
  );
  late final _value = TextEditingController(
    text: widget.plan == null ? '' : '${widget.plan!['value']}',
  );
  final _category = TextEditingController();
  Jalali _due = Jalali.now();

  int _every = 1;

  @override
  void initState() {
    super.initState();
    final s = widget.sub;
    if (s == null) return;
    _name.text = s.debt.name;
    _value.text = '${s.debt.installment}';
    _category.text = s.debt.lender;
    _every = s.debt.every;
    _due = s.nextDue;
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      (widget.type == _Type.invest || _digits(_value.text) > 0);

  @override
  void dispose() {
    _name.dispose();
    _value.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_valid) return;
    final id =
        widget.plan?['id'] as String? ??
        DateTime.now().microsecondsSinceEpoch.toString();
    final name = _name.text.trim();
    final value = _digits(_value.text);
    if (widget.type == _Type.sub) {
      final old = widget.sub;
      final first = old == null
          ? _due
          : Debt.shift(_due, -old.payments.length * _every);
      final debt = Debt(
        id: old?.debt.id ?? id,
        name: name,
        lender: _category.text.trim(),
        isLoan: false,
        total: 0,
        installment: value,
        prepaid: 0,
        firstDue: first,
        every: _every,
      );
      old == null ? await DebtStore.add(debt) : await DebtStore.update(debt);
    } else {
      final store = MoneyStore();
      final plans = await store.loadMaps('plans');
      final item = {
        'id': id,
        'type': widget.type.name,
        'name': name,
        'value': value,
      };
      final i = plans.indexWhere((p) => p['id'] == id);
      if (i < 0) {
        plans.add(item);
      } else {
        plans[i] = item;
      }
      await store.savePlans(plans);
    }
    if (mounted) Navigator.pop(context);
  }

  Widget _field(TextEditingController c, String hint, [TextInputType? type]) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: type,
          onChanged: (_) => setState(() {}),
          decoration: formInput(hint),
        ),
      );

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: _title(widget.type),
    saveEnabled: _valid,
    onSave: _save,
    child: Column(
      children: [
        _field(_name, debtText('نام (مثلاً سفر، طلا، باشگاه)', 'Name')),
        _field(_value, switch (widget.type) {
          _Type.goal => debtText('مبلغ هدف (تومان)', 'Target'),
          _Type.invest => debtText('ارزش فعلی (تومان)', 'Current value'),
          _Type.sub => debtText('مبلغ هر دوره (تومان)', 'Amount per period'),
        }, TextInputType.number),
        if (widget.type == _Type.sub) ...[
          _field(_category, debtText('دسته‌بندی', 'Category')),
          Wrap(
            spacing: 8,
            children: [
              for (final (months, fa, en) in const [
                (1, 'ماهانه', 'Monthly'),
                (3, 'سه‌ماهه', 'Quarterly'),
                (6, 'شش‌ماهه', 'Half-yearly'),
                (12, 'سالانه', 'Yearly'),
              ])
                ChoiceChip(
                  label: Text(debtText(fa, en)),
                  selected: _every == months,
                  onSelected: (_) => setState(() => _every = months),
                ),
            ],
          ),
          ListTile(
            title: Text(debtText('اولین سررسید', 'First due')),
            trailing: Text(fmtJalali(_due)),
            onTap: () async {
              final picked = await showDateTimeSheet(
                context,
                date: _due,
                today: Jalali.now(),
                startAtTime: false,
              );
              if (picked != null && mounted) setState(() => _due = picked.date);
            },
          ),
        ],
      ],
    ),
  );
}

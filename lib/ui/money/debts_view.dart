import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/format.dart';
import '../../data/storage/app_storage.dart';
import '../../data/stores/debt_store.dart';
import '../../routes/ios_sheet.dart';
import '../../widgets/confirm_dialog.dart';
import 'debt_detail.dart';
import 'money_kit.dart';
import '../../widgets/pickers.dart';
import '../../widgets/sheet_frame.dart';

class DebtsView extends StatefulWidget {
  const DebtsView({super.key});
  @override
  State<DebtsView> createState() => _DebtsViewState();
}

class _DebtsViewState extends State<DebtsView> {
  List<DebtState> _items = [];

  @override
  void initState() {
    super.initState();
    AppStorage.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    AppStorage.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final items = (await DebtStore.load()).where((s) => !s.recurring).toList();
    if (mounted) setState(() => _items = items);
  }

  Widget _card(DebtState s) => MoneyCard(
    onTap: () async {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DebtDetail(
            id: s.debt.id,
            onEdit: (ctx, x) => showIosSheet<void>(ctx, _AddDebt(edit: x)),
            onDelete: (ctx, x) async {
              if (!await confirmDelete(
                ctx,
                title: x.debt.name,
                body: debtText(
                  'حذف شود؟ تراکنش‌ها می‌مانند.',
                  'Delete it? Transactions stay.',
                ),
              )) {
                return false;
              }
              await DebtStore.remove(x.debt.id);
              return true;
            },
          ),
        ),
      );
      await _load();
    },
    onLongPress: () async {
      if (await confirmDelete(
        context,
        title: s.debt.name,
        body: debtText(
          'حذف شود؟ تراکنش‌ها می‌مانند.',
          'Delete it? Transactions stay.',
        ),
      )) {
        await DebtStore.remove(s.debt.id);
        await _load();
      }
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Ring(s.progress),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.debt.name,
                    style: TextStyle(
                      color: P.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${s.debt.isLoan ? debtText('وام', 'Loan') : debtText('بدهی', 'Debt')} · ${s.debt.lender}',
                    style: TextStyle(color: P.textSec, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _line(debtText('مانده', 'Left'), formatAmount(s.left)),
        _line(debtText('پرداخت‌شده', 'Paid'), formatAmount(s.paid)),
        if (!s.finished)
          _line(
            debtText('سررسید بعدی', 'Next due'),
            fmtJalali(s.nextDue, year: false),
          ),
        if (s.debt.receipts.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (final path in s.debt.receipts)
                GestureDetector(
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => Dialog(
                      child: InteractiveViewer(child: Image.file(File(path))),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(path),
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        if (!s.finished) ...[
          const SizedBox(height: 14),
          PillButton(
            '${debtText('پرداخت قسط', 'Pay')}  ${formatAmount(s.nextAmount)}',
            () => DebtStore.pay(s.debt.id),
          ),
        ],
      ],
    ),
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: P.textSec, fontSize: 13)),
        ),
        Text(
          value,
          style: TextStyle(
            color: P.text,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Future<void> _form([DebtState? edit]) async {
    await showIosSheet<void>(context, _AddDebt(edit: edit));
    await _load();
  }

  @override
  Widget build(BuildContext context) => MoneyPage(
    title: debtText('وام و بدهی', 'Loans & debts'),
    action: debtText('وام یا بدهی جدید', 'New loan or debt'),
    onAction: _form,
    children: [
      HeroFigure(
        debtText('مانده‌ی کل', 'Still owed'),
        formatAmount(_items.fold<int>(0, (sum, s) => sum + s.left)),
      ),
      for (final s in _items) _card(s),
    ],
  );
}

class _AddDebt extends StatefulWidget {
  const _AddDebt({this.edit});
  final DebtState? edit;
  @override
  State<_AddDebt> createState() => _AddDebtState();
}

class _AddDebtState extends State<_AddDebt> {
  final _name = TextEditingController();
  final _lender = TextEditingController();
  final _total = TextEditingController();
  final _inst = TextEditingController();
  final _pre = TextEditingController();
  bool _loan = true;
  Jalali _due = Jalali.fromDateTime(
    DateTime.now().add(const Duration(days: 30)),
  );
  List<String> _receipts = [];

  @override
  void initState() {
    super.initState();
    final s = widget.edit;
    if (s == null) return;
    final d = s.debt;
    _name.text = d.name;
    _lender.text = d.lender;
    _total.text = '${d.total}';
    _inst.text = '${d.installment}';
    _pre.text = '${d.prepaid}';
    _loan = d.isLoan;
    _due = s.nextDue;
    _receipts = [...d.receipts];
  }

  Future<void> _addReceipt() async {
    final picked = await FlutterFileDialog.pickFile(
      params: const OpenFileDialogParams(mimeTypesFilter: ['image/*']),
    );
    if (picked == null) return;
    final dir = await const MethodChannel('com.example.liva/update')
        .invokeMethod<String>('receiptsDir');
    final saved = await File(picked)
        .copy('$dir/${DateTime.now().microsecondsSinceEpoch}.jpg');
    if (mounted) setState(() => _receipts.add(saved.path));
  }

  /// Accepts Persian, Arabic and Latin digits, with or without separators.
  static int _number(TextEditingController c) {
    var out = '';
    for (final u in c.text.runes) {
      if (u >= 0x30 && u <= 0x39) out += '${u - 0x30}';
      if (u >= 0x6F0 && u <= 0x6F9) out += '${u - 0x6F0}';
      if (u >= 0x660 && u <= 0x669) out += '${u - 0x660}';
    }
    return int.tryParse(out) ?? 0;
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _number(_total) > 0 &&
      _number(_pre) < _number(_total);

  @override
  void dispose() {
    for (final c in [_name, _lender, _total, _inst, _pre]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(TextEditingController c, String hint, {bool number = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          onChanged: (_) => setState(() {}),
          decoration: formInput(hint),
        ),
      );

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: debtText('وام یا بدهی جدید', 'New loan or debt'),
    saveEnabled: _valid,
    onSave: () async {
      if (!_valid) return;
      final total = _number(_total);
      final inst = _number(_inst);
      final old = widget.edit;
      // Keep recorded payments: the first due date is derived from the next one.
      final first = old == null
          ? _due
          : (_due == old.nextDue
                ? old.debt.firstDue
                : Debt.shift(_due, -old.payments.length * old.debt.every));
      final debt = Debt(
        every: old?.debt.every ?? 1,
        receipts: _receipts,
        id: old?.debt.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        name: _name.text.trim(),
        lender: _lender.text.trim(),
        isLoan: _loan,
        total: total,
        installment: inst > 0 && inst < total ? inst : total,
        prepaid: _number(_pre),
        firstDue: first,
      );
      old == null ? await DebtStore.add(debt) : await DebtStore.update(debt);
      if (context.mounted) Navigator.pop(context);
    },
    child: Column(
      children: [
        SwitchListTile(
          title: Text(debtText('وام بانکی است', 'It is a bank loan')),
          value: _loan,
          onChanged: (v) => setState(() => _loan = v),
        ),
        _field(_name, debtText('نام', 'Name')),
        _field(_lender, debtText('بانک یا شخص', 'Bank or person')),
        _field(
          _total,
          debtText('مبلغ کل بازپرداخت (تومان)', 'Total to repay'),
          number: true,
        ),
        _field(
          _inst,
          debtText(
            'مبلغ هر قسط (خالی = یک‌جا)',
            'Installment (empty = one payment)',
          ),
          number: true,
        ),
        _field(
          _pre,
          debtText('قبلاً پرداخت‌شده', 'Already paid'),
          number: true,
        ),
        TextButton.icon(
          onPressed: _addReceipt,
          icon: const Icon(Icons.receipt_long_outlined),
          label: Text(
            '${debtText('افزودن رسید', 'Add receipt')} (${numText(_receipts.length)})',
          ),
        ),
        ListTile(
          title: Text(debtText('سررسید بعدی', 'Next due')),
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
    ),
  );
}

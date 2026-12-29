import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/utils/format.dart';
import '../../data/stores/debt_store.dart';
import '../../data/stores/money_store.dart';
import '../../widgets/detail_parts.dart';
import 'money_widgets.dart';

/// Everything known about one expense, income or saving.
class TxDetail extends StatefulWidget {
  const TxDetail({
    super.key,
    required this.tx,
    required this.onEdit,
    required this.onDelete,
    required this.onChanged,
  });
  final Tx tx;
  final void Function(Tx) onEdit, onDelete, onChanged;
  @override
  State<TxDetail> createState() => _TxDetailState();
}

class _TxDetailState extends State<TxDetail> {
  late Tx _tx = widget.tx;

  Future<void> _editBank() async {
    var typed = _tx.bank ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(debtText('نام بانک', 'Bank')),
        content: TextFormField(
          initialValue: typed,
          autofocus: true,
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
    if (ok != true || !mounted) return;
    final next = Tx(
      id: _tx.id,
      kind: _tx.kind,
      category: _tx.category,
      title: _tx.title,
      amount: _tx.amount,
      date: _tx.date,
      link: _tx.link,
      bank: typed.trim().isEmpty ? null : typed.trim(),
    );
    setState(() => _tx = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final list = categories[_tx.kind]!;
    final cat = list.firstWhere(
      (c) => c.key == _tx.category,
      orElse: () => list.last,
    );
    final d = _tx.date;
    final time =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return DetailScaffold(
      title: debtText('جزئیات تراکنش', 'Transaction'),
      actions: DetailActions(
        primaryLabel: debtText('نام بانک', 'Bank name'),
        onPrimary: _editBank,
        editLabel: tr('edit'),
        onEdit: () {
          Navigator.pop(context);
          widget.onEdit(_tx);
        },
        deleteLabel: tr('delete'),
        onDelete: () {
          Navigator.pop(context);
          widget.onDelete(_tx);
        },
      ),
      children: [
        DetailSummary(
          icon: cat.icon,
          title: formatAmount(_tx.amount.round()),
          headline: _tx.kind.label,
          urgent: _tx.kind == Kind.expense,
        ),
        const SizedBox(height: 22),
        InfoGroup(
          items: [
            InfoItem(debtText('بابت', 'For'), cat.label),
            if (_tx.title.isNotEmpty)
              InfoItem(debtText('توضیحات', 'Description'), _tx.title),
            InfoItem(
              debtText('بانک', 'Bank'),
              _tx.bank ?? debtText('ثبت نشده', 'Not set'),
              dim: _tx.bank == null,
            ),
            InfoItem(tr('date'), fmtJalali(_tx.jalali)),
            InfoItem(tr('time'), numText(time)),
          ],
        ),
      ],
    );
  }
}

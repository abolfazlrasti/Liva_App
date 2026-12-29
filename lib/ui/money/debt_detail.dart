import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/utils/format.dart';
import '../../data/stores/debt_store.dart';
import '../../widgets/detail_parts.dart';
import 'money_kit.dart';

class DebtDetail extends StatefulWidget {
  const DebtDetail({
    super.key,
    required this.id,
    required this.onEdit,
    required this.onDelete,
  });
  final String id;
  final Future<void> Function(BuildContext, DebtState) onEdit;
  final Future<bool> Function(BuildContext, DebtState) onDelete;
  @override
  State<DebtDetail> createState() => _DebtDetailState();
}

class _DebtDetailState extends State<DebtDetail> {
  DebtState? _s;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await DebtStore.load();
    if (!mounted) return;
    setState(() => _s = all.where((x) => x.debt.id == widget.id).firstOrNull);
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (s == null) return MoneyPage(title: '', children: const []);
    return DetailScaffold(
      title: s.debt.isLoan
          ? debtText('جزئیات وام', 'Loan')
          : debtText('جزئیات بدهی', 'Debt'),
      actions: DetailActions(
        primaryLabel: s.finished
            ? debtText('تسویه شده', 'Paid off')
            : '${debtText('پرداخت', 'Pay')} ${formatAmount(s.nextAmount)}',
        onPrimary: () async {
          await DebtStore.pay(s.debt.id);
          await _load();
        },
        editLabel: tr('edit'),
        onEdit: () async {
          await widget.onEdit(context, s);
          await _load();
        },
        deleteLabel: tr('delete'),
        onDelete: () async {
          if (await widget.onDelete(context, s) && context.mounted) {
            Navigator.pop(context);
          }
        },
      ),
      children: [
        DetailSummary(
          icon: MoneyIcons.loan,
          title: s.debt.name,
          headline: '${debtText('مانده', 'Left')} ${formatAmount(s.left)}',
        ),
        const SizedBox(height: 22),
        InfoGroup(
          items: [
            InfoItem(debtText('بانک یا شخص', 'Lender'), s.debt.lender),
            InfoItem(debtText('مبلغ کل', 'Total'), formatAmount(s.debt.total)),
            InfoItem(
              debtText('پرداخت‌شده', 'Paid'),
              '${formatAmount(s.paid)} (${numText((s.progress * 100).round())}٪)',
            ),
            InfoItem(
              debtText('مبلغ هر قسط', 'Installment'),
              formatAmount(s.debt.installment),
            ),
            if (!s.finished)
              InfoItem(
                debtText('سررسید بعدی', 'Next due'),
                fmtJalali(s.nextDue),
              ),
          ],
        ),
        if (s.payments.isNotEmpty) ...[
          const SizedBox(height: 22),
          DetailSectionLabel(debtText('پرداخت‌ها', 'Payments')),
          InfoGroup(
            items: [
              for (final t in s.payments)
                InfoItem(fmtJalali(t.jalali), formatAmount(t.amount.round())),
            ],
          ),
        ],
      ],
    );
  }
}

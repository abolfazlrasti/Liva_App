import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import 'money_kit.dart';

import '../../core/theme/palette.dart';
import '../../data/storage/app_storage.dart';
import '../../data/stores/debt_store.dart';
import '../../data/stores/market.dart';
import '../../data/stores/money_store.dart';
import '../../widgets/sheet_frame.dart';

/// Latin digits and dot from any keyboard, without separators.
double parseAmount(String text) {
  final out = StringBuffer();
  for (final u in text.runes) {
    if (u >= 0x30 && u <= 0x39) out.write(u - 0x30);
    if (u >= 0x6F0 && u <= 0x6F9) out.write(u - 0x6F0);
    if (u >= 0x660 && u <= 0x669) out.write(u - 0x660);
    if (u == 0x2E || u == 0x66B || u == 0x2F) out.write('.');
  }
  return double.tryParse(out.toString()) ?? 0;
}

/// New investment, or another purchase of an existing one.
class InvestSheet extends StatefulWidget {
  const InvestSheet({super.key, this.plan});
  final Map<String, dynamic>? plan;
  @override
  State<InvestSheet> createState() => _InvestSheetState();
}

class _InvestSheetState extends State<InvestSheet> {
  late final _name = TextEditingController(
    text: widget.plan?['name'] as String? ?? '',
  );
  final _qty = TextEditingController();
  final _cost = TextEditingController();
  late Asset? _asset = assetByKey(widget.plan?['asset']);
  Asset? _quoted;
  Future<int?>? _price;

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      parseAmount(_cost.text) > 0 &&
      (_asset == null || parseAmount(_qty.text) > 0);

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_valid) return;
    final store = MoneyStore();
    final now = DateTime.now();
    final old = widget.plan;
    final id = old?['id'] as String? ?? now.microsecondsSinceEpoch.toString();
    final name = _name.text.trim();
    final cost = parseAmount(_cost.text).round();
    final plans = await store.loadMaps('plans');
    final item = <String, dynamic>{
      ...?old,
      'id': id,
      'type': 'invest',
      'name': name,
      if (_asset != null) 'asset': _asset!.key,
      if (_asset != null)
        'qty': ((old?['qty'] as num?) ?? 0) + parseAmount(_qty.text),
      // Until a price arrives the value is what was paid.
      'value': ((old?['value'] as int?) ?? 0) + cost,
    };
    final i = plans.indexWhere((p) => p['id'] == id);
    if (i < 0) {
      plans.add(item);
    } else {
      plans[i] = item;
    }
    await store.savePlans(plans);
    await store.save([
      ...await store.load(),
      Tx(
        id: now.microsecondsSinceEpoch.toString(),
        kind: Kind.saving,
        category: 'General savings',
        title: name,
        amount: cost.toDouble(),
        date: now,
        link: id,
      ),
    ]);
    AppStorage.revision.value++;
    Market.refresh(force: true);
    if (mounted) Navigator.pop(context);
  }

  Widget _field(TextEditingController c, String hint, {bool number = true}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: number
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          onChanged: (v) => setState(() {
            if (c == _name && widget.plan == null) _asset = detectAsset(v);
          }),
          decoration: formInput(hint),
        ),
      );

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: debtText('خرید دارایی', 'Buy asset'),
    saveEnabled: _valid,
    onSave: _save,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          _name,
          debtText('چه خریدی؟ (مثلاً خرید طلا)', 'What did you buy?'),
          number: false,
        ),
        if (widget.plan == null)
          Wrap(
            spacing: 8,
            children: [
              for (final a in assets)
                ChoiceChip(
                  label: Text(a.fa),
                  selected: _asset == a,
                  showCheckmark: false,
                  onSelected: (on) => setState(() => _asset = on ? a : null),
                ),
            ],
          ),
        const SizedBox(height: 10),
        if (_asset != null)
          _field(
            _qty,
            '${debtText('مقدار خریداری‌شده', 'Quantity')} (${_asset!.unit})',
          ),
        _field(_cost, debtText('کل مبلغ پرداختی (تومان)', 'Total paid')),
        if (_asset != null && parseAmount(_qty.text) > 0)
          FutureBuilder<int?>(
            future: _quoted == _asset
                ? _price
                : (_price = Market.quote((_quoted = _asset)!)),
            builder: (context, snap) {
              if (snap.data == null) return const SizedBox.shrink();
              final estimate = (snap.data! * parseAmount(_qty.text)).round();
              final paid = parseAmount(_cost.text).round();
              final diff = paid - estimate;
              return MoneyCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${debtText('ارزش امروز', 'Today')}: ${formatAmount(estimate)}',
                      style: TextStyle(
                        color: P.text,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (paid <= 0)
                      TextButton(
                        onPressed: () =>
                            setState(() => _cost.text = '$estimate'),
                        child: Text(
                          debtText('تأیید و ثبت همین مبلغ', 'Use this amount'),
                        ),
                      )
                    else if (diff != 0)
                      Text(
                        '${formatAmount(diff.abs())} ${diff < 0 ? debtText('کمتر خریدی', 'below market') : debtText('بیشتر خریدی', 'above market')}',
                        style: TextStyle(color: P.textSec, fontSize: 12.5),
                      ),
                  ],
                ),
              );
            },
          ),
        Text(
          _asset == null
              ? debtText(
                  'قیمت آنلاین ندارد؛ ارزش همان مبلغ خرید است.',
                  'No online price.',
                )
              : debtText(
                  'با اتصال اینترنت ارزش روز خودکار حساب می‌شود.',
                  'Value updates when online.',
                ),
          style: TextStyle(color: P.textSec, fontSize: 12),
        ),
      ],
    ),
  );
}

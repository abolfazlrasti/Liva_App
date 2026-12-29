import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/format.dart';
import '../../data/stores/debt_store.dart';
import '../../data/stores/market.dart';
import '../../routes/ios_sheet.dart';
import 'invest_sheet.dart';
import 'money_kit.dart';

class InvestDetail extends StatefulWidget {
  const InvestDetail({super.key, required this.plan, required this.cost});
  final Map<String, dynamic> plan;
  final int cost;
  @override
  State<InvestDetail> createState() => _InvestDetailState();
}

class _InvestDetailState extends State<InvestDetail> {
  late final Asset? _asset = assetByKey(widget.plan['asset']);
  late final Future<List<(DateTime, double)>>? _history = _asset == null
      ? null
      : Market.history(_asset);
  int _days = 30;

  Widget _row(String label, String value, [Color? color]) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: P.textSec, fontSize: 13)),
        ),
        Text(
          value,
          style: TextStyle(
            color: color ?? P.text,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = widget.plan;
    final value = p['value'] as int;
    final gain = value - widget.cost;
    final qty = (p['qty'] as num?)?.toDouble() ?? 0;
    return MoneyPage(
      title: p['name'] as String,
      action: debtText('خرید بیشتر', 'Buy more'),
      onAction: () async {
        await showIosSheet<void>(context, InvestSheet(plan: p));
        if (context.mounted) Navigator.pop(context);
      },
      children: [
        HeroFigure(
          debtText('ارزش فعلی', 'Current value'),
          formatAmount(value),
          hint:
              '${gain >= 0 ? debtText('سود', 'Gain') : debtText('ضرر', 'Loss')} ${formatAmount(gain.abs())}',
        ),
        if (_history != null)
          MoneyCard(
            child: FutureBuilder<List<(DateTime, double)>>(
              future: _history,
              builder: (context, snap) {
                final from = DateTime.now().subtract(Duration(days: _days));
                final points = [
                  for (final h in snap.data ?? const <(DateTime, double)>[])
                    if (h.$1.isAfter(from)) h.$2,
                ];
                final change = points.length < 2
                    ? null
                    : (points.last / points.first - 1) * 100;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 150,
                      child: points.length < 2
                          ? Center(
                              child: Text(
                                snap.connectionState == ConnectionState.waiting
                                    ? '…'
                                    : debtText(
                                        'نمودار در دسترس نیست',
                                        'No chart',
                                      ),
                                style: TextStyle(color: P.textSec),
                              ),
                            )
                          : CustomPaint(
                              painter: _Line(
                                points,
                                change! >= 0 ? P.green : P.red,
                              ),
                            ),
                    ),
                    if (change != null)
                      Text(
                        '${change.toStringAsFixed(1)}٪${_asset!.crypto ? ' (USDT)' : ''}',
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(color: P.textSec, fontSize: 12),
                      ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      children: [
                        for (final (days, fa, en) in const [
                          (7, '۱ هفته', '1W'),
                          (30, '۱ ماه', '1M'),
                          (182, '۶ ماه', '6M'),
                          (365, '۱ سال', '1Y'),
                        ])
                          ChoiceChip(
                            label: Text(debtText(fa, en)),
                            showCheckmark: false,
                            selected: _days == days,
                            onSelected: (_) => setState(() => _days = days),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        MoneyCard(
          child: Column(
            children: [
              if (_asset != null)
                _row(
                  debtText('مقدار', 'Quantity'),
                  '${numText(qty % 1 == 0 ? qty.toInt() : qty)} ${_asset.unit}',
                ),
              _row(debtText('مبلغ خرید', 'Cost'), formatAmount(widget.cost)),
              if (qty > 0)
                _row(
                  debtText('میانگین قیمت خرید', 'Average price'),
                  formatAmount((widget.cost / qty).round()),
                ),
              if (p['price'] != null)
                _row(
                  debtText('قیمت فعلی هر واحد', 'Price now'),
                  formatAmount(p['price'] as int),
                ),
              _row(
                debtText('سود / ضرر', 'Profit / loss'),
                '${gain < 0 ? '−' : '+'}${formatAmount(gain.abs())}',
                gain >= 0 ? P.green : P.red,
              ),
            ],
          ),
        ),
        if (_asset != null)
          Center(
            child: Text(
              'NerkhAra · nerkhara.com',
              style: TextStyle(color: P.textSec, fontSize: 11),
            ),
          ),
      ],
    );
  }
}

class _Line extends CustomPainter {
  _Line(this.points, this.color);
  final List<double> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    var low = points.first, high = points.first;
    for (final v in points) {
      if (v < low) low = v;
      if (v > high) high = v;
    }
    final span = high == low ? 1.0 : high - low;
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = size.width * i / (points.length - 1);
      final y = 6 + (size.height - 12) * (1 - (points[i] - low) / span);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_Line old) => old.points != points || old.color != color;
}

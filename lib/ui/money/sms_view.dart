import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/format.dart';
import '../../data/storage/app_storage.dart';
import '../../data/stores/bank_parser.dart';
import '../../data/stores/debt_store.dart';
import '../../data/stores/money_store.dart';
import '../../routes/ios_sheet.dart';
import '../../widgets/sheet_frame.dart';
import '../../widgets/liva_icons.dart';
import 'money_kit.dart';
import 'money_widgets.dart' hide parseAmount;
import 'invest_sheet.dart' show parseAmount;

const _channel = MethodChannel('com.example.liva/sms');

typedef Pending = ({
  String key,
  String sender,
  String body,
  DateTime date,
  BankSms sms,
});

/// Bank SMS waiting for confirmation. Nothing reaches Money without a tap.
class SmsView extends StatefulWidget {
  const SmsView({super.key});
  @override
  State<SmsView> createState() => _SmsViewState();
}

class _SmsViewState extends State<SmsView> {
  // Only the chosen senders and rejected keys are stored, never message text.
  static const _key = 'sms_v1';
  Set<String> _senders = {}, _rejected = {};
  List<String> _available = [];
  List<Pending> _pending = [];
  // Bank names as written inside their own messages.
  final Map<String, String> _banks = {};
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool ask = false}) async {
    final allowed =
        await _channel.invokeMethod<bool>(ask ? 'request' : 'granted') ?? false;
    final raw = await AppStorage.read(_key);
    final saved = raw == null
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;
    _senders = {...(saved['senders'] as List? ?? []).cast<String>()};
    _rejected = {...(saved['rejected'] as List? ?? []).cast<String>()};
    final found = <Pending>[];
    final senders = <String>{};
    if (allowed) {
      final since = DateTime.now()
          .subtract(const Duration(days: 30))
          .millisecondsSinceEpoch;
      final inbox =
          await _channel.invokeListMethod<Map>('inbox', {'since': since}) ?? [];
      final imported = {for (final t in await MoneyStore().load()) t.id};
      for (final m in inbox) {
        final sender = m['sender'] as String? ?? '';
        final body = m['body'] as String? ?? '';
        final date = m['date'] as int;
        final sms = parseBankSms(body);
        if (sms == null) continue;
        senders.add(sender);
        final bank = bankName(body);
        if (bank != null) _banks[sender] = bank;
        final key = 'sms_${sender}_${date}_${body.length}';
        if (_senders.contains(sender) &&
            !_rejected.contains(key) &&
            !imported.contains(key)) {
          found.add((
            key: key,
            sender: sender,
            body: body,
            date: DateTime.fromMillisecondsSinceEpoch(date),
            sms: sms,
          ));
        }
      }
    }
    if (mounted) {
      setState(() {
        _allowed = allowed;
        _available = {...senders, ..._senders}.toList();
        _pending = found;
      });
    }
  }

  Future<void> _store() => AppStorage.write(
    _key,
    jsonEncode({'senders': _senders.toList(), 'rejected': _rejected.toList()}),
  );

  Future<void> _open(Pending p) async {
    await showIosSheet<void>(
      context,
      _Confirm(
        p,
        onReject: () async {
          _rejected.add(p.key);
          await _store();
        },
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: AppSettings.instance.direction,
    child: Scaffold(
      backgroundColor: P.bg,
      appBar: AppBar(
        backgroundColor: P.bg,
        foregroundColor: P.text,
        centerTitle: true,
        title: Text(
          debtText('پیامک‌های بانکی', 'Bank SMS'),
          style: const TextStyle(fontSize: 16),
        ),
      ),
      body: _allowed == false
          ? Center(
              child: FilledButton(
                onPressed: () => _load(ask: true),
                child: Text(
                  debtText('اجازه‌ی خواندن پیامک', 'Allow reading SMS'),
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  debtText(
                    'فرستنده‌های بانک خودت را انتخاب کن',
                    'Choose your bank senders',
                  ),
                  style: TextStyle(color: P.textSec, fontSize: 13),
                ),
                const SizedBox(height: 8),
                for (final s in _available)
                  MoneyCard(
                    child: Row(
                      children: [
                        LivaIconView(
                          MoneyIcons.message,
                          size: 24,
                          color: P.text,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _banks[s] ??
                                    debtText('فرستنده‌ی بانکی', 'Bank sender'),
                                style: TextStyle(
                                  color: P.text,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                s,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  color: P.textSec,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _senders.contains(s),
                          onChanged: (on) async {
                            on ? _senders.add(s) : _senders.remove(s);
                            await _store();
                            await _load();
                          },
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                if (_pending.isEmpty)
                  Text(
                    debtText('چیزی در انتظار تأیید نیست', 'Nothing waiting'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: P.textSec),
                  ),
                for (final bank in {
                  for (final p in _pending) _banks[p.sender] ?? p.sender,
                }) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 12, 6, 6),
                    child: Text(
                      bank,
                      style: TextStyle(
                        color: P.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  for (final p in _pending.where(
                    (p) => (_banks[p.sender] ?? p.sender) == bank,
                  ))
                    Card(
                      color: P.light ? Colors.white : P.surface,
                      child: ListTile(
                        onTap: () => _open(p),
                        title: Text(
                          '${p.sms.income ? '+' : '−'} ${formatAmount(p.sms.toman)}',
                          style: TextStyle(
                            color: p.sms.income ? P.green : P.red,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${fmtJalali(Tx(id: '', kind: Kind.expense, category: '', title: '', amount: 0, date: p.date).jalali)}${p.sms.review ? debtText(' · مبلغ را بررسی کن', ' · check amount') : ''}',
                          style: TextStyle(color: P.textSec, fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ],
            ),
    ),
  );
}

class _Confirm extends StatefulWidget {
  const _Confirm(this.item, {required this.onReject});
  final Pending item;
  final Future<void> Function() onReject;
  @override
  State<_Confirm> createState() => _ConfirmState();
}

class _ConfirmState extends State<_Confirm> {
  late Kind _kind = widget.item.sms.income ? Kind.income : Kind.expense;
  late String _category = categories[_kind]!.last.key;
  late final _title = TextEditingController(text: widget.item.sms.label);
  late final _amount = TextEditingController(
    text: _group('${widget.item.sms.toman}'),
  );
  late final _bank = TextEditingController(
    text: bankName(widget.item.body) ?? '',
  );
  List<DebtState> _debts = [];
  String? _link;
  bool _catOpen = false, _linkOpen = false;

  @override
  void initState() {
    super.initState();
    DebtStore.load().then((all) {
      if (!mounted) return;
      final open = all.where((d) => !d.finished).toList();
      // Suggest the installment whose amount matches.
      final match = widget.item.sms.income
          ? const <DebtState>[]
          : open.where((d) => d.nextAmount == widget.item.sms.toman).toList();
      setState(() {
        _debts = open;
        if (match.length == 1) _pick(match.first);
      });
    });
  }

  void _pick(DebtState? d) {
    _link = d?.debt.id;
    if (d != null) {
      _kind = Kind.expense;
      _category = d.recurring ? 'Subscriptions' : 'Installment';
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _bank.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseAmount(_amount.text).round();
    if (amount <= 0) return;
    final money = MoneyStore();
    final bank = _bank.text.trim();
    await money.save([
      ...await money.load(),
      Tx(
        id: widget.item.key,
        kind: _kind,
        category: _category,
        title: _title.text.trim(),
        amount: amount.toDouble(),
        date: widget.item.date,
        link: _link,
        bank: bank.isEmpty ? null : bank,
      ),
    ]);
    AppStorage.revision.value++;
    if (mounted) Navigator.pop(context);
  }

  /// A row that opens to show its choices, like «بابت» in a new transaction.
  Widget _picker(
    Widget leading,
    String title,
    bool open,
    VoidCallback toggle,
    List<Widget> chips,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: P.field,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          children: [
            InkWell(
              onTap: () {
                FocusManager.instance.primaryFocus?.unfocus();
                toggle();
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    leading,
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: P.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      open
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: P.textSec,
                    ),
                  ],
                ),
              ),
            ),
            if (open)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                child: Wrap(spacing: 8, runSpacing: 8, children: chips),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _chip(
    String label,
    bool selected,
    VoidCallback onTap, [
    LivaIcon? icon,
  ]) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? P.text : P.ov(0.06),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            LivaIconView(
              icon,
              size: 16,
              color: selected ? P.onAccent : P.textSec,
            ),
            const SizedBox(width: 7),
          ],
          Text(
            label,
            style: TextStyle(
              color: selected ? P.onAccent : P.text,
              fontSize: 13,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    TextEditingController c,
    String hint, {
    TextInputType? type,
    List<TextInputFormatter>? format,
    TextStyle? style,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      keyboardType: type,
      inputFormatters: format,
      style: style,
      decoration: formInput(hint),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cat = categories[_kind]!.firstWhere(
      (c) => c.key == _category,
      orElse: () => categories[_kind]!.last,
    );
    final linked = _debts.where((d) => d.debt.id == _link);
    return SheetFrame(
      title: debtText('تأیید تراکنش', 'Confirm'),
      onSave: _save,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The message itself, in its own readable box.
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: P.field,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: P.ov(0.1)),
            ),
            child: Text(
              widget.item.body.trim(),
              style: TextStyle(color: P.text, fontSize: 13.5, height: 1.8),
            ),
          ),
          _field(_bank, debtText('نام بانک', 'Bank')),
          _field(
            _amount,
            debtText('مبلغ (تومان)', 'Amount'),
            type: TextInputType.number,
            format: [_Thousands()],
            style: TextStyle(
              color: P.text,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Segmented(
              labels: [for (final k in Kind.values) k.label],
              dots: [for (final k in Kind.values) k.color],
              index: _kind.index,
              onChanged: (i) => setState(() {
                _kind = Kind.values[i];
                _category = categories[_kind]!.last.key;
                _link = null;
              }),
            ),
          ),
          _picker(
            LivaIconView(cat.icon, size: 20, color: _kind.color),
            '${debtText('بابت', 'For')}: ${cat.label}',
            _catOpen,
            () => setState(() => _catOpen = !_catOpen),
            [
              for (final c in categories[_kind]!)
                _chip(
                  c.label,
                  _category == c.key,
                  () => setState(() {
                    _category = c.key;
                    _catOpen = false;
                  }),
                  c.icon,
                ),
            ],
          ),
          _field(_title, debtText('توضیحات', 'Description')),
          if (_debts.isNotEmpty && _kind == Kind.expense)
            _picker(
              LivaIconView(MoneyIcons.cycle, size: 20, color: P.textSec),
              linked.isEmpty
                  ? debtText(
                      'قسط یا اشتراک (اختیاری)',
                      'Installment or subscription',
                    )
                  : linked.first.debt.name,
              _linkOpen,
              () => setState(() => _linkOpen = !_linkOpen),
              [
                for (final d in _debts)
                  _chip(
                    d.debt.name,
                    _link == d.debt.id,
                    () => setState(() {
                      _pick(_link == d.debt.id ? null : d);
                      _linkOpen = false;
                    }),
                  ),
              ],
            ),
          TextButton(
            onPressed: () async {
              await widget.onReject();
              if (context.mounted) Navigator.pop(context);
            },
            child: Text(
              debtText('رد کردن', 'Reject'),
              style: TextStyle(color: P.red),
            ),
          ),
        ],
      ),
    );
  }
}

/// 500000 → 500,000
String _group(String digits) =>
    digits.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class _Thousands extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue value,
  ) {
    final number = parseAmount(value.text.replaceAll('.', '')).round();
    final text = number == 0 ? '' : _group('$number');
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// How many bank messages are waiting for confirmation.
Future<int> pendingSmsCount() async {
  try {
    if (!(await _channel.invokeMethod<bool>('granted') ?? false)) return 0;
    final raw = await AppStorage.read('sms_v1');
    if (raw == null) return 0;
    final saved = jsonDecode(raw) as Map<String, dynamic>;
    final senders = {...(saved['senders'] as List? ?? [])};
    final rejected = {...(saved['rejected'] as List? ?? [])};
    final since = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    final inbox =
        await _channel.invokeListMethod<Map>('inbox', {'since': since}) ?? [];
    final imported = {for (final t in await MoneyStore().load()) t.id};
    return inbox.where((m) {
      final body = m['body'] as String? ?? '';
      final key = 'sms_${m['sender']}_${m['date']}_${body.length}';
      return senders.contains(m['sender']) &&
          !rejected.contains(key) &&
          !imported.contains(key) &&
          parseBankSms(body) != null;
    }).length;
  } catch (_) {
    return 0;
  }
}

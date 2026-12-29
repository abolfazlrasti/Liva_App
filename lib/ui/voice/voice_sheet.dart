import '../../data/storage/app_storage.dart';
import '../../routes/ios_sheet.dart';
import '../daily/add_page.dart';
import '../dashboard/dashboard_data.dart' show dashboardRefresh;
import '../deadline/deadline_sheet.dart';
import '../money/money_sheets.dart' show showAddTransaction;
import '../shopping/shopping_sheet.dart';
import 'package:flutter/services.dart';
import '../../core/calendar/liva_calendar.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/theme/palette.dart';
import '../../core/voice/voice_controller.dart';
import '../../core/voice/voice_parser.dart';
import '../../data/stores/money_store.dart';
import '../../data/stores/shopping_store.dart';
import '../../widgets/pickers.dart';
import '../../widgets/sheet_frame.dart';
import '../money/money_widgets.dart' show Cat, categories;
import '../shopping/shopping_view.dart' show formatQuantity;

String voiceKindName(VoiceKind k) => switch (k) {
  VoiceKind.activity => voiceText('فعالیت', 'Activity'),
  VoiceKind.shopping => voiceText('خرید', 'Shopping'),
  VoiceKind.deadline => voiceText('موعد', 'Deadline'),
  VoiceKind.expense => voiceText('هزینه', 'Expense'),
  VoiceKind.income => voiceText('درآمد', 'Income'),
};

String voiceTime(int m) =>
    numText('${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}');

/// Opens the same add sheet its page uses. Saving there stores the item at
/// once and removes the card. Tasks of a collection use the small editor, so
/// they stay together.
void openVoiceDraft(BuildContext context, VoiceController c, VoiceDraft d) {
  final i = d.item;
  void done() => c.remove(d);
  switch (i.kind) {
    case VoiceKind.activity when i.group == null:
      showIosSheet<void>(
        context,
        AddPage(date: d.date, voice: d, onSaved: done),
      );
    case VoiceKind.deadline:
      showIosSheet<void>(context, DeadlineSheet(voice: d, onSaved: done));
    case VoiceKind.shopping:
      showIosSheet<void>(context, ShoppingSheet(voice: d, onSaved: done));
    case VoiceKind.expense || VoiceKind.income:
      final g = d.date.toDateTime();
      showAddTransaction(
        context,
        edit: Tx(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          kind: i.kind == VoiceKind.income ? Kind.income : Kind.expense,
          category: i.category,
          title: i.title,
          amount: (i.amount ?? 0).toDouble(),
          date: DateTime(g.year, g.month, g.day, 12),
        ),
        onSave: (tx) async {
          final money = MoneyStore();
          await money.save([...await money.load(), tx]);
          AppStorage.revision.value++;
          dashboardRefresh.value++;
          done();
        },
      );
    default:
      showIosSheet<void>(context, VoiceEditSheet(draft: d, controller: c));
  }
}

/// Full editor of one card.
class VoiceEditSheet extends StatefulWidget {
  const VoiceEditSheet({
    super.key,
    required this.draft,
    required this.controller,
  });

  final VoiceDraft draft;
  final VoiceController controller;

  @override
  State<VoiceEditSheet> createState() => _VoiceEditSheetState();
}

class _VoiceEditSheetState extends State<VoiceEditSheet> {
  VoiceItem get i => widget.draft.item;

  late final _title = TextEditingController(text: i.title);
  late final _amount = TextEditingController(text: i.amount?.toString() ?? '');

  // Work on copies; the card changes only on ✓.
  late VoiceKind _kind = i.kind;
  late String _category = i.category;
  late String _unit = i.unit;
  late double _quantity = i.quantity;
  late int? _minutes = i.minutes;
  late var _date = widget.draft.date;

  bool get _money => _kind == VoiceKind.expense || _kind == VoiceKind.income;
  bool get _valid => _money
      ? (int.tryParse(_amount.text) ?? 0) > 0
      : _title.text.trim().isNotEmpty;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    if (!_valid) return;
    i
      ..kind = _kind
      ..title = _title.text.trim()
      ..amount = int.tryParse(_amount.text)
      ..category = _category
      ..unit = _unit
      ..quantity = _quantity
      ..minutes = _minutes;
    widget.draft.date = _date;
    widget.controller.changed();
    Navigator.pop(context);
  }

  Future<void> _pickDate({bool time = false}) async {
    final m = _minutes;
    final result = await showDateTimeSheet(
      context,
      date: _date,
      time: m == null ? null : TimeOfDay(hour: m ~/ 60, minute: m % 60),
      today: Jalali.now(),
      startAtTime: time,
    );
    if (result == null || !mounted) return;
    setState(() {
      _date = result.date;
      if (result.setTime) {
        _minutes = result.time!.hour * 60 + result.time!.minute;
      }
    });
  }

  List<Cat> get _categories =>
      categories[_kind == VoiceKind.income ? Kind.income : Kind.expense]!;

  Cat get _cat => _categories.firstWhere(
    (c) => c.key == _category,
    orElse: () => _categories.last,
  );

  Future<void> _pickCategory() async {
    final picked = await showGlassOptions<Cat>(
      context: context,
      title: voiceText('دسته‌بندی', 'Category'),
      values: _categories,
      selected: _cat,
      label: (c) => c.label,
    );
    if (picked != null && mounted) setState(() => _category = picked.key);
  }

  Future<void> _pickUnit() async {
    final picked = await showGlassOptions<ShopUnit>(
      context: context,
      title: tr('unit'),
      values: ShopUnit.values,
      selected: ShopUnit.values.byName(_unit),
      label: (u) => tr(u.labelKey),
    );
    if (picked != null && mounted) setState(() => _unit = picked.name);
  }

  void _nudge(int direction) {
    final next = _quantity + direction * ShopUnit.values.byName(_unit).step;
    if (next > 0) {
      setState(() => _quantity = double.parse(next.toStringAsFixed(2)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final timed = _kind == VoiceKind.activity || _kind == VoiceKind.deadline;
    return SheetFrame(
      title: voiceText('ویرایش', 'Edit'),
      onSave: _save,
      saveEnabled: _valid,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in VoiceKind.values)
                ChoiceChip(
                  label: Text(voiceKindName(k)),
                  selected: k == _kind,
                  showCheckmark: false,
                  selectedColor: P.accent,
                  backgroundColor: P.field,
                  side: BorderSide.none,
                  shape: const StadiumBorder(),
                  labelStyle: TextStyle(
                    color: k == _kind ? P.onAccent : P.text,
                  ),
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            onChanged: (_) => setState(() {}),
            cursorColor: P.text,
            style: TextStyle(color: P.text, fontSize: 17),
            decoration: formInput(voiceText('عنوان', 'Title')),
          ),
          if (_money || _kind == VoiceKind.deadline) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              cursorColor: P.text,
              style: TextStyle(color: P.text, fontSize: 20),
              decoration: formInput(
                voiceText('مبلغ', 'Amount'),
                suffix: voiceText('تومان', 'Toman'),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_kind != VoiceKind.shopping)
            FormRow(
              label: voiceText('تاریخ', 'Date'),
              value: numText('${_date.year}/${_date.month}/${_date.day}'),
              onTap: _pickDate,
              last: !timed && !_money,
            ),
          if (timed)
            FormRow(
              label: voiceText('ساعت', 'Time'),
              value: _minutes == null
                  ? voiceText('تنظیم نشده', 'Not set')
                  : voiceTime(_minutes!),
              onTap: () => _pickDate(time: true),
              first: false,
            ),
          if (_money)
            FormRow(
              label: voiceText('دسته‌بندی', 'Category'),
              value: _cat.label,
              onTap: _pickCategory,
              first: false,
            ),
          if (_kind == VoiceKind.shopping) ...[
            FormRow(
              label: tr('unit'),
              value: tr(ShopUnit.values.byName(_unit).labelKey),
              onTap: _pickUnit,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.filledTonal(
                  onPressed: () => _nudge(-1),
                  icon: const Icon(Icons.remove_rounded),
                ),
                Text(
                  formatQuantity(_quantity),
                  style: TextStyle(color: P.text, fontSize: 26),
                ),
                IconButton.filledTonal(
                  onPressed: () => _nudge(1),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

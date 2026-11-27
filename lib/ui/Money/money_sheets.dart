import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../Routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/stores/money_store.dart';
import '../../widgets/sheet_frame.dart';
import 'money_widgets.dart';

/// New / edit transaction. Opens like every other form (iOS style sheet).
/// If [edit] is given the form is filled with its values.
Future<void> showAddTransaction(
  BuildContext context, {
  Kind initial = Kind.expense,
  Tx? edit,
  required ValueChanged<Tx> onSave,
}) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showIosSheet<void>(
    context,
    _AddSheet(initial: initial, edit: edit, onSave: onSave),
  );
}

class _AddSheet extends StatefulWidget {
  final Kind initial;
  final Tx? edit;
  final ValueChanged<Tx> onSave;

  const _AddSheet({
    required this.initial,
    required this.edit,
    required this.onSave,
  });

  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  static const _kinds = [Kind.expense, Kind.income, Kind.saving];

  late final TextEditingController _amount = TextEditingController(
    text: widget.edit == null
        ? ''
        : (widget.edit!.amount == widget.edit!.amount.roundToDouble()
              ? widget.edit!.amount.round().toString()
              : widget.edit!.amount.toString()),
  );
  late final TextEditingController _title = TextEditingController(
    text: widget.edit?.title ?? '',
  );
  late Kind _kind = widget.edit?.kind ?? widget.initial;
  late String _category = widget.edit == null
      ? categories[_kind]!.first.key
      : catOf(_kind, widget.edit!.category).key;
  String? _error;

  bool get _editing => widget.edit != null;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = parseAmount(_amount.text);
    if (amount == null || amount <= 0) {
      HapticFeedback.mediumImpact();
      setState(() => _error = tr('valid_amount'));
      return;
    }
    widget.onSave(
      Tx(
        id: widget.edit?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        kind: _kind,
        category: _category,
        title: _title.text.trim(),
        amount: amount,
        date: widget.edit?.date ?? DateTime.now(),
      ),
    );
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final amount = parseAmount(_amount.text) ?? 0;

    return SheetFrame(
      title: _editing ? tr('edit_transaction') : tr('new_transaction'),
      onSave: _submit,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segmented(
            idle: P.field,
            labels: [for (final k in _kinds) k.label],
            dots: [for (final k in _kinds) k.color],
            index: _kinds.indexOf(_kind),
            onChanged: (i) {
              HapticFeedback.selectionClick();
              setState(() {
                _kind = _kinds[i];
                _category = categories[_kind]!.first.key;
              });
            },
          ),
          const SizedBox(height: 22),
          TextField(
            controller: _amount,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            cursorColor: P.text,
            style: t(34, w: FontWeight.w700),
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              hintText: numText(0),
              hintStyle: t(34, w: FontWeight.w700, color: P.textDim),
            ),
          ),
          Text(
            amount > 0 ? toman(amount) : tr('amount_in_toman'),
            textAlign: TextAlign.center,
            style: t(12, color: C.muted),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: t(12, color: P.red),
              ),
            ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final c in categories[_kind]!) _chip(c)],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _title,
            cursorColor: P.text,
            style: t(15),
            textInputAction: TextInputAction.done,
            decoration: formInput(tr('tx_title_hint')),
          ),
        ],
      ),
    );
  }

  Widget _chip(Cat c) {
    final selected = c.key == _category;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() => _category = c.key);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? P.text : P.field,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(c.icon, size: 16, color: selected ? P.onAccent : C.muted),
            const SizedBox(width: 6),
            Text(
              c.label,
              style: t(
                12.5,
                w: FontWeight.w500,
                color: selected ? P.onAccent : C.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

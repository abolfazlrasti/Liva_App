import '../../core/settings/fx.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/stores/money_store.dart';
import '../../widgets/sheet_frame.dart';
import 'money_widgets.dart';
import '../../widgets/liva_icons.dart';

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
  bool _catOpen = false;
  bool _typing = false; // true: title keyboard, false: numpad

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
        link: widget.edit?.link,
        bank: widget.edit?.bank,
      ),
    );
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final amount = parseAmount(_amount.text) ?? 0;
    final tint = _kind.color;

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
                _catOpen = false;
              });
            },
          ),
          const SizedBox(height: 16),

          // The amount sits on its own tinted panel (colour follows the type:
          // expense / income / saving) so it stands out from the background.
          AnimatedContainer(
            duration: Fx.d(200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: P.light ? 0.12 : 0.14),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: tint.withValues(alpha: 0.28)),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _amount,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() => _error = null),
                  cursorColor: P.text,
                  style: t(34, w: FontWeight.w700),
                  onTap: () {
                    if (_typing) {
                      HapticFeedback.selectionClick();
                      setState(() => _typing = false);
                    }
                  },
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    hintText: numText(0),
                    hintStyle: t(34, w: FontWeight.w700, color: P.textDim),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _error ??
                      (amount > 0 ? toman(amount) : tr('amount_in_toman')),
                  textAlign: TextAlign.center,
                  style: t(12, color: _error == null ? C.muted : P.red),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _categoryBox(),
          const SizedBox(height: 12),

          TextField(
            controller: _title,
            cursorColor: P.text,
            style: t(15),
            textInputAction: TextInputAction.done,
            onTap: () => setState(() => _typing = true),
            decoration: formInput(tr('tx_title_hint')),
          ),
        ],
      ),
    );
  }

  Widget _categoryBox() {
    final current = catOf(_kind, _category);

    return Container(
      decoration: BoxDecoration(
        color: P.field,
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              FocusManager.instance.primaryFocus?.unfocus();
              setState(() {
                _catOpen = !_catOpen;
                _typing = false;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  LivaIconView(current.icon, size: 19, color: _kind.color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _catOpen ? tr('tx_category_pick') : current.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t(15, w: FontWeight.w500),
                    ),
                  ),
                  if (!_catOpen)
                    Text(tr('category'), style: t(12.5, color: C.muted)),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _catOpen ? 0.5 : 0,
                    duration: Fx.d(200),
                    child: LivaIconView(
                      LivaIcons.chevronDown,
                      size: 22,
                      color: C.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: Fx.d(220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _catOpen
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [for (final c in categories[_kind]!) _chip(c)],
                    ),
                  )
                : const SizedBox(width: double.infinity),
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
        setState(() {
          _category = c.key;
          _catOpen = false;
        });
      },
      child: AnimatedContainer(
        duration: Fx.d(150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? P.text : P.fieldSel,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LivaIconView(
              c.icon,
              size: 16,
              color: selected ? P.onAccent : C.muted,
            ),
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

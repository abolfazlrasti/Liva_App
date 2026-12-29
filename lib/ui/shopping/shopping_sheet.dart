import '../../core/voice/voice_controller.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../routes/ios_sheet.dart';
import '../../core/l10n/strings.dart';
import '../../core/theme/palette.dart';
import '../../data/stores/shopping_store.dart';
import '../../widgets/sheet_frame.dart';
import 'shopping_view.dart' show formatQuantity;
import '../../widgets/liva_icons.dart';

/// Add / edit a shopping item: name, quantity (− / +) and unit.
/// Same frame and opening animation as every other form.
class ShoppingSheet extends StatefulWidget {
  final ShoppingItem? item;

  /// Filled from a voice card; [onSaved] removes that card.
  final VoiceDraft? voice;
  final VoidCallback? onSaved;

  const ShoppingSheet({super.key, this.item, this.voice, this.onSaved});

  static Future<void> open(BuildContext context, {ShoppingItem? item}) {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    return showIosSheet<void>(context, ShoppingSheet(item: item));
  }

  @override
  State<ShoppingSheet> createState() => _ShoppingSheetState();
}

class _ShoppingSheetState extends State<ShoppingSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.item?.name ?? '',
  );
  late double _quantity = widget.item?.quantity ?? 1;
  late ShopUnit _unit = widget.item?.unit ?? ShopUnit.piece;

  bool get _editing => widget.item != null;
  bool get _valid => _name.text.trim().isNotEmpty;

  static double _defaultFor(ShopUnit unit) => unit == ShopUnit.gram ? 500 : 1;

  @override
  void initState() {
    super.initState();
    final v = widget.voice;
    if (v != null) {
      _name.text = v.item.title;
      _quantity = v.item.quantity;
      _unit = ShopUnit.values.byName(v.item.unit);
    }
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _nudge(int direction) {
    final next = _quantity + direction * _unit.step;
    if (next < _unit.step - 1e-9) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _quantity = double.parse(next.toStringAsFixed(2)));
  }

  void _pickUnit(ShopUnit unit) {
    if (unit == _unit) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _unit = unit;
      if (!_editing) _quantity = _defaultFor(unit);
    });
  }

  void _save() {
    if (!_valid) return;
    final store = ShoppingStore.instance;
    final item = widget.item;
    if (item == null) {
      store.add(name: _name.text, quantity: _quantity, unit: _unit);
    } else {
      store.update(item, name: _name.text, quantity: _quantity, unit: _unit);
    }
    widget.onSaved?.call();
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SheetFrame(
      title: _editing ? tr('edit_item') : tr('add_item'),
      onSave: _save,
      saveEnabled: _valid,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            cursorColor: P.text,
            style: TextStyle(color: P.text, fontSize: 17),
            decoration: formInput(tr('item_name')),
          ),
          const SizedBox(height: 22),
          _Label(tr('quantity')),
          const SizedBox(height: 8),
          Row(
            children: [
              _RoundButton(icon: LivaIcons.minus, onTap: () => _nudge(-1)),
              Expanded(
                child: Center(
                  child: Text(
                    '${formatQuantity(_quantity)} ${tr(_unit.labelKey)}',
                    style: TextStyle(
                      color: P.text,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              _RoundButton(icon: LivaIcons.add, onTap: () => _nudge(1)),
            ],
          ),
          const SizedBox(height: 22),
          _Label(tr('unit')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final u in ShopUnit.values)
                _UnitChip(
                  label: tr(u.labelKey),
                  selected: u == _unit,
                  onTap: () => _pickUnit(u),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;

  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      text,
      style: TextStyle(
        color: P.textSec,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _RoundButton extends StatelessWidget {
  final LivaIcon icon;
  final VoidCallback onTap;

  const _RoundButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: P.field,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 52,
          height: 52,
          child: LivaIconView(icon, color: P.text, size: 26),
        ),
      ),
    );
  }
}

class _UnitChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _UnitChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? P.accent : P.field,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? P.onAccent : P.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

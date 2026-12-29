import '../../core/settings/fx.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/strings.dart';
import '../../core/navigation/page_actions.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';
import '../../core/utils/layout.dart';
import '../../data/stores/shopping_store.dart';
import '../../widgets/blur_header.dart';
import '../../widgets/collapsible_header.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/app_motion.dart';
import '../../widgets/swipe_tile.dart';
import '../../widgets/undo_snackbar.dart';
import 'shopping_sheet.dart';
import '../../widgets/liva_icons.dart';

/// "5" / "1.5" / "۱٫۵" depending on the quantity and the language.
String formatQuantity(double q) {
  var s = q == q.roundToDouble()
      ? q.round().toString()
      : q.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  if (AppSettings.instance.isFa) s = s.replaceAll('.', '٫');
  return numText(s);
}

class ShoppingView extends StatefulWidget {
  static const String routeName = '/Shopping';

  const ShoppingView({super.key});

  @override
  State<ShoppingView> createState() => _ShoppingViewState();
}

class _ShoppingViewState extends State<ShoppingView> {
  final ShoppingStore _store = ShoppingStore.instance;

  bool _showBought = true;
  double _headerHeight = 96;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    PageActions.register(ShoppingView.routeName, _openAdd);
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    PageActions.unregister(ShoppingView.routeName, _openAdd);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  void _openAdd() => ShoppingSheet.open(context);

  void _remove(ShoppingItem item) {
    HapticFeedback.mediumImpact();
    _store.remove(item);

    showUndoSnack(
      context,
      message: tr('item_removed'),
      onUndo: () => _store.restore(item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    final media = MediaQuery.of(context);
    final compact = media.size.width < 360;
    final hp = compact ? 14.0 : 20.0;

    final items = _store.items;
    final toBuy = items.where((i) => !i.bought).toList();
    final bought = items.where((i) => i.bought).toList();

    return Scaffold(
      backgroundColor: P.bg,
      body: HeaderCollapse(
        child: Directionality(
          textDirection: settings.direction,
          child: Stack(
            children: [
              Positioned.fill(
                child: items.isEmpty
                    ? Padding(
                        padding: EdgeInsets.only(
                          top: _headerHeight,
                          bottom: kNavBarSpace + media.viewPadding.bottom,
                        ),
                        child: EmptyState(
                          icon: LivaIcons.receipt,
                          title: tr('shopping_empty_title'),
                          subtitle: tr('shopping_empty_sub'),
                          actionLabel: tr('add_item'),
                          onAction: _openAdd,
                        ),
                      )
                    : Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: ListView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              hp,
                              _headerHeight + kHeaderGap,
                              hp,
                              kNavBarSpace + media.viewPadding.bottom + 18,
                            ),
                            children: [
                              if (toBuy.isEmpty)
                                _AllBought(text: tr('all_bought'))
                              else
                                _Group(
                                  children: [
                                    for (final item in toBuy)
                                      _ItemTile(
                                        key: ValueKey(item.id),
                                        item: item,
                                        compact: compact,
                                        onToggle: () {
                                          HapticFeedback.selectionClick();
                                          _store.toggle(item);
                                        },
                                        onEdit: () => ShoppingSheet.open(
                                          context,
                                          item: item,
                                        ),
                                        onNudge: (d) {
                                          HapticFeedback.selectionClick();
                                          _store.nudge(item, d);
                                        },
                                        onDelete: () => _remove(item),
                                      ),
                                  ],
                                ),
                              if (bought.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                _BoughtHeader(
                                  count: bought.length,
                                  expanded: _showBought,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _showBought = !_showBought);
                                  },
                                ),
                                AnimatedSize(
                                  duration: Fx.d(220),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: _showBought
                                      ? Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: _Group(
                                            children: [
                                              for (final item in bought)
                                                _ItemTile(
                                                  key: ValueKey(item.id),
                                                  item: item,
                                                  compact: compact,
                                                  onToggle: () {
                                                    HapticFeedback.selectionClick();
                                                    _store.toggle(item);
                                                  },
                                                  onEdit: () =>
                                                      ShoppingSheet.open(
                                                        context,
                                                        item: item,
                                                      ),
                                                  onNudge: (_) {},
                                                  onDelete: () => _remove(item),
                                                ),
                                            ],
                                          ),
                                        )
                                      : const SizedBox(width: double.infinity),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: CollapsibleHeader(
                  child: MeasureSize(
                    onChange: (size) {
                      if (!mounted) return;
                      if ((size.height - _headerHeight).abs() > 0.5) {
                        setState(() => _headerHeight = size.height);
                      }
                    },
                    child: BlurHeader(
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(hp, 12, hp, 14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr('shopping'),
                                      style: TextStyle(
                                        fontSize: 28,
                                        fontWeight: FontWeight.w700,
                                        color: P.text,
                                        letterSpacing: -0.6,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      items.isEmpty
                                          ? ''
                                          : toBuy.isEmpty
                                          ? tr('all_bought')
                                          : trp('items_left', {
                                              'n': toBuy.length,
                                            }),
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: P.textSec,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (bought.isNotEmpty)
                                IconButton(
                                  tooltip: tr('shopping_clear_bought'),
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    _store.clearBought();
                                  },
                                  style: IconButton.styleFrom(
                                    backgroundColor: P.surface,
                                    foregroundColor: P.text,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                  ),
                                  icon: const LivaIconView(
                                    LivaIcons.broom,
                                    size: 21,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final List<Widget> children;

  const _Group({required this.children});

  @override
  Widget build(BuildContext context) => GroupedColumn(children: children);
}

class _AllBought extends StatelessWidget {
  final String text;

  const _AllBought({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Column(
        children: [
          LivaIconView(LivaIcons.checkCircle, size: 34, color: P.textSec),
          const SizedBox(height: 10),
          Text(text, style: TextStyle(color: P.textSec, fontSize: 14)),
        ],
      ),
    );
  }
}

class _BoughtHeader extends StatelessWidget {
  final int count;
  final bool expanded;
  final VoidCallback onTap;

  const _BoughtHeader({
    required this.count,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Text(
              '${tr('bought')} · ${numText(count)}',
              style: TextStyle(
                color: P.textSec,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            AnimatedRotation(
              turns: expanded ? 0.5 : 0,
              duration: Fx.d(200),
              child: LivaIconView(
                LivaIcons.chevronDown,
                color: P.textSec,
                size: 22,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  final ShoppingItem item;
  final bool compact;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final ValueChanged<int> onNudge;
  final VoidCallback onDelete;

  const _ItemTile({
    super.key,
    required this.item,
    required this.compact,
    required this.onToggle,
    required this.onEdit,
    required this.onNudge,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final bought = item.bought;
    final unit = tr(item.unit.labelKey);
    final qty = formatQuantity(item.quantity);

    return SwipeTile(
      id: item.id,
      radius: 0,
      animateRemoval: true,
      done: bought,
      onDelete: onDelete,
      onToggle: onToggle,
      child: Material(
        color: P.surface,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              compact ? 12 : 16,
              10,
              compact ? 10 : 14,
              10,
            ),
            child: Row(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onToggle,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: AnimatedContainer(
                      duration: Fx.d(180),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: bought ? P.accent : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: bought ? P.accent : P.textDim,
                          width: 2,
                        ),
                      ),
                      child: popCheck(
                        bought,
                        LivaIconView(
                          LivaIcons.check,
                          size: 18,
                          color: P.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 15 : 16,
                      fontWeight: FontWeight.w600,
                      color: bought ? P.textDim : P.text,
                      decoration: bought ? TextDecoration.lineThrough : null,
                      decorationColor: P.textDim,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (bought)
                  Text(
                    '$qty $unit',
                    style: TextStyle(color: P.textDim, fontSize: 13.5),
                  )
                else
                  _QuantityPill(
                    text: '$qty $unit',
                    canDecrease:
                        item.quantity - item.unit.step >= item.unit.step - 1e-9,
                    compact: compact,
                    onNudge: onNudge,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuantityPill extends StatelessWidget {
  final String text;
  final bool canDecrease;
  final bool compact;
  final ValueChanged<int> onNudge;

  const _QuantityPill({
    required this.text,
    required this.canDecrease,
    required this.compact,
    required this.onNudge,
  });

  Widget _button(LivaIcon icon, bool enabled, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: SizedBox(
        width: compact ? 32 : 36,
        height: 36,
        child: LivaIconView(
          icon,
          size: 19,
          color: enabled ? P.text : P.textDim,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: P.field,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(LivaIcons.minus, canDecrease, () => onNudge(-1)),
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: compact ? 44 : 54),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: P.text,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _button(LivaIcons.add, true, () => onNudge(1)),
        ],
      ),
    );
  }
}

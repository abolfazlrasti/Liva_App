import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../storage/app_storage.dart';

enum ShopUnit {
  piece('unit_piece', 1),
  kg('unit_kg', 0.5),
  gram('unit_g', 100),
  liter('unit_l', 0.5),
  pack('unit_pack', 1);

  /// Translation key (see core/l10n/strings.dart).
  final String labelKey;

  /// How much one "+" / "−" tap changes the quantity.
  final double step;

  const ShopUnit(this.labelKey, this.step);
}

T _enumAt<T>(List<T> values, Object? index, T fallback) {
  if (index is int && index >= 0 && index < values.length) return values[index];
  return fallback;
}

class ShoppingItem {
  final String id;
  String name;
  double quantity;
  ShopUnit unit;
  bool bought;

  ShoppingItem({
    required this.id,
    required this.name,
    this.quantity = 1,
    this.unit = ShopUnit.piece,
    this.bought = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'qty': quantity,
    'unit': unit.index,
    'bought': bought,
  };

  factory ShoppingItem.fromJson(Map<String, dynamic> j) {
    final name = j['name'];
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('Invalid shopping item');
    }
    final qty = j['qty'];
    final id = j['id'];
    return ShoppingItem(
      id: id is String && id.isNotEmpty
          ? id
          : DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim(),
      quantity: qty is num && qty > 0 ? qty.toDouble() : 1,
      unit: _enumAt(ShopUnit.values, j['unit'], ShopUnit.piece),
      bought: j['bought'] is bool ? j['bought'] as bool : false,
    );
  }
}

class ShoppingStore extends ChangeNotifier {
  ShoppingStore._();
  static final ShoppingStore instance = ShoppingStore._();

  static const String _key = 'shopping_v1';

  final List<ShoppingItem> _items = [];
  Future<void> _saveQueue = Future<void>.value();
  int _counter = 0;

  List<ShoppingItem> get items => List.unmodifiable(_items);
  int get pendingCount => _items.where((i) => !i.bought).length;

  Future<void> load() async {
    try {
      final raw = await AppStorage.read(_key);
      final restored = <ShoppingItem>[];
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final value in decoded) {
            if (value is! Map) continue;
            try {
              restored.add(
                ShoppingItem.fromJson(Map<String, dynamic>.from(value)),
              );
            } catch (error) {
              debugPrint('ShoppingStore: skipped invalid item: $error');
            }
          }
        }
      }
      _items
        ..clear()
        ..addAll(restored);
    } catch (error) {
      debugPrint('ShoppingStore.load failed: $error');
    } finally {
      notifyListeners();
    }
  }

  void _changed() {
    notifyListeners();
    final encoded = jsonEncode(_items.map((i) => i.toJson()).toList());
    _saveQueue = _saveQueue
        .then((_) => AppStorage.write(_key, encoded))
        .catchError((Object error) {
          debugPrint('ShoppingStore.save failed: $error');
        });
  }

  Future<void> waitForPendingWrites() => _saveQueue;

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';

  void add({
    required String name,
    required double quantity,
    required ShopUnit unit,
  }) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    _items.insert(
      0,
      ShoppingItem(id: _newId(), name: clean, quantity: quantity, unit: unit),
    );
    _changed();
  }

  void update(
    ShoppingItem item, {
    required String name,
    required double quantity,
    required ShopUnit unit,
  }) {
    final clean = name.trim();
    if (clean.isEmpty) return;
    item
      ..name = clean
      ..quantity = quantity
      ..unit = unit;
    _changed();
  }

  void toggle(ShoppingItem item) {
    item.bought = !item.bought;
    _changed();
  }

  /// Changes the quantity by one step (minimum one step).
  void nudge(ShoppingItem item, int direction) {
    final next = item.quantity + direction * item.unit.step;
    if (next < item.unit.step - 1e-9) return;
    item.quantity = double.parse(next.toStringAsFixed(2));
    _changed();
  }

  void remove(ShoppingItem item) {
    _items.removeWhere((i) => i.id == item.id);
    _changed();
  }

  /// Puts a removed item back (undo).
  void restore(ShoppingItem item) {
    if (_items.any((i) => i.id == item.id)) return;
    _items.insert(0, item);
    _changed();
  }

  void clearBought() {
    _items.removeWhere((i) => i.bought);
    _changed();
  }
}

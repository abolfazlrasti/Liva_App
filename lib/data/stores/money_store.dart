import 'dart:convert';

import '../../core/calendar/liva_calendar.dart';

import '../storage/app_storage.dart';
import 'debt_store.dart';

enum Kind { income, expense, saving }

/// ───────────── مدل تراکنش ─────────────
class Tx {
  final String id, category, title;
  final Kind kind;
  final double amount;
  final DateTime date;

  /// Id of the loan or debt this payment belongs to.
  final String? link;

  /// Bank the money moved through, read from the SMS or typed.
  final String? bank;

  const Tx({
    required this.id,
    required this.kind,
    required this.category,
    required this.title,
    required this.amount,
    required this.date,
    this.link,
    this.bank,
  });

  Jalali get jalali => Jalali.fromDateTime(date);

  // کلیدها با نسخهٔ قبلی یکسان است تا داده‌های قدیمی از بین نرود.
  Map<String, dynamic> toJson() => {
    'id': id,
    'k': kind.index,
    'c': category,
    't': title,
    'a': amount,
    'd': date.millisecondsSinceEpoch,
    if (link != null) 'l': link,
    if (bank != null) 'b': bank,
  };

  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
    id: j['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
    kind: Kind.values[(j['k'] as num?)?.toInt() ?? 1],
    category: j['c']?.toString() ?? 'Other',
    title: j['t']?.toString() ?? '',
    link: j['l'] as String?,
    bank: j['b'] as String?,
    amount: (j['a'] as num?)?.toDouble() ?? 0,
    date: DateTime.fromMillisecondsSinceEpoch(
      (j['d'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
    ),
  );
}

/// ───────────── ذخیره‌سازی ─────────────
class MoneyStore {
  static const _key = 'wallet_v2';
  Map<String, dynamic> _raw = {};

  Future<List<Tx>> load() async {
    try {
      final raw = await AppStorage.read(_key);
      if (raw == null) return [];
      _raw = jsonDecode(raw) as Map<String, dynamic>;
      return (_raw['tx'] as List? ?? [])
          .map((e) => Tx.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // Always merge into what is on disk, so transactions and debts written by
  // different screens never overwrite each other.
  Future<void> _write(String field, Object value) async {
    final raw = await AppStorage.read(_key);
    if (raw != null) _raw = jsonDecode(raw) as Map<String, dynamic>;
    _raw[field] = value; // old goals and loans stay untouched
    await AppStorage.write(_key, jsonEncode(_raw));
  }

  Future<void> save(List<Tx> list) async {
    await _write('tx', list.map((e) => e.toJson()).toList());
    await DebtStore.sync(); // deleting or editing a payment moves the due date
  }

  Future<List<Map<String, dynamic>>> loadDebts() => loadMaps('debts');

  Future<void> saveDebts(List<Map<String, dynamic>> list) =>
      _write('debts', list);

  /// Savings goals and investments ('goals' is the old format, left alone).
  Future<void> savePlans(List<Map<String, dynamic>> list) =>
      _write('plans', list);

  Future<List<Map<String, dynamic>>> loadMaps(String field) async {
    final raw = await AppStorage.read(_key);
    if (raw == null) return [];
    final list =
        (jsonDecode(raw) as Map<String, dynamic>)[field] as List? ?? [];
    return [for (final e in list) Map<String, dynamic>.from(e as Map)];
  }
}

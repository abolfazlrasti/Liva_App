import 'dart:convert';

import '../../core/calendar/liva_calendar.dart';

import '../storage/app_storage.dart';

enum Kind { income, expense, saving }

/// ───────────── مدل تراکنش ─────────────
class Tx {
  final String id, category, title;
  final Kind kind;
  final double amount;
  final DateTime date;

  const Tx({
    required this.id,
    required this.kind,
    required this.category,
    required this.title,
    required this.amount,
    required this.date,
  });

  Jalali get jalali => Jalali.fromDateTime(date);

  // کلیدها با نسخهٔ قبلی یکسان است تا داده‌های قدیمی از بین نرود.
  Map<String, dynamic> toJson() =>
      {'id': id, 'k': kind.index, 'c': category, 't': title, 'a': amount, 'd': date.millisecondsSinceEpoch};

  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
        id: j['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString(),
        kind: Kind.values[(j['k'] as num?)?.toInt() ?? 1],
        category: j['c']?.toString() ?? 'Other',
        title: j['t']?.toString() ?? '',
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

  Future<void> save(List<Tx> list) async {
    _raw['tx'] = list.map((e) => e.toJson()).toList(); // goals و loans قبلی دست‌نخورده می‌مانند
    await AppStorage.write(_key, jsonEncode(_raw));
  }
}

import 'dart:convert';
import 'dart:io';

import '../storage/app_storage.dart';
import 'money_store.dart';

/// A priced asset. [source] is a TGJU symbol (rial) or a Nobitex coin.
class Asset {
  const Asset(
    this.key,
    this.fa,
    this.unit,
    this.source,
    this.words, {
    this.crypto = false,
  });
  final String key, fa, unit, source;
  final List<String> words;
  final bool crypto;
}

const assets = <Asset>[
  Asset('coin', 'سکه امامی', 'عدد', 'sekee', ['سکه']),
  Asset('gold', 'طلای ۱۸ عیار', 'گرم', 'geram18', ['طلا', 'gold']),
  Asset('usd', 'دلار', 'دلار', 'price_dollar_rl', ['دلار', 'dollar', 'usd']),
  Asset('eur', 'یورو', 'یورو', 'price_eur', ['یورو', 'euro', 'eur']),
  Asset('usdt', 'تتر', 'USDT', 'usdt', ['تتر', 'usdt', 'tether'], crypto: true),
  Asset('btc', 'بیت‌کوین', 'BTC', 'btc', [
    'بیت',
    'btc',
    'bitcoin',
  ], crypto: true),
  Asset('eth', 'اتریوم', 'ETH', 'eth', ['اتریوم', 'eth'], crypto: true),
  Asset('ton', 'تون', 'TON', 'ton', ['تون کوین', 'toncoin'], crypto: true),
  Asset('trx', 'ترون', 'TRX', 'trx', ['ترون', 'trx'], crypto: true),
  Asset('doge', 'دوج‌کوین', 'DOGE', 'doge', ['دوج', 'doge'], crypto: true),
];

Asset? assetByKey(Object? key) {
  for (final a in assets) {
    if (a.key == key) return a;
  }
  return null;
}

/// «خرید طلا» becomes gold, and so on.
Asset? detectAsset(String name) {
  final text = name.toLowerCase();
  for (final a in assets) {
    if (a.words.any(text.contains)) return a;
  }
  return null;
}

/// Optional online prices. Everything works without them: the last known value
/// stays. No server of our own and no API key.
abstract final class Market {
  static const _key = 'market_v1';
  static const _mirrors = [
    'https://call1.tgju.org/ajax.json',
    'https://call3.tgju.org/ajax.json',
    'https://call4.tgju.org/ajax.json',
  ];
  static DateTime? _last;
  static const _base = 'https://nerkhara.com/api/v1';
  static const ids = {
    'coin': 'coin-emami',
    'gold': 'gold-18k',
    'usd': 'usd',
    'eur': 'eur',
    'usdt': 'usdt',
    'btc': 'btc',
    'eth': 'eth',
    'ton': 'ton',
    'trx': 'trx',
    'doge': 'doge',
  };

  /// Today's price of one unit in toman, or null when offline.
  static Future<int?> quote(Asset a) async {
    final item =
        (await _get('$_base/latest/${ids[a.key]}.json'))?['item'] as Map?;
    if (item == null) return null;
    return ((item['unit'] == 'IRT' ? item['price'] : item['price_irt']) as num?)
        ?.round();
  }

  /// One (day, price) point per day, oldest first. Crypto history is in USDT.
  static Future<List<(DateTime, double)>> history(Asset a) async {
    List<dynamic>? rows(Object? node) {
      if (node is List) return node;
      if (node is Map) {
        for (final v in node.values) {
          final found = rows(v);
          if (found != null && found.length > 1) return found;
        }
      }
      return null;
    }

    final out = <(DateTime, double)>[];
    for (final r
        in rows(await _get('$_base/history/${ids[a.key]}.json')) ?? const []) {
      final Object? day = r is List
          ? r.first
          : (r as Map)['date'] ?? r['d'] ?? r['day'];
      final Object? price = r is List
          ? r[1]
          : (r as Map)['price'] ?? r['p'] ?? r['close'] ?? r['value'];
      final date = DateTime.tryParse('$day');
      if (date != null && price is num) out.add((date, price.toDouble()));
    }
    return out..sort((x, y) => x.$1.compareTo(y.$1));
  }

  static Future<Map<String, dynamic>?> _get(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0 Liva');
      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      if (response.statusCode != 200) return null;
      return jsonDecode(await response.transform(utf8.decoder).join())
          as Map<String, dynamic>;
    } catch (_) {
      return null; // offline or blocked
    } finally {
      client.close(force: true);
    }
  }

  static double? _rial(Object? v) =>
      double.tryParse('${v ?? ''}'.replaceAll(',', ''));

  /// Fetches prices for the held assets and updates their value and change.
  static Future<bool> refresh({bool force = false}) async {
    final now = DateTime.now();
    if (!force && _last != null && now.difference(_last!).inMinutes < 10) {
      return false;
    }
    final store = MoneyStore();
    final plans = await store.loadMaps('plans');
    final held = plans.map((p) => assetByKey(p['asset'])).nonNulls.toSet();
    if (held.isEmpty) return false;

    final toman = <String, double>{};
    final latest = (await _get('$_base/latest.json'))?['items'] as List?;
    for (final item in latest ?? const []) {
      for (final a in held) {
        if (item['id'] != ids[a.key] || item['stale'] == true) continue;
        final p =
            (item['unit'] == 'IRT' ? item['price'] : item['price_irt']) as num?;
        if (p == null || p <= 0) continue;
        toman[a.key] = p.toDouble();
      }
    }
    if (held.any((a) => !a.crypto && !toman.containsKey(a.key))) {
      for (final url in _mirrors) {
        final current = (await _get(url))?['current'] as Map<String, dynamic>?;
        if (current == null) continue;
        for (final a in held.where(
          (a) => !a.crypto && !toman.containsKey(a.key),
        )) {
          final p = _rial((current[a.source] as Map?)?['p']);
          if (p != null && p > 0) toman[a.key] = p / 10;
        }
        break;
      }
    }
    final coins = held
        .where((a) => a.crypto && !toman.containsKey(a.key))
        .map((a) => a.source)
        .join(',');
    if (coins.isNotEmpty) {
      final stats =
          (await _get(
                'https://apiv2.nobitex.ir/market/stats?srcCurrency=$coins&dstCurrency=rls',
              ))?['stats']
              as Map<String, dynamic>?;
      for (final a in held.where((a) => a.crypto)) {
        final p = _rial((stats?['${a.source}-rls'] as Map?)?['latest']);
        if (p != null && p > 0) toman[a.key] = p / 10;
      }
    }
    if (toman.isEmpty) return false;
    _last = now;

    // One price sample per asset per day, kept locally for the weekly change.
    final raw = await AppStorage.read(_key);
    final history = raw == null
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;
    final today = now.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    for (final e in toman.entries) {
      final days = Map<String, dynamic>.from(history[e.key] as Map? ?? {});
      days['$today'] = e.value;
      days.removeWhere((d, _) => today - int.parse(d) > 40);
      history[e.key] = days;
    }
    await AppStorage.write(_key, jsonEncode(history));

    for (final p in plans) {
      final price = toman[p['asset']];
      if (price == null) continue;
      p['price'] = price.round();
      p['value'] = (price * (p['qty'] as num)).round();
      p['at'] = now.millisecondsSinceEpoch;
      // The newest sample that is at least a week old (but not ancient).
      final days = history[p['asset']] as Map;
      final old =
          days.keys
              .map((d) => int.parse(d as String))
              .where((d) => today - d >= 7 && today - d <= 14)
              .toList()
            ..sort();
      p['week'] = old.isEmpty
          ? null
          : (price / (days['${old.last}'] as num) - 1) * 100;
    }
    await store.savePlans(plans);
    AppStorage.revision.value++;
    return true;
  }
}

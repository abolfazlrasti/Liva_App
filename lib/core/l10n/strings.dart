import '../settings/app_settings.dart';
import 'strings_en.dart';
import 'strings_fa.dart';

/// Small in-app translation table (English / Persian).
/// Usage: `tr('settings')`, `trp('items_left', {'n': 3})`.
String tr(String key) {
  final table = AppSettings.instance.isFa ? kStringsFa : kStringsEn;
  return table[key] ?? kStringsEn[key] ?? key;
}

String trp(String key, Map<String, Object> params) {
  var out = tr(key);
  params.forEach((name, value) {
    final v = AppSettings.instance.isFa ? _digits('$value') : '$value';
    out = out.replaceAll('{$name}', v);
  });
  return out;
}

String _digits(String s) => s.replaceAllMapped(
  RegExp(r'[0-9]'),
  (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)],
);

/// Digits in the current language (for counts, quantities).
String numText(Object v) =>
    AppSettings.instance.isFa ? _digits('$v') : '$v';

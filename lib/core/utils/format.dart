import 'package:material_ui/material_ui.dart';
import 'package:shamsi_date/shamsi_date.dart';

import '../l10n/strings.dart';
import '../settings/app_settings.dart';

const _faDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];

const _monthsEn = [
  'Farvardin',
  'Ordibehesht',
  'Khordad',
  'Tir',
  'Mordad',
  'Shahrivar',
  'Mehr',
  'Aban',
  'Azar',
  'Dey',
  'Bahman',
  'Esfand',
];

// Jalali weekDay: 1 = Saturday … 7 = Friday.
const _weekdaysEn = [
  'Saturday',
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
];

const _weekdayLettersFa = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
const _weekdayLettersEn = ['S', 'S', 'M', 'T', 'W', 'T', 'F'];

/// Converts digits to Persian digits in Persian mode, leaves them untouched
/// in English mode (so every page follows the app language).
String faDigits(String s) {
  if (!AppSettings.instance.isFa) return s;
  return s.replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => _faDigits[int.parse(m[0]!)],
  );
}

/// Month name of a Jalali date in the current language.
String jMonth(Jalali d) =>
    AppSettings.instance.isFa ? d.formatter.mN : _monthsEn[d.month - 1];

/// Month name by number (1..12) in the current language.
String jMonthName(int month) => AppSettings.instance.isFa
    ? Jalali(1400, month, 1).formatter.mN
    : _monthsEn[month - 1];

/// Weekday name of a Jalali date in the current language.
String jWeekday(Jalali d) =>
    AppSettings.instance.isFa ? d.formatter.wN : _weekdaysEn[d.weekDay - 1];

/// One-letter weekday label (Saturday first) in the current language.
String weekdayLetter(int jalaliWeekDay) => AppSettings.instance.isFa
    ? _weekdayLettersFa[jalaliWeekDay - 1]
    : _weekdayLettersEn[jalaliWeekDay - 1];

/// 10,000,000 Toman / ۱۰,۰۰۰,۰۰۰ تومان
String formatAmount(int amount) {
  final s = amount.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${faDigits(buf.toString())} ${tr('toman')}';
}

/// Today / Tomorrow / 4 days left / 2 days ago (or the Persian equivalents)
String daysText(int days) {
  if (days == 0) return tr('today');
  if (days == 1) return tr('tomorrow');
  if (days == -1) return tr('yesterday');
  if (days > 0) return trp('d_in', {'n': days});
  return trp('d_ago', {'n': -days});
}

/// Days from [from] to [to] (negative when [to] is in the past).
int daysBetween(Jalali from, Jalali to) {
  final a = from.toDateTime();
  final b = to.toDateTime();
  return DateTime.utc(b.year, b.month, b.day)
      .difference(DateTime.utc(a.year, a.month, a.day))
      .inDays;
}

/// Overdue / within 3 days = red, within a week = yellow, otherwise gray.
Color urgencyColor(int days) {
  if (days <= 3) return const Color(0xFFFF7777);
  if (days <= 7) return const Color(0xFFFBBF24);
  return const Color(0xFF6C6C70);
}

/// 24-hour time, e.g. 08:05 / 21:30 (digits follow the language)
String fmtTime24(TimeOfDay t) => faDigits(
  '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
);

String fmtJalali(Jalali d, {bool year = true}) {
  return faDigits(
    '${jWeekday(d)} ${d.day} ${jMonth(d)}${year ? ' ${d.year}' : ''}',
  );
}

bool sameJalali(Jalali a, Jalali b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

import 'hijri_astronomy.dart';

/// Dependency-free calendar engine used by Liva.
///
/// Persian dates use the 33-year arithmetic rule with the 78 astronomical
/// correction years. This model is verified for Persian years 1178..3000
/// against the 52.5°E astronomical calendar reference.
///
/// Gregorian dates use the proleptic Gregorian calendar.
///
/// Hijri (lunar) dates are computed astronomically, the way the official
/// Iranian lunar calendar works: a month starts on the day after the first
/// evening on which the new crescent is visible from Iran (see
/// [HijriAstronomy]). The month starts of 1446-1448 AH match the official
/// Iranian calendar. Dates are predictions: an actual announcement based on
/// local moon sighting can still differ by a day, which the optional
/// `offsetDays` parameter can absorb.

class LivaCalendar {
  LivaCalendar._();

  static const int minPersianYear = 1178;
  static const int maxPersianYear = 3000;
  static const int persianEpochJdn = 1948320;
  static const int islamicEpochJdn = 1948440;

  /// Manual correction (in days) applied on top of the astronomical Hijri
  /// date. Zero follows the official Iranian calendar; keep this in one place
  /// so the calendar page and occasion engine cannot use different offsets.
  static const int defaultHijriOffsetDays = 0;

  static const Set<int> _correctionYears = {
    1502,
    1601,
    1634,
    1667,
    1700,
    1733,
    1766,
    1799,
    1832,
    1865,
    1898,
    1931,
    1964,
    1997,
    2030,
    2059,
    2063,
    2096,
    2129,
    2158,
    2162,
    2191,
    2195,
    2224,
    2228,
    2257,
    2261,
    2290,
    2294,
    2323,
    2327,
    2356,
    2360,
    2389,
    2393,
    2422,
    2426,
    2455,
    2459,
    2488,
    2492,
    2521,
    2525,
    2554,
    2558,
    2587,
    2591,
    2620,
    2624,
    2653,
    2657,
    2686,
    2690,
    2719,
    2723,
    2748,
    2752,
    2756,
    2781,
    2785,
    2789,
    2818,
    2822,
    2847,
    2851,
    2855,
    2880,
    2884,
    2888,
    2913,
    2917,
    2921,
    2946,
    2950,
    2954,
    2979,
    2983,
    2987,
  };

  static const List<String> persianMonths = [
    'فروردین',
    'اردیبهشت',
    'خرداد',
    'تیر',
    'مرداد',
    'شهریور',
    'مهر',
    'آبان',
    'آذر',
    'دی',
    'بهمن',
    'اسفند',
  ];

  static const List<String> persianMonthsEn = [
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

  static const List<String> weekdaysFa = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنجشنبه',
    'جمعه',
  ];

  static const List<String> weekdaysEn = [
    'Saturday',
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
  ];

  static const List<String> hijriMonthsFa = [
    'محرم',
    'صفر',
    'ربیع‌الاول',
    'ربیع‌الثانی',
    'جمادی‌الاول',
    'جمادی‌الثانی',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذی‌القعده',
    'ذی‌الحجه',
  ];

  static const List<String> hijriMonthsEn = [
    'Muharram',
    'Safar',
    'Rabi al-Awwal',
    'Rabi al-Thani',
    'Jumada al-Awwal',
    'Jumada al-Thani',
    'Rajab',
    'Shaban',
    'Ramadan',
    'Shawwal',
    'Dhu al-Qadah',
    'Dhu al-Hijjah',
  ];

  static int _floorDiv(int value, int divisor) {
    final remainder = value % divisor;
    return (value - remainder) ~/ divisor;
  }

  static int _positiveMod(int value, int divisor) =>
      ((value % divisor) + divisor) % divisor;

  static bool isPersianLeapYear(int year) {
    _checkPersianYear(year);
    if (_correctionYears.contains(year)) return false;
    if (_correctionYears.contains(year - 1)) return true;
    return _positiveMod(25 * year + 11, 33) < 8;
  }

  static int daysInPersianMonth(int year, int month) {
    _checkPersianYear(year);
    if (month < 1 || month > 12) {
      throw RangeError.range(month, 1, 12, 'month');
    }
    if (month <= 6) return 31;
    if (month <= 11) return 30;
    return isPersianLeapYear(year) ? 30 : 29;
  }

  static void _checkPersianYear(int year) {
    if (year < minPersianYear || year > maxPersianYear) {
      throw RangeError(
        'Liva Persian calendar supports $minPersianYear..$maxPersianYear; got $year.',
      );
    }
  }

  static bool isValidPersianDate(int year, int month, int day) {
    if (year < minPersianYear ||
        year > maxPersianYear ||
        month < 1 ||
        month > 12 ||
        day < 1) {
      return false;
    }
    return day <= daysInPersianMonth(year, month);
  }

  static int _nowruzJdn(int year) {
    if (year < minPersianYear - 1 || year > maxPersianYear + 1) {
      throw RangeError('Persian year boundary outside supported range.');
    }
    var jdn = persianEpochJdn + 365 * (year - 1) + _floorDiv(8 * year + 21, 33);
    if (_correctionYears.contains(year - 1)) jdn--;
    return jdn;
  }

  static int persianToJdn(int year, int month, int day) {
    if (!isValidPersianDate(year, month, day)) {
      throw ArgumentError('Invalid Persian date: $year/$month/$day');
    }
    final daysBeforeMonth = month <= 7
        ? 31 * (month - 1)
        : 30 * (month - 1) + 6;
    return _nowruzJdn(year) + daysBeforeMonth + day - 1;
  }

  static Jalali persianFromJdn(int jdn) {
    var year = 1 + _floorDiv(33 * (jdn - persianEpochJdn) + 3, 12053);
    if (year < minPersianYear || year > maxPersianYear) {
      throw RangeError('JDN is outside Liva Persian calendar supported range.');
    }
    while (jdn >= _nowruzJdn(year + 1)) {
      year++;
    }
    while (jdn < _nowruzJdn(year)) {
      year--;
    }
    if (year < minPersianYear || year > maxPersianYear) {
      throw RangeError('JDN is outside Liva Persian calendar supported range.');
    }
    final dayOfYear = jdn - _nowruzJdn(year);
    if (dayOfYear < 186) {
      return Jalali._raw(year, dayOfYear ~/ 31 + 1, dayOfYear % 31 + 1);
    }
    final rest = dayOfYear - 186;
    return Jalali._raw(year, rest ~/ 30 + 7, rest % 30 + 1);
  }

  static bool isGregorianLeapYear(int year) =>
      year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);

  static bool isValidGregorianDate(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1) return false;
    const lengths = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    final maxDay = month == 2 && isGregorianLeapYear(year)
        ? 29
        : lengths[month - 1];
    return day <= maxDay;
  }

  static int gregorianToJdn(int year, int month, int day) {
    if (!isValidGregorianDate(year, month, day)) {
      throw ArgumentError('Invalid Gregorian date: $year/$month/$day');
    }
    final a = _floorDiv(14 - month, 12);
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        _floorDiv(153 * m + 2, 5) +
        365 * y +
        _floorDiv(y, 4) -
        _floorDiv(y, 100) +
        _floorDiv(y, 400) -
        32045;
  }

  static GregorianDate gregorianFromJdn(int jdn) {
    final a = jdn + 32044;
    final b = _floorDiv(4 * a + 3, 146097);
    final c = a - _floorDiv(146097 * b, 4);
    final d = _floorDiv(4 * c + 3, 1461);
    final e = c - _floorDiv(1461 * d, 4);
    final m = _floorDiv(5 * e + 2, 153);
    final day = e - _floorDiv(153 * m + 2, 5) + 1;
    final month = m + 3 - 12 * _floorDiv(m, 10);
    final year = 100 * b + d - 4800 + _floorDiv(m, 10);
    return GregorianDate(year, month, day);
  }

  /// 1 = Saturday ... 7 = Friday, matching the existing Liva UI contract.
  static int weekdayFromJdn(int jdn) => _positiveMod(jdn + 2, 7) + 1;

  static Jalali today() => Jalali.now();

  static Jalali fromGregorian(DateTime date) =>
      persianFromJdn(gregorianToJdn(date.year, date.month, date.day));

  static GregorianDate toGregorian(Jalali date) =>
      gregorianFromJdn(persianToJdn(date.year, date.month, date.day));

  static HijriCalendar toHijri(
    DateTime date, {
    int offsetDays = defaultHijriOffsetDays,
  }) {
    final jdn = gregorianToJdn(date.year, date.month, date.day);
    return HijriCalendar.fromJdn(jdn, offsetDays: offsetDays);
  }

  static HijriCalendar hijriFromJdn(
    int jdn, {
    int offsetDays = defaultHijriOffsetDays,
  }) => HijriCalendar.fromJdn(jdn, offsetDays: offsetDays);

  static int hijriToJdn(int year, int month, int day) =>
      HijriCalendar.toJdn(year, month, day);

  static int daysBetween(Jalali from, Jalali to) =>
      persianToJdn(to.year, to.month, to.day) -
      persianToJdn(from.year, from.month, from.day);

  static Jalali addDays(Jalali date, int days) =>
      persianFromJdn(persianToJdn(date.year, date.month, date.day) + days);

  static GregorianDate addGregorianDays(GregorianDate date, int days) =>
      gregorianFromJdn(gregorianToJdn(date.year, date.month, date.day) + days);
}

class Jalali {
  final int year;
  final int month;
  final int day;

  Jalali(this.year, this.month, this.day) {
    if (!LivaCalendar.isValidPersianDate(year, month, day)) {
      throw ArgumentError('Invalid Persian date: $year/$month/$day');
    }
  }

  const Jalali._raw(this.year, this.month, this.day);

  factory Jalali.fromDateTime(DateTime date) =>
      LivaCalendar.fromGregorian(date);
  factory Jalali.now() => Jalali.fromDateTime(DateTime.now());

  int get monthLength => LivaCalendar.daysInPersianMonth(year, month);
  int get weekDay =>
      LivaCalendar.weekdayFromJdn(LivaCalendar.persianToJdn(year, month, day));
  int get dayOfYear =>
      LivaCalendar.persianToJdn(year, month, day) -
      LivaCalendar.persianToJdn(year, 1, 1) +
      1;
  int get julianDayNumber => LivaCalendar.persianToJdn(year, month, day);
  bool get isLeapYear => LivaCalendar.isPersianLeapYear(year);

  DateTime toDateTime() {
    final gregorian = LivaCalendar.toGregorian(this);
    return DateTime(gregorian.year, gregorian.month, gregorian.day);
  }

  DateTime toUtcDateTime() {
    final gregorian = LivaCalendar.toGregorian(this);
    return DateTime.utc(gregorian.year, gregorian.month, gregorian.day);
  }

  Jalali addDays(int days) => LivaCalendar.addDays(this, days);

  Jalali addMonths(int months) {
    final index = year * 12 + month - 1 + months;
    final targetYear = index ~/ 12;
    final targetMonth = index % 12 + 1;
    final targetLength = LivaCalendar.daysInPersianMonth(
      targetYear,
      targetMonth,
    );
    return Jalali(
      targetYear,
      targetMonth,
      day > targetLength ? targetLength : day,
    );
  }

  Jalali addYears(int years) {
    final targetYear = year + years;
    final targetLength = LivaCalendar.daysInPersianMonth(targetYear, month);
    return Jalali(targetYear, month, day > targetLength ? targetLength : day);
  }

  JalaliFormatter get formatter => JalaliFormatter(this);

  @override
  bool operator ==(Object other) =>
      other is Jalali &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year/$month/$day';
}

class JalaliFormatter {
  final Jalali date;
  const JalaliFormatter(this.date);

  String get mN => LivaCalendar.persianMonths[date.month - 1];
  String get wN => LivaCalendar.weekdaysFa[date.weekDay - 1];
  String get d => date.day.toString();
  String get yyyy => date.year.toString();
}

class GregorianDate {
  final int year;
  final int month;
  final int day;

  const GregorianDate(this.year, this.month, this.day);

  bool get isValid => LivaCalendar.isValidGregorianDate(year, month, day);
  int get julianDayNumber => LivaCalendar.gregorianToJdn(year, month, day);
  int get weekDay => LivaCalendar.weekdayFromJdn(julianDayNumber);

  DateTime toDateTime() => DateTime(year, month, day);
  DateTime toUtcDateTime() => DateTime.utc(year, month, day);
  GregorianDate addDays(int days) => LivaCalendar.addGregorianDays(this, days);
  Jalali toJalali() => LivaCalendar.persianFromJdn(julianDayNumber);
  HijriCalendar toHijri({
    int offsetDays = LivaCalendar.defaultHijriOffsetDays,
  }) => HijriCalendar.fromJdn(julianDayNumber, offsetDays: offsetDays);

  @override
  bool operator ==(Object other) =>
      other is GregorianDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}

/// Lunar Hijri calendar following the Iranian observational convention.
///
/// Month starts come from [HijriAstronomy] (conjunction before sunset plus a
/// minimum Sun-Moon elongation), so months are 29 or 30 days long exactly as
/// the Moon dictates instead of alternating by a fixed rule.
class HijriCalendar {
  final int hYear;
  final int hMonth;
  final int hDay;

  /// Manual shift in days that was applied when this date was produced.
  final int offsetDays;

  const HijriCalendar(
    this.hYear,
    this.hMonth,
    this.hDay, {
    this.offsetDays = 0,
  });

  factory HijriCalendar.fromDate(
    DateTime date, {
    int offsetDays = LivaCalendar.defaultHijriOffsetDays,
  }) => LivaCalendar.toHijri(date, offsetDays: offsetDays);

  factory HijriCalendar.fromJdn(
    int jdn, {
    int offsetDays = LivaCalendar.defaultHijriOffsetDays,
  }) {
    final target = jdn + offsetDays;

    // Mean-month estimate, then walk to the exact month.
    var n = ((target - LivaCalendar.islamicEpochJdn) / 29.530588861).floor();
    if (n < 0) n = 0;
    while (n > 0 && _startOfIndex(n) > target) {
      n--;
    }
    while (_startOfIndex(n + 1) <= target) {
      n++;
    }

    final year = n ~/ 12 + 1;
    final month = n % 12 + 1;
    final day = target - _startOfIndex(n) + 1;
    return HijriCalendar(year, month, day, offsetDays: offsetDays);
  }

  /// First day (JDN) of the [n]-th Hijri month counted from 1 Muharram 1.
  static int _startOfIndex(int n) =>
      HijriAstronomy.monthStartJdn(n ~/ 12 + 1, n % 12 + 1);

  static int _startOfYear(int year) => HijriAstronomy.monthStartJdn(year, 1);

  static bool isLeapYearForYear(int year) => daysInYear(year) == 355;

  static int daysInMonth(int year, int month) {
    if (year < 1) throw RangeError.value(year, 'year', 'must be at least 1');
    if (month < 1 || month > 12) {
      throw RangeError.range(month, 1, 12, 'month');
    }
    final start = HijriAstronomy.monthStartJdn(year, month);
    final end = month == 12
        ? HijriAstronomy.monthStartJdn(year + 1, 1)
        : HijriAstronomy.monthStartJdn(year, month + 1);
    return end - start;
  }

  static bool isValidDate(int year, int month, int day) {
    if (year < 1 || month < 1 || month > 12 || day < 1) return false;
    return day <= daysInMonth(year, month);
  }

  static int toJdn(int year, int month, int day) {
    if (!isValidDate(year, month, day)) {
      throw ArgumentError('Invalid Hijri date: $year/$month/$day');
    }
    return HijriAstronomy.monthStartJdn(year, month) + day - 1;
  }

  static int daysInYear(int year) =>
      _startOfYear(year + 1) - _startOfYear(year);

  int get monthLength => daysInMonth(hYear, hMonth);
  int get weekDay => LivaCalendar.weekdayFromJdn(toSourceJulianDayNumber());
  bool get isLeapYear => isLeapYearForYear(hYear);

  int getDaysInMonth(int year, int month) => daysInMonth(year, month);

  /// JDN of this Hijri date label (includes the manual offset).
  int toJulianDayNumber() => toJdn(hYear, hMonth, hDay);

  /// JDN of the Gregorian day that produced this Hijri label.
  int toSourceJulianDayNumber() => toJulianDayNumber() - offsetDays;

  String getLongMonthName() => LivaCalendar.hijriMonthsFa[hMonth - 1];
  String getLongMonthNameEn() => LivaCalendar.hijriMonthsEn[hMonth - 1];

  GregorianDate toGregorian() =>
      LivaCalendar.gregorianFromJdn(toSourceJulianDayNumber());
  Jalali toJalali() => LivaCalendar.persianFromJdn(toSourceJulianDayNumber());

  HijriCalendar addDays(int days) => HijriCalendar.fromJdn(
    toSourceJulianDayNumber() + days,
    offsetDays: offsetDays,
  );

  @override
  bool operator ==(Object other) =>
      other is HijriCalendar &&
      other.hYear == hYear &&
      other.hMonth == hMonth &&
      other.hDay == hDay &&
      other.offsetDays == offsetDays;

  @override
  int get hashCode => Object.hash(hYear, hMonth, hDay, offsetDays);

  @override
  String toString() => '$hYear/$hMonth/$hDay';
}

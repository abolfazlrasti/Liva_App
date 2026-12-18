import 'package:flutter_test/flutter_test.dart';
import 'package:liva/core/calendar/liva_calendar.dart';

/// Month starts published in the official Iranian calendar (1446-1448 AH).
/// (hijri year, hijri month, gregorian year, month, day of the 1st)
const _official = <List<int>>[
  [1446, 9, 2025, 3, 2],
  [1446, 10, 2025, 3, 31],
  [1446, 12, 2025, 5, 28],
  [1447, 1, 2025, 6, 27],
  [1447, 8, 2026, 1, 20],
  [1447, 9, 2026, 2, 19],
  [1447, 10, 2026, 3, 21],
  [1447, 12, 2026, 5, 18],
  [1448, 1, 2026, 6, 16],
  [1448, 2, 2026, 7, 16],
  [1448, 3, 2026, 8, 14],
  [1448, 6, 2026, 11, 11],
  [1448, 10, 2027, 3, 10],
];

void main() {
  group('Hijri calendar (official Iranian convention)', () {
    test('month starts match the official calendar', () {
      for (final r in _official) {
        final jdn = HijriCalendar.toJdn(r[0], r[1], 1);
        final g = LivaCalendar.gregorianFromJdn(jdn);
        expect([g.year, g.month, g.day], [r[2], r[3], r[4]],
            reason: '1 / ${r[1]} / ${r[0]}');
      }
    });

    test('Gregorian -> Hijri on known days', () {
      // Nowruz 1405 coincides with Eid al-Fitr 1447.
      var h = LivaCalendar.toHijri(DateTime(2026, 3, 21));
      expect([h.hYear, h.hMonth, h.hDay], [1447, 10, 1]);
      // Ashura 1448 is 25 June 2026 (4 Tir 1405).
      h = LivaCalendar.toHijri(DateTime(2026, 6, 25));
      expect([h.hYear, h.hMonth, h.hDay], [1448, 1, 10]);
      // Eid al-Adha 1447 is 27 May 2026 (6 Khordad 1405).
      h = LivaCalendar.toHijri(DateTime(2026, 5, 27));
      expect([h.hYear, h.hMonth, h.hDay], [1447, 12, 10]);
      // Last day of Ramadan 1447.
      h = LivaCalendar.toHijri(DateTime(2026, 3, 20));
      expect([h.hYear, h.hMonth, h.hDay], [1447, 9, 30]);
    });

    test('Hijri -> Gregorian round trip over many years', () {
      var jdn = LivaCalendar.gregorianToJdn(1990, 1, 1);
      final end = LivaCalendar.gregorianToJdn(2060, 12, 31);
      HijriCalendar? prev;
      for (; jdn <= end; jdn++) {
        final h = HijriCalendar.fromJdn(jdn);
        expect(h.toJulianDayNumber(), jdn);
        expect(h.hDay >= 1 && h.hDay <= h.monthLength, isTrue);
        if (prev != null) {
          final consecutive = (h.hYear == prev.hYear &&
                  h.hMonth == prev.hMonth &&
                  h.hDay == prev.hDay + 1) ||
              (h.hDay == 1 &&
                  prev.hDay == prev.monthLength &&
                  ((h.hYear == prev.hYear && h.hMonth == prev.hMonth + 1) ||
                      (h.hYear == prev.hYear + 1 &&
                          prev.hMonth == 12 &&
                          h.hMonth == 1)));
          expect(consecutive, isTrue, reason: 'JDN $jdn');
        }
        prev = h;
      }
    });

    test('months are 29 or 30 days and years 354 or 355', () {
      for (var y = 1400; y <= 1500; y++) {
        for (var m = 1; m <= 12; m++) {
          final len = HijriCalendar.daysInMonth(y, m);
          expect(len == 29 || len == 30, isTrue, reason: '$y/$m = $len');
        }
        final days = HijriCalendar.daysInYear(y);
        expect(days == 354 || days == 355, isTrue, reason: '$y = $days');
      }
    });

    test('offsetDays shifts the displayed date', () {
      final base = HijriCalendar.fromDate(DateTime(2026, 6, 25));
      final shifted = HijriCalendar.fromDate(DateTime(2026, 6, 25), offsetDays: 1);
      expect(shifted.hDay, base.hDay + 1);
      expect(shifted.toGregorian().day, 25);
    });
  });
}

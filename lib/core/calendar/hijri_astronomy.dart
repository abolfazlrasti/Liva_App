import 'dart:math' as math;

/// Astronomical engine behind Liva's lunar Hijri calendar.
///
/// It reproduces the way the official Iranian lunar calendar decides when a
/// month begins: a month starts on the day after the first evening on which
/// the new crescent counts as visible from Iran.
///
/// Visibility rule (calibrated against the official Iranian month starts
/// published for 1446-1448 AH, all of which it reproduces):
///   * the astronomical new moon (conjunction) is before sunset,
///   * the Moon is above the horizon at sunset, and
///   * the Sun-Moon elongation at sunset is at least [minElongation].
///
/// Positions come from the main terms of Meeus' lunar theory (about 0.01
/// degree for the Moon) and a low precision solar model. No third-party
/// package and no network access are needed.
class HijriAstronomy {
  HijriAstronomy._();

  /// Minimum Sun-Moon elongation (degrees) at sunset for a visible crescent.
  static const double minElongation = 8.35;

  /// Reference place for sunset: Tehran.
  static const double refLatitude = 35.69;
  static const double refLongitude = 51.39;

  /// Iran Standard Time offset, used only to find the local calendar day.
  static const double _tzDays = 3.5 / 24.0;

  /// Lunation number (Meeus `k`) of 1 Muharram 1448 AH.
  static const int _kOfMuharram1448 = 327;

  static final Map<int, int> _cache = <int, int>{};

  /// Julian Day Number (civil date, same scale as `gregorianToJdn`) of the
  /// first day of Hijri month [hMonth] (1..12) of year [hYear].
  static int monthStartJdn(int hYear, int hMonth) {
    final n = (hYear - 1) * 12 + (hMonth - 1);
    return _startOfLunation(n - 17364 + _kOfMuharram1448);
  }

  static int _startOfLunation(int k) {
    final cached = _cache[k];
    if (cached != null) return cached;
    final value = _computeStart(k);
    _cache[k] = value;
    return value;
  }

  static int _computeStart(int k) {
    final nm = _conjunctionUt(k);
    final day0 = (nm + 0.5 + _tzDays).floor();
    for (var d = day0; d <= day0 + 2; d++) {
      final ss = _sunsetUt(d);
      if (nm >= ss) continue;
      if (_elongation(_toTt(ss)) < minElongation) continue;
      if (_moonTopoAltitude(ss) <= 0) continue;
      return d + 1;
    }
    return day0 + 3;
  }

  // ── Time scales ───────────────────────────────────────────────────────

  static double _deltaT(double jdUt) {
    final year = 2000 + (jdUt - 2451545.0) / 365.2425;
    if (year >= 2005 && year < 2050) {
      final t = year - 2000;
      return 62.92 + 0.32217 * t + 0.005589 * t * t;
    }
    final u = (year - 1820) / 100;
    return -20 + 32 * u * u;
  }

  static double _toTt(double jdUt) => jdUt + _deltaT(jdUt) / 86400.0;

  // ── Sun ───────────────────────────────────────────────────────────────

  static double _rad(double deg) => deg * math.pi / 180.0;

  static double _norm(double deg) {
    final r = deg % 360.0;
    return r < 0 ? r + 360.0 : r;
  }

  static double _sunLongitude(double jdTt) {
    final t = (jdTt - 2451545.0) / 36525.0;
    final l0 = _norm(280.46646 + 36000.76983 * t);
    final m = _norm(357.52911 + 35999.05029 * t);
    final c =
        (1.914602 - 0.004817 * t) * math.sin(_rad(m)) +
        0.019993 * math.sin(_rad(2 * m)) +
        0.000289 * math.sin(_rad(3 * m));
    final om = 125.04 - 1934.136 * t;
    return _norm(l0 + c - 0.00569 - 0.00478 * math.sin(_rad(om)));
  }

  static double _nutationLongitude(double jdTt) {
    final t = (jdTt - 2451545.0) / 36525.0;
    final om = _norm(125.04452 - 1934.136261 * t);
    return -17.20 / 3600.0 * math.sin(_rad(om));
  }

  // ── Moon (Meeus ch. 47, main terms) ───────────────────────────────────

  // d, m, m', f, coefficient (1e-6 degree)
  static const List<List<int>> _lonTerms = [
    [0, 0, 1, 0, 6288774],
    [2, 0, -1, 0, 1274027],
    [2, 0, 0, 0, 658314],
    [0, 0, 2, 0, 213618],
    [0, 1, 0, 0, -185116],
    [0, 0, 0, 2, -114332],
    [2, 0, -2, 0, 58793],
    [2, -1, -1, 0, 57066],
    [2, 0, 1, 0, 53322],
    [2, -1, 0, 0, 45758],
    [0, 1, -1, 0, -40923],
    [1, 0, 0, 0, -34720],
    [0, 1, 1, 0, -30383],
    [2, 0, 0, -2, 15327],
    [0, 0, 1, 2, -12528],
    [0, 0, 1, -2, 10980],
    [4, 0, -1, 0, 10675],
    [0, 0, 3, 0, 10034],
    [4, 0, -2, 0, 8548],
    [2, 1, -1, 0, -7888],
    [2, 1, 0, 0, -6766],
    [1, 0, -1, 0, -5163],
    [1, 1, 0, 0, 4987],
    [2, -1, 1, 0, 4036],
    [2, 0, 2, 0, 3994],
    [4, 0, 0, 0, 3861],
    [2, 0, -3, 0, 3665],
    [0, 1, -2, 0, -2689],
    [2, 0, -1, 2, -2602],
    [2, -1, -2, 0, 2390],
    [1, 0, 1, 0, -2348],
    [2, -2, 0, 0, 2236],
    [0, 1, 2, 0, -2120],
    [0, 2, 0, 0, -2069],
    [2, -2, -1, 0, 2048],
    [2, 0, 1, -2, -1773],
    [2, 0, 0, 2, -1595],
    [4, -1, -1, 0, 1215],
    [0, 0, 2, 2, -1110],
    [3, 0, -1, 0, -892],
    [2, 1, 1, 0, -810],
    [4, -1, -2, 0, 759],
    [0, 2, -1, 0, -713],
    [2, 2, -1, 0, -700],
    [2, 1, -2, 0, 691],
    [2, -1, 0, -2, 596],
    [4, 0, 1, 0, 549],
    [0, 0, 4, 0, 537],
    [4, -1, 0, 0, 520],
    [1, 0, -2, 0, -487],
    [2, 1, 0, -2, -399],
    [0, 0, 2, -2, -381],
    [1, 1, 1, 0, 351],
    [3, 0, -2, 0, -340],
    [4, 0, -3, 0, 330],
    [2, -1, 2, 0, 327],
    [0, 2, 1, 0, -323],
    [1, 1, -1, 0, 299],
    [2, 0, 3, 0, 294],
  ];

  static const List<List<int>> _latTerms = [
    [0, 0, 0, 1, 5128122],
    [0, 0, 1, 1, 280602],
    [0, 0, 1, -1, 277693],
    [2, 0, 0, -1, 173237],
    [2, 0, -1, 1, 55413],
    [2, 0, -1, -1, 46271],
    [2, 0, 0, 1, 32573],
    [0, 0, 2, 1, 17198],
    [2, 0, 1, -1, 9266],
    [0, 0, 2, -1, 8822],
    [2, -1, 0, -1, 8216],
    [2, 0, -2, -1, 4324],
    [2, 0, 1, 1, 4200],
    [2, 1, 0, -1, -3359],
    [2, -1, -1, 1, 2463],
    [2, -1, 0, 1, 2211],
    [2, -1, -1, -1, 2065],
    [0, 1, -1, -1, -1870],
    [4, 0, -1, -1, 1828],
    [0, 1, 0, 1, -1794],
    [0, 0, 0, 3, -1749],
    [0, 1, -1, 1, -1565],
    [1, 0, 0, 1, -1491],
    [0, 1, 1, 1, -1475],
    [0, 1, 1, -1, -1410],
    [0, 1, 0, -1, -1344],
    [1, 0, 0, -1, -1335],
    [0, 0, 3, 1, 1107],
    [4, 0, 0, -1, 1021],
    [4, 0, -1, 1, 833],
  ];

  /// Returns [apparent ecliptic longitude, ecliptic latitude] in degrees.
  static List<double> _moonEcliptic(double jdTt) {
    final t = (jdTt - 2451545.0) / 36525.0;
    final lp = _norm(218.3164477 + 481267.88123421 * t - 0.0015786 * t * t);
    final d = _norm(297.8501921 + 445267.1114034 * t - 0.0018819 * t * t);
    final m = _norm(357.5291092 + 35999.0502909 * t - 0.0001536 * t * t);
    final mp = _norm(134.9633964 + 477198.8675055 * t + 0.0087414 * t * t);
    final f = _norm(93.2720950 + 483202.0175233 * t - 0.0036539 * t * t);
    final a1 = _norm(119.75 + 131.849 * t);
    final a2 = _norm(53.09 + 479264.290 * t);
    final a3 = _norm(313.45 + 481266.484 * t);
    final e = 1 - 0.002516 * t - 0.0000074 * t * t;

    var sl = 0.0;
    var sb = 0.0;
    for (final r in _lonTerms) {
      final a = _rad(r[0] * d + r[1] * m + r[2] * mp + r[3] * f);
      final ef = r[1] == 0 ? 1.0 : (r[1].abs() == 1 ? e : e * e);
      sl += r[4] * ef * math.sin(a);
    }
    for (final r in _latTerms) {
      final a = _rad(r[0] * d + r[1] * m + r[2] * mp + r[3] * f);
      final ef = r[1] == 0 ? 1.0 : (r[1].abs() == 1 ? e : e * e);
      sb += r[4] * ef * math.sin(a);
    }
    sl +=
        3958 * math.sin(_rad(a1)) +
        1962 * math.sin(_rad(lp - f)) +
        318 * math.sin(_rad(a2));
    sb +=
        -2235 * math.sin(_rad(lp)) +
        382 * math.sin(_rad(a3)) +
        175 * math.sin(_rad(a1 - f)) +
        175 * math.sin(_rad(a1 + f)) +
        127 * math.sin(_rad(lp - mp)) -
        115 * math.sin(_rad(lp + mp));

    final lon = _norm(lp + sl / 1e6 + _nutationLongitude(jdTt));
    return [lon, sb / 1e6];
  }

  // ── Conjunction, sunset, elongation ───────────────────────────────────

  /// Time (UT, Julian Date) of the new moon of lunation [k].
  static double _conjunctionUt(int k) {
    var jd = 2451550.09766 + 29.530588861 * k;
    for (var i = 0; i < 40; i++) {
      final moon = _moonEcliptic(jd)[0];
      final diff = ((moon - _sunLongitude(jd) + 180) % 360 + 360) % 360 - 180;
      jd -= diff / 12.19;
      if (diff.abs() < 1e-8) break;
    }
    return jd - _deltaT(jd) / 86400.0;
  }

  static double _gmst(double jdUt) {
    final t = (jdUt - 2451545.0) / 36525.0;
    return _norm(
      280.46061837 + 360.98564736629 * (jdUt - 2451545.0) + 0.000387933 * t * t,
    );
  }

  /// Right ascension and declination (radians) from ecliptic coordinates.
  static List<double> _toEquatorial(double lonDeg, double latDeg, double jdTt) {
    final t = (jdTt - 2451545.0) / 36525.0;
    final eps = _rad(23.439291 - 0.0130042 * t);
    final l = _rad(lonDeg);
    final b = _rad(latDeg);
    final ra = math.atan2(
      math.sin(l) * math.cos(eps) - math.tan(b) * math.sin(eps),
      math.cos(l),
    );
    final dec = math.asin(
      math.sin(b) * math.cos(eps) + math.cos(b) * math.sin(eps) * math.sin(l),
    );
    return [ra, dec];
  }

  static double _altitude(double ra, double dec, double jdUt) {
    final h = _rad(_gmst(jdUt) + refLongitude) - ra;
    final lat = _rad(refLatitude);
    final s =
        math.sin(lat) * math.sin(dec) +
        math.cos(lat) * math.cos(dec) * math.cos(h);
    return math.asin(s.clamp(-1.0, 1.0)) * 180.0 / math.pi;
  }

  static double _sunAltitude(double jdUt) {
    final jdTt = _toTt(jdUt);
    final eq = _toEquatorial(_sunLongitude(jdTt), 0.0, jdTt);
    return _altitude(eq[0], eq[1], jdUt);
  }

  static double _moonTopoAltitude(double jdUt) {
    final jdTt = _toTt(jdUt);
    final m = _moonEcliptic(jdTt);
    final eq = _toEquatorial(m[0], m[1], jdTt);
    final h = _altitude(eq[0], eq[1], jdUt);
    return h - 0.9507 * math.cos(_rad(h));
  }

  /// Sunset (UT, Julian Date) on the local civil day with number [dayJdn].
  static double _sunsetUt(int dayJdn) {
    var lo = dayJdn - refLongitude / 360.0;
    var hi = lo + 0.5;
    for (var i = 0; i < 50; i++) {
      final mid = (lo + hi) / 2;
      if (_sunAltitude(mid) > -0.833) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + hi) / 2;
  }

  /// Sun-Moon angular distance (degrees) at [jdTt].
  static double _elongation(double jdTt) {
    final m = _moonEcliptic(jdTt);
    final sun = _sunLongitude(jdTt);
    final c = math.cos(_rad(m[1])) * math.cos(_rad(m[0] - sun));
    return math.acos(c.clamp(-1.0, 1.0)) * 180.0 / math.pi;
  }
}

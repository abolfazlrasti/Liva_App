/// Turns a Persian sentence into draft items. Plain Dart (no Flutter), so it
/// can be unit tested on its own.
library;

enum VoiceKind { activity, shopping, deadline, expense, income }

class VoiceItem {
  VoiceItem({
    required this.kind,
    required this.title,
    this.dayOffset,
    this.weekday,
    this.monthDay,
    this.month,
    this.minutes,
    this.amount,
    this.quantity = 1,
    this.unit = 'piece',
    this.category = 'Other',
    this.repeat = 0,
    this.monthShift = 0,
    this.remind = 0,
    this.group,
  });

  /// «ماه بعد»: months added to the current one (with [monthDay]).
  int monthShift;

  /// Index in DailyRepeat: none, daily, weekly, monthly, yearly.
  int repeat;

  /// Index in DailyReminder: none, at time, 10m, 30m, 1h, alarm.
  int remind;

  /// Name of the collection this task belongs to.
  String? group;

  VoiceKind kind;
  String title;

  /// Days from today (فردا = 1).
  int? dayOffset;

  /// Saturday = 1 … Friday = 7, like Jalali.weekDay.
  int? weekday;

  /// «۱۵ دی»
  int? monthDay, month;

  /// Minutes since midnight.
  int? minutes;

  /// Toman.
  int? amount;
  double quantity;

  /// Name of a ShopUnit value.
  String unit;

  /// Money category key.
  String category;
}

const _units = {
  'یک': 1,
  'یه': 1,
  'دو': 2,
  'سه': 3,
  'چهار': 4,
  'چار': 4,
  'پنج': 5,
  'شش': 6,
  'شیش': 6,
  'هفت': 7,
  'هشت': 8,
  'نه': 9,
};
const _teens = {
  'ده': 10,
  'یازده': 11,
  'دوازده': 12,
  'سیزده': 13,
  'چهارده': 14,
  'پانزده': 15,
  'پونزده': 15,
  'شانزده': 16,
  'شونزده': 16,
  'هفده': 17,
  'هجده': 18,
  'هیجده': 18,
  'نوزده': 19,
};
const _tens = {
  'بیست': 20,
  'سی': 30,
  'چهل': 40,
  'پنجاه': 50,
  'شصت': 60,
  'هفتاد': 70,
  'هشتاد': 80,
  'نود': 90,
};
const _hundreds = {
  'صد': 100,
  'یکصد': 100,
  'دویست': 200,
  'سیصد': 300,
  'چهارصد': 400,
  'پانصد': 500,
  'پونصد': 500,
  'ششصد': 600,
  'شیشصد': 600,
  'هفتصد': 700,
  'هشتصد': 800,
  'نهصد': 900,
};
const _scales = {
  'هزار': 1000,
  'میلیون': 1000000,
  'ملیون': 1000000,
  'میلیارد': 1000000000,
};
const _months = [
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
const _weekdays = {
  'شنبه': 1,
  'یکشنبه': 2,
  'دوشنبه': 3,
  'سهشنبه': 4,
  'چهارشنبه': 5,
  'پنجشنبه': 6,
  'جمعه': 7,
};

int? _small(String w) => _units[w] ?? _teens[w] ?? _tens[w] ?? _hundreds[w];

/// Unifies letters and digits and marks sentence breaks with «|».
String _normalize(String s) {
  s = s.replaceAll('ي', 'ی').replaceAll('ك', 'ک').replaceAll('\u200c', ' ');
  const fa = '۰۱۲۳۴۵۶۷۸۹', ar = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  s = s.replaceAll(RegExp(r'(?<=\d)[,٬](?=\d{3})'), '');
  s = s.replaceAll('٫', '.').replaceAll(RegExp(r'(?<=\d)/(?=\d)'), '.');
  s = s.replaceAll(RegExp(r'[،؛!؟?\n]|\.(?!\d)|,'), ' | ');
  // Weekday names must be joined before numbers are read.
  s = s.replaceAllMapped(
    RegExp(r'(یک|دو|سه|چهار|پنج) ?شنبه'),
    (m) => '${m[1]}شنبه',
  );
  s = s.replaceAllMapped(
    RegExp(r'(پیاده) ?(روی)'),
    (m) => '${m[1]}\u200c${m[2]}',
  );
  return s.replaceAll(RegExp(r' +'), ' ').trim();
}

String _fmt(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// «دویست و پنجاه هزار» → 250000, «شش و نیم» → 6.5
List<String> _numbers(List<String> words) {
  final out = <String>[];
  var i = 0;
  while (i < words.length) {
    double total = 0, group = 0;
    var last = 1e12; // size of the previous part: parts must get smaller
    var found = false;
    var j = i;
    while (j < words.length) {
      var w = words[j];
      var skip = 0;
      if (found && w == 'و' && j + 1 < words.length) {
        w = words[j + 1];
        skip = 1;
      }
      // Ordinals: «پانزدهم»
      if (_small(w) == null && w.endsWith('م') && w.length > 2) {
        final stem = w.substring(0, w.length - 1);
        if (_small(stem) != null) w = stem;
      }
      final n = _small(w) ?? double.tryParse(w);
      final scale = _scales[w];
      if (scale != null) {
        if (skip == 1) break;
        total += (group == 0 ? 1 : group) * scale;
        group = 0;
        last = scale.toDouble();
      } else if (n != null) {
        final size = n >= 100 ? 100 : (n >= 20 ? 10 : 1);
        final ok =
            !found || (skip == 0 ? last >= 1000 : (last >= 1000 || n < last));
        if (!ok) break;
        group += n;
        last = size.toDouble();
      } else if ((w == 'نیم' || w == 'ربع') && (skip == 1 || !found)) {
        final part = w == 'نیم' ? 0.5 : 0.25;
        // «دو میلیون و نیم» is half of the last scale.
        if (found && group == 0 && last >= 1000) {
          total += last * part;
        } else {
          group += part;
        }
        last = 0;
      } else {
        break;
      }
      found = true;
      j += skip + 1;
    }
    if (found) {
      out.add(_fmt(total + group));
      i = j;
    } else {
      out.add(words[i]);
      i++;
    }
  }
  return out;
}

const _unitWords = {
  'کیلو': 'kg',
  'کیلوگرم': 'kg',
  'گرم': 'gram',
  'لیتر': 'liter',
  'بسته': 'pack',
  'پاکت': 'pack',
  'دونه': 'piece',
  'دانه': 'piece',
  'تا': 'piece',
  'عدد': 'piece',
  'قوطی': 'piece',
  'بطری': 'piece',
  'شونه': 'pack',
  'شانه': 'pack',
};

const _filler = {
  'من',
  'خب',
  'مثلا',
  'مثلاً',
  'که',
  'رو',
  'را',
  'هم',
  'یکی',
  'دیگه',
  'و',
  'باید',
  'میخوام',
  'میخواهم',
  'می',
  'خوام',
  'خواهم',
  'لازم',
  'دارم',
  'دارم.',
  'بعد',
  'بعدش',
  'سپس',
  'همچنین',
  'در',
  'تو',
  'به',
  'برای',
  'واسه',
  'از',
  'یک',
  'یه',
  'است',
  'هست',
  'باشه',
  'بشه',
};

String _title(List<String> words, Set<String> drop) {
  final w = [
    for (final x in words)
      if (!drop.contains(x) && x != '|') x,
  ];
  while (w.isNotEmpty && _filler.contains(w.first)) {
    w.removeAt(0);
  }
  while (w.isNotEmpty && _filler.contains(w.last)) {
    w.removeLast();
  }
  return w.join(' ');
}

const _categories = {
  'Rent': ['اجاره', 'کرایه خونه', 'رهن'],
  'Transport': ['تاکسی', 'اسنپ', 'تپسی', 'بنزین', 'مترو', 'اتوبوس', 'کرایه'],
  'Bills': ['قبض', 'اینترنت', 'شارژ'],
  'Health': ['دارو', 'دکتر', 'داروخانه', 'دندان', 'آزمایش'],
  'Installment': ['قسط', 'وام'],
  'Education': ['کتاب', 'کلاس', 'دانشگاه', 'شهریه', 'آموزش'],
  'Eating out': [
    'کافه',
    'قهوه',
    'رستوران',
    'پیتزا',
    'ناهار',
    'شام',
    'صبحانه',
    'ساندویچ',
  ],
  'Entertainment': ['سینما', 'بازی', 'تئاتر', 'کنسرت'],
  'Subscriptions': ['اشتراک'],
  'Groceries': ['سوپر', 'نان', 'نون', 'شیر', 'برنج', 'میوه', 'گوشت', 'مرغ'],
  'Shopping': ['لباس', 'کفش', 'گوشی'],
};

bool _has(List<String> words, Iterable<String> any) {
  final text = ' ${words.join(' ')} ';
  return any.any((k) => text.contains(' $k '));
}

/// Splits at sentence breaks, «بعد», every «ساعت» and new shopping entries.
List<List<String>> _split(List<String> w) {
  final out = <List<String>>[];
  var cur = <String>[];
  void cut() {
    if (cur.isNotEmpty) out.add(cur);
    cur = [];
  }

  final money = _has(w, ['تومان', 'تومن', 'ریال']);
  for (var i = 0; i < w.length; i++) {
    final x = w[i];
    if (x == '|' ||
        x == 'بعدش' ||
        x == 'سپس' ||
        x == 'همچنین' ||
        (x == 'بعد' &&
            (i == 0 || !const {'روز', 'ماه', 'هفته'}.contains(w[i - 1])))) {
      cut();
      continue;
    }
    if (x == 'ساعت' && cur.contains('ساعت')) cut();
    final quantity =
        i + 1 < w.length &&
        double.tryParse(x) != null &&
        _unitWords.containsKey(w[i + 1]);
    if (quantity && !money && cur.any((c) => !_filler.contains(c))) cut();
    if (x == 'و' && !money && !cur.contains('ساعت')) {
      cut();
      continue;
    }
    cur.add(x);
  }
  cut();
  return out;
}

const _repeats = {
  1: ['هر روز', 'روزانه'],
  2: ['هر هفته', 'هفتگی'],
  3: ['هر ماه', 'ماهانه', 'ماهیانه'],
  4: ['هر سال', 'سالانه', 'سالیانه'],
};

const _alarmPhrases = [
  'زنگ هشدار',
  'زنگ بزنه',
  'زنگ بخوره',
  'با زنگ',
  'آلارم',
  'هشدار',
];
const _remindPhrases = [
  'یادم بنداز',
  'یادم بیار',
  'یادم باشه',
  'یادآوری کن',
  'یادآوری',
  'یادآور',
  'خبرم کن',
  'بهم خبر بده',
];

List<VoiceItem> parseVoice(String text) {
  // Spoken filler would sit between «ساعت» and its number.
  final words = _numbers([
    for (final w in _normalize(text).split(' '))
      if (w != 'مثلا' && w != 'مثلاً' && w != 'خب') w,
  ]);

  // «یک مجموعه کار به اسم X شامل …»: what follows goes into X.
  final g = words.indexOf('مجموعه');
  if (g >= 0) {
    var end = g + 1;
    const marks = {'|', 'شامل', 'توش', 'داخلش', 'باشه'};
    while (end < words.length && !marks.contains(words[end])) {
      end++;
    }
    final name = _title(words.sublist(g + 1, end), {
      'کار',
      'کارها',
      'کارهای',
      'به',
      'اسم',
      'نام',
      'با',
      'که',
      'بساز',
      'درست',
      'کن',
      'میخوام',
    });
    var from = end + 1;
    while (from < words.length &&
        const {'باشه', 'اینا', 'اینها', '|'}.contains(words[from])) {
      from++;
    }
    final before = words.sublist(0, g)
      ..removeWhere((w) => const {'یک', '1', 'یه'}.contains(w));
    return [
      ..._parse(before),
      if (from < words.length)
        for (final i in _parse(words.sublist(from)))
          if (i.kind == VoiceKind.activity)
            i..group = name.isEmpty ? 'مجموعه' : name
          else
            i,
    ];
  }
  return _parse(words);
}

/// «آخر ماه», «بیستم», «دو هفته دیگه»… (day, offset, month shift, used words)
({int? day, int? offset, int shift, Set<String> used}) _relativeDate(
  List<String> w,
) {
  final text = ' ${w.join(' ')} ';
  final used = <String>{};
  int? day, offset;
  var shift = 0;
  bool take(String p) {
    if (!text.contains(' $p ')) return false;
    used.addAll(p.split(' '));
    return true;
  }

  final weeks = RegExp(r' (\d+ )?هفته (دیگه|بعد|آینده) ').firstMatch(text);
  final weekdayToo = w.any(_weekdays.containsKey);
  if (weeks != null) {
    // «دوشنبه هفته بعد» is already the coming weekday.
    if (!weekdayToo) offset = 7 * int.parse((weeks[1] ?? '1').trim());
    used.addAll(weeks[0]!.trim().split(' '));
  }
  if (take('ماه بعد') || take('ماه دیگه') || take('ماه آینده')) {
    shift = 1;
    used.add('ماه');
  }
  if (take('آخر ماه') || take('آخر این ماه') || take('آخر برج')) day = 31;
  if (take('اول ماه') || take('اول برج')) day = 1;
  if (shift == 1 && (take('آخر'))) day = 31;
  if (shift == 1 && (take('اول'))) day = 1;
  // «بیستم», «پنجم ماه»: a bare ordinal (the number reader made it digits).
  for (var i = 0; i + 1 < w.length; i++) {
    final n = int.tryParse(w[i + 1]);
    if (w[i] == 'تا' &&
        n != null &&
        n <= 31 &&
        i + 2 < w.length &&
        const {'ماه', 'برج'}.contains(w[i + 2])) {
      day = n;
      used.addAll([w[i + 1], 'ماه', 'برج']);
    }
    final m = int.tryParse(w[i]);
    if (w[i + 1] == 'برج' && m != null && m <= 31) {
      day = m;
      used.addAll([w[i], 'برج']);
    }
    if (const {'برج', 'ماه'}.contains(w[i]) && n != null && n <= 31) {
      day = n;
      used.addAll([w[i], w[i + 1]]);
    }
  }
  if (used.isNotEmpty) used.addAll(['تا', 'این', 'دیگه', 'بعد', 'آینده']);
  return (day: day, offset: offset, shift: shift, used: used);
}

List<VoiceItem> _parse(List<String> input) {
  // «10 دقیقه قبل» must not be read as a time of day.
  var line = input.join(' ');
  var lead = 0;
  for (final (pattern, value) in [
    (RegExp(r'(?<!\S)10 دقیقه (قبل|زودتر)(ش)?'), 2),
    (RegExp(r'(?<!\S)(30 دقیقه|0\.5 ساعت) (قبل|زودتر)(ش)?'), 3),
    (RegExp(r'(?<!\S)1 ساعت (قبل|زودتر)(ش)?'), 4),
  ]) {
    if (pattern.hasMatch(line)) {
      lead = value;
      line = line.replaceAll(pattern, '');
    }
  }
  final words = line.split(' ').where((w) => w.isNotEmpty).toList();
  final items = <VoiceItem>[];
  int? offset, weekday, monthDay, month, previousTime;
  var shoppingMode = false;
  var shift = 0;

  for (final seg in _split(words)) {
    final used = <String>{};
    final joined = ' ${seg.join(' ')} ';

    // ── date (kept for the following parts too) ──
    void date({int? o, int? w, int? d, int? m}) {
      offset = o;
      weekday = w;
      monthDay = d;
      month = m;
      previousTime = null;
      shift = 0;
    }

    for (final (name, days) in const [
      ('امروز', 0),
      ('امشب', 0),
      ('دیروز', -1),
      ('پریروز', -2),
      ('فردا', 1),
      ('پسفردا', 2),
      ('پس فردا', 2),
    ]) {
      if (joined.contains(' $name ')) {
        date(o: days);
        used.addAll(name.split(' '));
      }
    }
    for (var i = 0; i < seg.length; i++) {
      final x = seg[i];
      if (_weekdays.containsKey(x)) {
        date(w: _weekdays[x]);
        used.addAll([x, 'روز']);
      }
      final n = int.tryParse(x);
      if (n == null || i + 1 >= seg.length) continue;
      var k = i + 1;
      if (seg[k] == 'ام' || seg[k] == 'م') k++;
      if (k < seg.length && _months.contains(seg[k]) && n <= 31) {
        date(d: n, m: _months.indexOf(seg[k]) + 1);
        used.addAll([x, seg[k], 'ام', 'م', 'تاریخ', 'تا']);
      } else if (seg[i + 1] == 'روز' &&
          i + 2 < seg.length &&
          (seg[i + 2] == 'دیگه' || seg[i + 2] == 'بعد')) {
        date(o: n);
        used.addAll([x, 'روز', 'دیگه', 'بعد', 'تا']);
      }
    }

    // ── repeat and reminder ──
    var repeat = 0;
    for (final e in _repeats.entries) {
      for (final phrase in e.value) {
        if (joined.contains(' $phrase ')) {
          repeat = e.key;
          used.addAll(phrase.split(' '));
        }
      }
    }
    for (var i = 0; i + 1 < seg.length; i++) {
      if (seg[i] == 'هر' && _weekdays.containsKey(seg[i + 1])) {
        repeat = 2;
        used.add('هر');
      }
    }
    var remind = 0;
    for (final (phrases, value) in [(_remindPhrases, 1), (_alarmPhrases, 5)]) {
      for (final phrase in phrases) {
        if (joined.contains(' $phrase ')) {
          remind = value;
          used.addAll(phrase.split(' '));
        }
      }
    }
    if (lead > 0 && (remind > 0 || items.isEmpty)) remind = lead;
    // «… ساعت 7، یادم بنداز» belongs to what was said just before.
    if (items.isNotEmpty &&
        (remind > 0 || repeat > 0) &&
        !seg.contains('ساعت') &&
        _title(seg, {...used, 'کن', 'بشه', 'تکرار'}).isEmpty) {
      if (remind > 0) items.last.remind = remind;
      if (repeat > 0) items.last.repeat = repeat;
      continue;
    }

    // «… ساعت 2 کلاس دارم، 3 فلان کار»: the next hour without «ساعت».
    if (previousTime != null && !seg.contains('ساعت')) {
      final i = seg.indexWhere((x) => !_filler.contains(x));
      final h = i < 0 ? null : int.tryParse(seg[i]);
      if (h != null &&
          h >= 1 &&
          h <= 12 &&
          (i + 1 >= seg.length || !_unitWords.containsKey(seg[i + 1]))) {
        seg.insert(i, 'ساعت');
      }
    }

    final rel = _relativeDate(seg);
    if (rel.day != null || rel.offset != null || rel.shift > 0) {
      date(o: rel.offset, d: rel.day);
      // «ماه بعد» alone keeps today's day number.
      shift = rel.shift;
      if (rel.shift > 0 && rel.day == null) monthDay = 0;
    }
    used.addAll(rel.used);

    // ── time ──
    int? minutes;
    final at = seg.indexOf('ساعت');
    if (at >= 0 && at + 1 < seg.length) {
      final raw = seg[at + 1];
      final clock = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(raw);
      final value = clock == null ? double.tryParse(raw) : null;
      var hour = clock != null ? int.parse(clock[1]!) : value?.floor();
      var minute = clock != null
          ? int.parse(clock[2]!)
          : ((value ?? 0) % 1 * 60).round();
      if (hour != null && hour <= 24 && minute < 60) {
        used.addAll(['ساعت', raw]);
        // «ساعت 2 و 20 دقیقه»
        final d = seg.indexOf('دقیقه');
        if (d > at + 2) {
          final m = int.tryParse(seg[d - 1]);
          if (m != null && m < 60) {
            minute = m;
            used.addAll([seg[d - 1], 'دقیقه']);
          }
        }
        final evening = _has(seg, [
          'عصر',
          'شب',
          'امشب',
          'بعدازظهر',
          'بعد ازظهر',
          'ظهر',
        ]);
        final morning = _has(seg, ['صبح', 'بامداد']);
        if (evening && hour < 12 && !(hour >= 10 && _has(seg, ['ظهر']))) {
          hour += 12;
        } else if (!morning && !evening && hour < 12) {
          // Nobody means 2 a.m.; and a day is told in order.
          if (hour >= 1 && hour <= 5) {
            hour += 12;
          } else if (previousTime != null &&
              hour * 60 + minute < previousTime!) {
            hour += 12;
          }
        }
        minutes = (hour % 24) * 60 + minute;
        previousTime = minutes;
        used.addAll(['صبح', 'ظهر', 'عصر', 'شب', 'بعدازظهر', 'ازظهر']);
      }
    }

    // ── money ──
    int? amount;
    final currency = seg.indexWhere(
      (x) => x == 'تومان' || x == 'تومن' || x == 'ریال',
    );
    final paidVerb = _has(seg, [
      'خریدم',
      'دادم',
      'خرج کردم',
      'پرداخت کردم',
      'واریز کردم',
    ]);
    final gotVerb = _has(seg, [
      'گرفتم',
      'واریز شد',
      'ریختن',
      'فروختم',
      'حقوق',
      'درآمد',
    ]);
    var amountAt = currency > 0 ? currency - 1 : -1;
    if (amountAt < 0) {
      amountAt = seg.indexWhere((x) => (double.tryParse(x) ?? 0) >= 1000);
    }
    if (amountAt >= 0) {
      var v = double.tryParse(seg[amountAt]);
      if (v != null) {
        if (currency >= 0 && seg[currency] == 'ریال') {
          v /= 10;
        } else if (v < 1000) {
          v *= 1000; // spoken «۲۵۰ تومن»
        }
        amount = v.round();
        used.addAll([seg[amountAt], 'تومان', 'تومن', 'ریال', 'مبلغ']);
      }
    }

    final dated = offset != null || weekday != null || monthDay != null;
    final must = _has(seg, [
      'باید',
      'بدم',
      'بپردازم',
      'پرداخت کنم',
      'واریز کنم',
      'تحویل بدم',
      'تسویه کنم',
      'تمدید کنم',
    ]);
    final due =
        !paidVerb &&
        (_has(seg, [
              'موعد',
              'سررسید',
              'مهلت',
              'ددلاین',
              'قسط',
              'قبض',
              'اجاره',
              'چک',
              'تحویل',
              'تمدید',
              'شهریه',
              'بیمه',
              'بدهی',
              'امتحان',
              'تسویه',
              'عوارض',
              'جریمه',
              'مالیات',
            ]) ||
            // «تا جمعه باید …», «فردا باید ۵۰۰ تومن بدم»
            (dated && must && (seg.contains('تا') || amount != null)));
    final unitAt = seg.indexWhere(_unitWords.containsKey);
    final counted = unitAt > 0 && double.tryParse(seg[unitAt - 1]) != null;
    final wants = _has(seg, [
      'بخرم',
      'بگیرم',
      'لیست خرید',
      'خرید کنم',
      'میخوام',
      'می خوام',
      'لازم دارم',
    ]);

    final VoiceKind kind;
    if (due) {
      kind = VoiceKind.deadline;
    } else if (amount != null) {
      kind = gotVerb && !paidVerb ? VoiceKind.income : VoiceKind.expense;
    } else if (minutes == null &&
        (counted || wants || (shoppingMode && seg.length <= 4))) {
      kind = VoiceKind.shopping;
    } else {
      kind = VoiceKind.activity;
    }

    var quantity = 1.0;
    // «پروژه رو تحویل بدم»: the verb is not part of the name.
    if (kind == VoiceKind.deadline && seg.contains('بدم')) used.add('تحویل');
    var unit = 'piece';
    final drop = {...used};
    String title;
    switch (kind) {
      case VoiceKind.shopping:
        shoppingMode = true;
        if (counted) {
          quantity = double.parse(seg[unitAt - 1]);
          unit = _unitWords[seg[unitAt]]!;
          drop.addAll([seg[unitAt - 1], seg[unitAt]]);
        }
        drop.addAll([
          'بخرم',
          'بگیرم',
          'لیست',
          'خرید',
          'کنم',
          'میخوام',
          'خوام',
          'من',
          'دونه',
        ]);
        title = _title(seg, drop);
      case VoiceKind.expense || VoiceKind.income:
        drop.addAll([
          'رفتم',
          'خریدم',
          'دادم',
          'کردم',
          'خرج',
          'پرداخت',
          'گرفتم',
          'شد',
          'واریز',
          'بابت',
          'پول',
        ]);
        title = _title(seg, drop);
      case VoiceKind.deadline:
        drop.addAll([
          'موعد',
          'باید',
          'بپردازم',
          'پرداخت',
          'واریز',
          'روز',
          'برای',
          'سررسید',
          'مهلت',
          'ددلاین',
          'تا',
          'بدم',
          'دارم',
          'کنم',
        ]);
        title = _title(seg, drop);
      case VoiceKind.activity:
        drop.addAll(['میرم', 'میروم', 'برم', 'دارم', 'میخوام', 'تکرار']);
        if (weekday != null || offset != null) drop.add('روز');
        title = _title(
          seg,
          drop,
        ).replaceAll(RegExp(r'بیدار (میشم|می شم|میشوم|می شوم)'), 'بیدار شدن');
    }
    // A part that only said the day («فردا») has nothing to add.
    if (title.isEmpty && amount == null) continue;

    var category = 'Other';
    if (kind == VoiceKind.expense) {
      for (final e in _categories.entries) {
        if (_has(seg, e.value)) {
          category = e.key;
          break;
        }
      }
    } else if (kind == VoiceKind.income && _has(seg, ['حقوق'])) {
      category = 'Salary';
    }

    items.add(
      VoiceItem(
        kind: kind,
        title: title,
        dayOffset: offset,
        weekday: weekday,
        monthDay: monthDay,
        monthShift: shift,
        month: month,
        minutes: minutes,
        amount: amount,
        quantity: quantity,
        unit: unit,
        category: category,
        repeat: repeat,
        remind: remind,
      ),
    );
  }
  return items;
}

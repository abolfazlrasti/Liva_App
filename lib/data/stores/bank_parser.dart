// Dart port of khsinvoice BankParser: Iranian bank SMS to a toman amount.
class BankSms {
  const BankSms(this.toman, this.income, this.review, this.label);
  final int toman;
  final bool income, review;
  final String label;
}

RegExp _r(String p) => RegExp(p, caseSensitive: false);
RegExp _u(String p) => RegExp(p, unicode: true);

final _otp = _u(
  r'(?<![\p{L}])رمز|کد\s*(تایید|تأیید|ورود|فعال)|[Oo][Nn][Ee].[Tt][Ii][Mm][Ee]|\b[Oo][Tt][Pp]\b|[Vv]erification',
);
final _failed = _r(
  r'ناموفق|انجام\s*نشد|عدم\s*موجودی|موجودی\s*کافی\s*ن|کافی\s*نمی|برگشت\s*خورد|چک\s*برگشتی|دلار|یورو|درهم|USD|EUR|AED',
);
final _noise = _r(
  r'https?://|www\.|قرعه|جشنواره|جایزه|تخفیف|مسابقه|برنده|تبریک|سررسید|مهلت|معوق|یادآوری|لطفا|خواهشمند|اقدام|منقضی|انقضا',
);
final _balanceWord = _r(r'مانده|موجودی');
final _balance = _r(
  r'(?:باقی\s*مانده|مانده|موجودی)[^0-9+\-\n]{0,30}[+\-]?[0-9][0-9,٬./]*[+\-]?[ ]*(?:ریال|تومان|IRR|IRT)?',
);
final _strip = <RegExp>[
  // labelled account / card / tracking numbers
  _r(
    r'(?:(?:از|به)[ ]+)?(?:حساب|سپرده|کارت|شبا|شماره|پیگیری|مرجع|ارجاع|رهگیری|ترمینال|پایانه|شعبه|سند|شناسه|سریال|کد|تلفن)[ ]*(?:شماره|ش)?[ ]*:?[ ]*(?:IR)?[0-9*x][0-9*x.\-/]{2,}(?![0-9*x,٬])(?![ ]*(?:\+|ریال|تومان))',
  ),
  _r(r'(?=[0-9x\-]*\*)[0-9*x][0-9*x\-]{6,22}'),
  // dates and times
  _r(r'[0-9]{4,8}[ ]*[-_][ ]*[0-2]?[0-9]:[0-5][0-9](?::[0-5][0-9])?'),
  _r(r'(?<![0-9,٬])[0-9]{2,4}[/.\-][0-9]{1,2}[/.\-][0-9]{1,2}(?![0-9])'),
  _r(r'[0-2]?[0-9]:[0-5][0-9](?::[0-5][0-9])?'),
  _r(r'(?<![0-9/])[0-9]{1,2}/[0-9]{1,2}(?![0-9/])'),
];
final _amount = _r(
  r'(?<![0-9,٬./*+\-])([+\-]?)([0-9]{1,3}(?:[,٬/.][0-9]{3})+|[0-9]+)(?![0-9]|[,٬/.][0-9])(?:([+\-])(?![0-9]))?[ ]*(ریال|تومان|IRR|IRT)?',
);
final _word = _r(
  r'مبلغ|برداشت|واریز|خرید|انتقال|پرداخت|دریافت|کارمزد|برگشت|استرداد|خودپرداز|پایا|ساتنا|چک|قبض|سود|حقوق|یارانه|قسط|کسر|شارژ|تراکنش',
);
final _debit = _r(r'برداشت|خرید|خودپرداز|کسر');
final _credit = _r(r'واریز|برگشت|بازگشت|استرداد|عودت');
final _weakDebit = _r(r'پرداخت|انتقال|قبض|قسط|کارمزد|شارژ|چک|پایا|ساتنا');
final _weakCredit = _r(r'دریافت|سود|حقوق|یارانه');

String _clean(String body) {
  final out = StringBuffer();
  for (final c in body.runes) {
    if (c >= 0x6F0 && c <= 0x6F9) {
      out.write(c - 0x6F0);
    } else if (c >= 0x660 && c <= 0x669) {
      out.write(c - 0x660);
    } else if (c == 0x64A || c == 0x649) {
      out.write('ی');
    } else if (c == 0x643) {
      out.write('ک');
    } else if (c == 0x200C || c == 0xA0 || c == 9) {
      out.write(' ');
    } else if (c == 0x2212 || c == 0x2013 || c == 0x2014) {
      out.write('-');
    } else if (!(c == 0x640 ||
        c == 13 ||
        c == 0x61C ||
        (c >= 0x200B && c <= 0x200F) ||
        (c >= 0x202A && c <= 0x202E) ||
        (c >= 0x2066 && c <= 0x2069) ||
        c == 0xFEFF)) {
      out.writeCharCode(c);
    }
  }
  return out.toString();
}

/// Null for anything that is not a completed money movement.
BankSms? parseBankSms(String body) {
  final text = _clean(body);
  final hasBalance = _balanceWord.hasMatch(text);
  if (_otp.hasMatch(text) ||
      _failed.hasMatch(text) ||
      (!hasBalance && _noise.hasMatch(text))) {
    return null;
  }

  final event = text.replaceAll(_balance, ' ');
  var work = event;
  for (final pattern in _strip) {
    work = work.replaceAll(pattern, ' ');
  }

  final found = <({int value, String sign, String unit, int score})>[];
  for (final line in work.split('\n')) {
    var end = 0;
    for (final m in _amount.allMatches(line)) {
      final label = line.substring(end, m.start);
      end = m.end;
      final raw = m.group(2)!;
      final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.startsWith('0') ||
          digits.length > 15 ||
          label.contains('کارمزد')) {
        continue;
      }
      final sign = '${m.group(1) ?? ''}${m.group(3) ?? ''}';
      final unit = m.group(4) ?? '';
      final grouped = raw.length != digits.length;
      final worded = _word.hasMatch(label);
      if (!(worded ||
          label.trimRight().endsWith(':') ||
          sign.isNotEmpty ||
          unit.isNotEmpty ||
          (grouped && line.trim() == m.group(0)!.trim()))) {
        continue;
      }
      final score =
          (label.contains('مبلغ') ? 4 : 0) +
          (worded ? 3 : 0) +
          (sign.isNotEmpty ? 2 : 0) +
          (unit.isNotEmpty ? 2 : 0) +
          (grouped ? 1 : 0);
      found.add((
        value: int.parse(digits),
        sign: sign,
        unit: unit,
        score: score,
      ));
    }
  }
  if (found.isEmpty) return null;
  final best = found.reduce((a, b) => b.score > a.score ? b : a);

  int at(RegExp r) => r.firstMatch(event)?.start ?? -1;
  bool? income;
  if (best.sign.startsWith('-')) {
    income = false;
  } else if (best.sign.startsWith('+')) {
    income = true;
  } else {
    for (final (out, into) in [(_debit, _credit), (_weakDebit, _weakCredit)]) {
      final d = at(out), c = at(into);
      if (d < 0 && c < 0) continue;
      income = d < 0 || (c >= 0 && c < d);
      break;
    }
  }
  if (income == null) return null;

  final toman =
      best.unit == 'تومان' ||
      best.unit.toUpperCase() == 'IRT' ||
      (best.unit.isEmpty && text.contains('تومان') && !text.contains('ریال'));
  final amount = toman ? best.value : best.value ~/ 10;
  if (amount <= 0) return null;
  final review = found.any(
    (f) => f.score == best.score && f.value != best.value,
  );
  final label = _word
      .allMatches(event)
      .map((m) => m.group(0)!)
      .firstWhere((w) => w != 'مبلغ', orElse: () => '');
  return BankSms(amount, income, review, label);
}

/// The bank named inside the message, if any.
String? bankName(String body) {
  final text = _clean(body);
  final head = text.trim().split('\n').first.trim();
  const names = [
    'بلو',
    'ملی',
    'ملت',
    'صادرات',
    'تجارت',
    'سپه',
    'رسالت',
    'پاسارگاد',
    'سامان',
    'پارسیان',
    'مهر ایران',
    'کشاورزی',
    'مسکن',
    'رفاه',
    'آینده',
    'شهر',
    'اقتصاد نوین',
    'سینا',
    'دی',
    'ایران زمین',
    'کارآفرین',
    'گردشگری',
    'پست بانک',
  ];
  for (final n in names) {
    if (head == n ||
        text.contains('بانک $n') ||
        (n == 'بلو' &&
            RegExp(
              r'(^|\n)\s*(بلو|blu)\b',
              caseSensitive: false,
            ).hasMatch(text))) {
      return n == 'بلو' || n == 'پست بانک' ? n : 'بانک $n';
    }
  }
  return text.contains('قرض الحسنه مهر') ? 'بانک مهر ایران' : null;
}

import 'package:material_ui/material_ui.dart';

import '../../data/stores/money_store.dart';
import '../../core/l10n/strings.dart';
import '../../core/settings/app_settings.dart';
import '../../core/theme/palette.dart';

/// ───────────── رنگ‌ها و متن ─────────────
class C {
  static Color get bg => P.bg;
  static Color get surface => P.surface;
  static Color get raised => P.raised;
  static Color get line => P.line;
  static Color get border => P.ov(0.08);
  static Color get text => P.text;
  static Color get muted => P.textSec; // متن ثانویه
  static Color get dim => P.textDim; // متن کم‌رنگ
  static const blue = Color(0xFF2585F5);
  static const green = Color(0xFF64D9A0);
  static const red = Color(0xFFFF7777);
}

TextStyle t(double size, {FontWeight w = FontWeight.w400, Color? color}) =>
    TextStyle(
      fontFamily: AppSettings.instance.isFa ? 'Vazirmatn' : 'inter',
      fontSize: size,
      fontWeight: w,
      color: color ?? C.text,
      height: 1.4,
    );

/// ───────────── Numbers (follow the app language) ─────────────
String fa(Object v) => numText(v);

String grouped(num v) {
  final text = v.round().abs().toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => AppSettings.instance.isFa ? '٬' : ',',
  );
  return numText(text);
}

String toman(num v) => '${v < 0 ? '−' : ''}${grouped(v)} ${tr('toman')}';

double? parseAmount(String value) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  var s = value;
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(fa[i], '$i').replaceAll(ar[i], '$i');
  }
  return double.tryParse(s.replaceAll(RegExp(r'[,٬\s]'), ''));
}

/// ───────────── نوع و دسته‌بندی ─────────────

extension KindX on Kind {
  String get label => tr(const ['k_income', 'k_expense', 'k_saving'][index]);
  Color get color => const [C.green, C.red, C.blue][index];
}

class Cat {
  final String key;
  final IconData icon;
  const Cat(this.key, this.icon);

  /// Name in the current app language.
  String get label => tr('cat_${key.replaceAll(' ', '_')}');
}

const categories = <Kind, List<Cat>>{
  Kind.income: [
    Cat('Salary', Icons.work_outline_rounded),
    Cat('Freelance', Icons.laptop_rounded),
    Cat('Business', Icons.store_outlined),
    Cat('Investment profit', Icons.trending_up_rounded),
    Cat('Gift', Icons.card_giftcard_rounded),
    Cat('Other', Icons.more_horiz_rounded),
  ],
  Kind.expense: [
    Cat('Rent', Icons.home_outlined),
    Cat('Groceries', Icons.shopping_basket_outlined),
    Cat('Transport', Icons.directions_car_outlined),
    Cat('Bills', Icons.receipt_long_outlined),
    Cat('Health', Icons.favorite_border_rounded),
    Cat('Installment', Icons.event_repeat_rounded),
    Cat('Education', Icons.school_outlined),
    Cat('Shopping', Icons.shopping_bag_outlined),
    Cat('Eating out', Icons.restaurant_outlined),
    Cat('Entertainment', Icons.movie_outlined),
    Cat('Subscriptions', Icons.subscriptions_outlined),
    Cat('Other', Icons.more_horiz_rounded),
  ],
  Kind.saving: [
    Cat('Investment', Icons.trending_up_rounded),
    Cat('Emergency fund', Icons.shield_outlined),
    Cat('General savings', Icons.savings_outlined),
    Cat('Goal', Icons.flag_outlined),
  ],
};

// کلیدهایی که فرم قدیمی AddPage می‌نوشت → دستهٔ جدید
const _legacy = {
  'housing': 'Rent',
  'salary': 'Salary',
  's_general': 'General savings',
  'food': 'Groceries',
  'groceries': 'Groceries',
  'transport': 'Transport',
  'health': 'Health',
  'bills': 'Bills',
  'shopping': 'Shopping',
  'education': 'Education',
  'entertainment': 'Entertainment',
  'savings': 'General savings',
};

/// دستهٔ نمایشی یک تراکنش؛ کلید ناشناخته به «سایر» می‌رود تا متن انگلیسی خام دیده نشود.
Cat catOf(Kind kind, String key) {
  final list = categories[kind]!;
  final k = _legacy[key.toLowerCase()] ?? key;
  return list.firstWhere(
    (c) => c.key == k,
    orElse: () => kind == Kind.saving ? list[2] : list.last,
  );
}

/// ───────────── ویجت‌های مشترک ─────────────
/// چیپ‌های انتخاب، دقیقاً هم‌سبک فیلترهای Daily و Deadline.
class Segmented extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<Color>? dots; // نقطهٔ رنگی کوچک کنار برچسب (اختیاری)
  final Color? idle;

  const Segmented({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.dots,
    this.idle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                height: 38,
                decoration: BoxDecoration(
                  color: i == index ? P.text : (idle ?? C.surface),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (dots != null) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(color: dots![i], borderRadius: BorderRadius.circular(2)),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(labels[i], style: t(12.5, w: FontWeight.w600, color: i == index ? P.onAccent : C.text)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class Panel extends StatelessWidget {
  final Widget child;
  const Panel({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: C.border),
        ),
        child: child,
      );
}
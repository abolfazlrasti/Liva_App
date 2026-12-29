import 'package:material_ui/material_ui.dart';

import '../../core/calendar/liva_calendar.dart';

import '../../data/stores/money_store.dart' show Kind, MoneyStore, Tx;

/// صفحهٔ Money بعد از هر ذخیره این را زیاد می‌کند تا داشبورد خلاصهٔ مالی را دوباره بخواند.
/// (Daily و Deadline خودشان ChangeNotifier هستند و به این نیازی ندارند.)
final dashboardRefresh = ValueNotifier<int>(0);

class DashFinance {
  final double balance, income, expense; // income / expense = ماه جاری
  final List<Tx> recent;
  const DashFinance(this.balance, this.income, this.expense, this.recent);
  bool get isEmpty => recent.isEmpty;
}

Future<DashFinance> loadDashFinance() async {
  final all = await MoneyStore().load();
  final now = Jalali.now();
  final month = all.where(
    (x) => x.jalali.year == now.year && x.jalali.month == now.month,
  );
  double sum(Iterable<Tx> l, Kind k) =>
      l.where((x) => x.kind == k).fold(0.0, (s, x) => s + x.amount);
  final recent = [...all]..sort((a, b) => b.date.compareTo(a.date));
  return DashFinance(
    sum(all, Kind.income) - sum(all, Kind.expense) - sum(all, Kind.saving),
    sum(month, Kind.income),
    sum(month, Kind.expense),
    recent.take(3).toList(),
  );
}

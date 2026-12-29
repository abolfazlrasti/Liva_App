import '../../core/calendar/liva_calendar.dart';
import '../../core/settings/app_settings.dart';
import '../storage/app_storage.dart';
import 'deadline_store.dart';
import 'money_store.dart';

String debtText(String fa, String en) => AppSettings.instance.isFa ? fa : en;

/// A bank loan or a personal debt. Only the terms are stored: what has been
/// paid, what is left and the next due date come from the transactions.
class Debt {
  Debt({
    required this.id,
    required this.name,
    required this.lender,
    required this.isLoan,
    required this.total,
    required this.installment,
    required this.prepaid,
    required this.firstDue,
    this.every = 1,
    this.receipts = const [],
  });

  final String id, name, lender;
  final bool isLoan;

  /// Toman. [installment] equals [total] for a single payment; [prepaid] is
  /// what was paid before the debt was added here.
  final int total, installment, prepaid;
  final Jalali firstDue;

  /// Months between payments, and saved receipt image paths.
  final int every;
  final List<String> receipts;

  /// [d] moved by [months] (may be negative), clamped to the month's length.
  static Jalali shift(Jalali d, int months) {
    final m = d.month - 1 + months;
    final year = d.year + (m / 12).floor();
    final month = m % 12 + 1;
    final last = Jalali(year, month, 1).monthLength;
    return Jalali(year, month, d.day > last ? last : d.day);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lender': lender,
    'loan': isLoan,
    'total': total,
    'inst': installment,
    'pre': prepaid,
    'every': every,
    'receipts': receipts,
    'due': [firstDue.year, firstDue.month, firstDue.day],
  };

  factory Debt.fromJson(Map<String, dynamic> j) {
    final d = j['due'] as List;
    return Debt(
      id: j['id'] as String,
      name: j['name'] as String,
      lender: j['lender'] as String? ?? '',
      isLoan: j['loan'] as bool? ?? true,
      total: j['total'] as int,
      installment: j['inst'] as int,
      prepaid: j['pre'] as int? ?? 0,
      every: j['every'] as int? ?? 1,
      receipts: (j['receipts'] as List? ?? []).cast<String>(),
      firstDue: Jalali(d[0] as int, d[1] as int, d[2] as int),
    );
  }
}

class DebtState {
  DebtState(this.debt, this.payments);
  final Debt debt;
  final List<Tx> payments;

  bool get recurring => debt.total == 0;
  int get paid =>
      (debt.prepaid + payments.fold<double>(0, (s, t) => s + t.amount).round())
          .clamp(0, debt.total);
  int get left => debt.total - paid;
  double get progress => debt.total == 0 ? 0 : paid / debt.total;
  bool get finished => !recurring && left <= 0;
  int get nextAmount =>
      !recurring && left < debt.installment ? left : debt.installment;

  /// The first due date moved one period forward per recorded payment.
  Jalali get nextDue => Debt.shift(debt.firstDue, payments.length * debt.every);
}

abstract final class DebtStore {
  static final MoneyStore _money = MoneyStore();

  static Future<List<DebtState>> load() async {
    final tx = await _money.load();
    return [
      for (final j in await _money.loadDebts())
        DebtState(Debt.fromJson(j), [
          for (final t in tx)
            if (t.link == j['id']) t,
        ]),
    ];
  }

  static Future<void> add(Debt debt) async {
    await _money.saveDebts([...await _money.loadDebts(), debt.toJson()]);
    await sync();
  }

  static Future<void> update(Debt debt) async {
    final list = await _money.loadDebts();
    final i = list.indexWhere((j) => j['id'] == debt.id);
    if (i < 0) return;
    list[i] = debt.toJson();
    await _money.saveDebts(list);
    await sync();
  }

  static Future<void> remove(String id) async {
    final list = await _money.loadDebts()
      ..removeWhere((j) => j['id'] == id);
    await _money.saveDebts(list);
    await sync();
  }

  /// Records the next installment as an expense.
  static Future<void> pay(String id) async {
    final states = await load();
    final match = states.where((s) => s.debt.id == id && !s.finished);
    if (match.isEmpty) return;
    final state = match.first;
    final now = DateTime.now();
    await _money.save([
      ...await _money.load(),
      Tx(
        id: now.microsecondsSinceEpoch.toString(),
        kind: Kind.expense,
        category: state.recurring ? 'Subscriptions' : 'Installment',
        title: state.debt.name,
        amount: state.nextAmount.toDouble(),
        date: now,
        link: id,
      ),
    ]);
    AppStorage.revision.value++; // open screens reload
  }

  /// Keeps one deadline per unfinished debt, showing its next installment.
  static Future<void> sync() async {
    final states = await load();
    await DeadlineStore.instance.load();
    DeadlineStore.instance.syncDebts([
      for (final s in states)
        if (!s.finished)
          Deadline(
            id: 'debt_${s.debt.id}',
            title: s.debt.name,
            category: s.recurring
                ? debtText('اشتراک', 'Subscription')
                : s.debt.isLoan
                ? debtText('وام', 'Loan')
                : debtText('بدهی', 'Debt'),
            date: s.nextDue,
            amount: s.nextAmount,
            note: s.debt.lender,
          ),
    ]);
  }
}

import 'package:flutter/foundation.dart';

import 'models.dart';
import 'reminders.dart';
import 'storage/bill_repository.dart';

class PaymentReceipt {
  const PaymentReceipt(this.before, this.payment, this.nextCycle);
  final Bill before;
  final Payment payment;
  final Bill? nextCycle;
}

class DeletedBill {
  const DeletedBill(this.bill, this.index);
  final Bill bill;
  final int index;
}

class MonthSummary {
  const MonthSummary(this.bills, this.totalDue, this.paid, this.remaining);
  final List<Bill> bills;
  final int totalDue;

  /// Actual recorded payments for this month's bills.
  final int paid;

  /// Estimates of unpaid bills.
  final int remaining;
  int get settled => bills.where((b) => b.isPaid).length;
  double get progress => totalDue == 0 ? 0 : (totalDue - remaining) / totalDue;
}

/// Business rules and the single source of truth for one signed-in account.
/// State changes only after storage has saved successfully.
class BillStore extends ChangeNotifier {
  BillStore({
    required this.repository,
    required this.reminders,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final BillRepository repository;
  final Reminders reminders;
  final DateTime Function() _clock;

  String? _owner;
  bool _loading = false;
  List<Bill> _bills = const [];
  List<Payment> _payments = const [];

  String? get owner => _owner;
  bool get loading => _loading;
  DateTime get now => _clock();
  DateTime get today => dateOnly(now);
  List<Bill> get bills => List.unmodifiable(_bills);
  List<Payment> get payments => List.unmodifiable(_payments);

  Bill? billById(String id) {
    for (final bill in _bills) {
      if (bill.id == id) return bill;
    }
    return null;
  }

  Future<void> open(String owner, {bool seedSamples = false}) async {
    if (_owner == owner) return;
    _owner = owner;
    _loading = true;
    _bills = const [];
    _payments = const [];
    notifyListeners();
    var data = await repository.load(owner);
    if (_owner != owner) return;
    if (seedSamples && data.bills.isEmpty && data.payments.isEmpty) {
      data = sampleData(today);
      await repository.replaceAll(owner, data.bills, data.payments);
    }
    _bills = data.bills;
    _payments = data.payments;
    _loading = false;
    notifyListeners();
    await rescheduleAll();
  }

  Future<void> rescheduleAll() async {
    await reminders.cancelAll();
    for (final bill in _bills) {
      await reminders.schedule(bill, now);
    }
  }

  /// Signing out removes this account's data from memory and its reminders.
  Future<void> close() async {
    await reminders.cancelAll();
    _owner = null;
    _bills = const [];
    _payments = const [];
    notifyListeners();
  }

  /// Permanently removes [owner]'s saved bills, payments, and reminders.
  Future<void> clearAccountData([String? owner]) async {
    final target = owner ?? _owner;
    if (target != null) {
      await repository.replaceAll(target, const [], const []);
    }
    await close();
  }

  Future<void> _commit(List<Bill> bills, List<Payment> payments) async {
    final owner = _owner;
    if (owner == null) throw StateError('Sign in first.');
    await repository.replaceAll(owner, bills, payments);
    _bills = bills;
    _payments = payments;
    notifyListeners();
  }

  Future<void> saveBill(Bill bill) async {
    final index = _bills.indexWhere((b) => b.id == bill.id);
    final next = List.of(_bills);
    if (index < 0) {
      next.add(bill);
    } else {
      next[index] = bill;
    }
    await _commit(next, _payments);
    await reminders.schedule(bill, now);
  }

  Future<DeletedBill> deleteBill(Bill bill) async {
    final index = _bills.indexWhere((b) => b.id == bill.id);
    final next = List.of(_bills)..removeAt(index);
    await _commit(next, _payments);
    await reminders.cancel(bill);
    return DeletedBill(bill, index);
  }

  Future<void> restoreBill(DeletedBill deleted) async {
    if (billById(deleted.bill.id) != null) return;
    final next = List.of(_bills)
      ..insert(deleted.index.clamp(0, _bills.length), deleted.bill);
    await _commit(next, _payments);
    await reminders.schedule(deleted.bill, now);
  }

  /// Records a payment made outside BaiBills, settles the cycle, and creates
  /// next month's cycle for repeating bills, in one save.
  Future<PaymentReceipt> recordPayment(
    Bill bill, {
    required int amountCentavos,
    required DateTime paidOn,
    required String method,
  }) async {
    final current = billById(bill.id);
    if (current == null) throw StateError('This bill no longer exists.');
    if (current.isPaid) throw StateError('This bill is already paid.');
    final payment = Payment(
      id: newId(),
      billId: current.id,
      name: current.name,
      category: current.category,
      amountCentavos: amountCentavos,
      paidOn: dateOnly(paidOn),
      method: method,
      createdAt: now,
    );
    final hasLater = _bills.any(
      (b) =>
          b.seriesId == current.seriesId &&
          b.id != current.id &&
          b.dueDate.isAfter(current.dueDate),
    );
    final nextCycle = hasLater ? null : current.nextCycle();
    final bills = [
      for (final b in _bills)
        b.id == current.id ? current.copyWith(paymentId: payment.id) : b,
      ?nextCycle,
    ];
    await _commit(bills, [..._payments, payment]);
    await reminders.cancel(current);
    if (nextCycle != null) await reminders.schedule(nextCycle, now);
    return PaymentReceipt(current, payment, nextCycle);
  }

  Future<void> undoPayment(PaymentReceipt receipt) async {
    final next = receipt.nextCycle;
    final bills = [
      for (final b in _bills)
        if (b.id == receipt.before.id)
          receipt.before
        else if (next == null || b.id != next.id || b.isPaid)
          b,
    ];
    final payments = [
      for (final p in _payments)
        if (p.id != receipt.payment.id) p,
    ];
    await _commit(bills, payments);
    if (next != null) await reminders.cancel(next);
    await reminders.schedule(receipt.before, now);
  }

  MonthSummary month(DateTime month) {
    final bills =
        _bills
            .where(
              (b) =>
                  b.dueDate.year == month.year &&
                  b.dueDate.month == month.month,
            )
            .toList()
          ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final ids = {for (final b in bills) b.id};
    final paid = _payments
        .where((p) => ids.contains(p.billId))
        .fold(0, (sum, p) => sum + p.amountCentavos);
    final total = bills.fold(0, (sum, b) => sum + b.amountCentavos);
    final remaining = bills
        .where((b) => !b.isPaid)
        .fold(0, (sum, b) => sum + b.amountCentavos);
    return MonthSummary(bills, total, paid, remaining);
  }

  List<Bill> get unpaid =>
      _bills.where((b) => !b.isPaid).toList()
        ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

  List<Bill> get overdue =>
      unpaid.where((b) => dueState(b, today) == DueState.overdue).toList();

  List<Bill> get dueThisWeek =>
      unpaid.where((b) => dueState(b, today) == DueState.soon).toList();
}

BillData sampleData(DateTime today) {
  Bill bill(String name, String category, int pesos, int offset) {
    final due = today.add(Duration(days: offset));
    return Bill(
      id: newId(),
      seriesId: newId(),
      name: name,
      category: category,
      amountCentavos: pesos * 100,
      dueDate: due,
      repeatMonthly: true,
      anchorDay: due.day,
      reminderEnabled: true,
      reminderDays: 3,
      reminderMinutes: 8 * 60,
    );
  }

  final paidBill = bill('Converge', 'Internet', 1500, -12);
  final payment = Payment(
    id: newId(),
    billId: paidBill.id,
    name: paidBill.name,
    category: paidBill.category,
    amountCentavos: 1500 * 100,
    paidOn: today.subtract(const Duration(days: 13)),
    method: 'E-wallet',
    createdAt: today,
  );
  return BillData(
    [
      bill('Davao Light', 'Electricity', 2840, -2),
      bill('Water bill', 'Water', 460, 1),
      bill('Home Fiber', 'Internet', 1699, 3),
      bill('Apartment rent', 'Rent', 8500, 9),
      paidBill.copyWith(paymentId: payment.id),
    ],
    [payment],
  );
}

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
  double get progress =>
      totalDue == 0 ? 0 : ((totalDue - remaining) / totalDue).clamp(0.0, 1.0);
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
  String? _error;
  List<Bill> _bills = const [];
  List<Payment> _payments = const [];
  int _rev = 0;

  DateTime? _cacheDay;
  int _cacheRev = -1;
  List<Bill> _unpaidCache = const [];
  List<Bill> _overdueCache = const [];
  List<Bill> _dueThisWeekCache = const [];
  int _monthCacheRev = -1;
  final Map<int, MonthSummary> _monthCache = {};

  String? get owner => _owner;
  bool get loading => _loading;
  String? get error => _error;
  DateTime get now => _clock();
  DateTime get today => dateOnly(now);
  List<Bill> get bills => _bills;
  List<Payment> get payments => _payments;

  Bill? billById(String id) {
    for (final bill in _bills) {
      if (bill.id == id) return bill;
    }
    return null;
  }

  /// Returns an existing different bill with the same name and due date.
  Bill? findDuplicate(Bill candidate) {
    final targetName = candidate.name.trim().toLowerCase();
    if (targetName.isEmpty) return null;
    final targetDate = dateKey(candidate.dueDate);
    for (final b in _bills) {
      if (b.id != candidate.id &&
          b.name.trim().toLowerCase() == targetName &&
          dateKey(b.dueDate) == targetDate) {
        return b;
      }
    }
    return null;
  }

  Future<void> open(String owner, {bool seedSamples = false}) async {
    if (_owner == owner && _error == null) return;
    _owner = owner;
    _loading = true;
    _error = null;
    _bills = const [];
    _payments = const [];
    notifyListeners();
    try {
      var data = await repository.load(owner);
      if (_owner != owner) return;
      if (seedSamples && data.bills.isEmpty && data.payments.isEmpty) {
        data = sampleData(today);
        await repository.replaceAll(owner, data.bills, data.payments);
      }
      _bills = List.unmodifiable(data.bills);
      _payments = List.unmodifiable(data.payments);
      _invalidateCache();
    } catch (error) {
      if (_owner != owner) return;
      _error = 'Could not load your saved bills. Please try again.';
      debugPrint('BaiBills load error: $error');
    } finally {
      if (_owner == owner) {
        _loading = false;
        notifyListeners();
      }
    }
    if (_owner == owner && _error == null) {
      await rescheduleAll();
    }
  }

  Future<void> _safely(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      debugPrint('BaiBills reminder error: $error');
    }
  }

  Future<void> rescheduleAll() async {
    await _safely(reminders.cancelAll);
    await _safely(() => reminders.scheduleBatch(_bills, now));
  }

  /// Signing out removes this account's data from memory and its reminders.
  Future<void> close() async {
    await _safely(reminders.cancelAll);
    _owner = null;
    _loading = false;
    _error = null;
    _bills = const [];
    _payments = const [];
    _invalidateCache();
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

  void _invalidateCache() {
    _rev++;
    _cacheRev = -1;
    _monthCacheRev = -1;
    _monthCache.clear();
  }

  void _applyState(List<Bill> bills, List<Payment> payments) {
    _bills = List.unmodifiable(bills);
    _payments = List.unmodifiable(payments);
    _invalidateCache();
    notifyListeners();
  }

  String _requireOwner() {
    final owner = _owner;
    if (owner == null) throw StateError('Sign in first.');
    return owner;
  }

  Future<void> saveBill(Bill bill) async {
    final owner = _requireOwner();
    if (findDuplicate(bill) != null) {
      throw StateError(
        '${bill.name.trim()} on ${shortDate(bill.dueDate)} already exists.',
      );
    }
    final index = _bills.indexWhere((b) => b.id == bill.id);
    final next = List.of(_bills);
    if (index < 0) {
      next.add(bill);
    } else {
      next[index] = bill;
    }
    await repository.saveBill(owner, bill, next, _payments);
    _applyState(next, _payments);
    await _safely(() => reminders.schedule(bill, now));
  }

  Future<DeletedBill> deleteBill(Bill bill) async {
    final owner = _requireOwner();
    final index = _bills.indexWhere((b) => b.id == bill.id);
    if (index < 0) throw StateError('This bill no longer exists.');
    final next = List.of(_bills)..removeAt(index);
    await repository.deleteBill(owner, bill.id, next, _payments);
    _applyState(next, _payments);
    await _safely(() => reminders.cancel(bill));
    return DeletedBill(bill, index);
  }

  Future<void> restoreBill(DeletedBill deleted) async {
    final owner = _requireOwner();
    if (billById(deleted.bill.id) != null) return;
    if (findDuplicate(deleted.bill) != null) {
      throw StateError(
        '${deleted.bill.name} on ${shortDate(deleted.bill.dueDate)} was already re-added.',
      );
    }
    final next = List.of(_bills)
      ..insert(deleted.index.clamp(0, _bills.length), deleted.bill);
    await repository.saveBill(owner, deleted.bill, next, _payments);
    _applyState(next, _payments);
    await _safely(() => reminders.schedule(deleted.bill, now));
  }

  /// Records a payment made outside BaiBills, settles the cycle, and creates
  /// next month's cycle for repeating bills, in one save.
  Future<PaymentReceipt> recordPayment(
    Bill bill, {
    required int amountCentavos,
    required DateTime paidOn,
    required String method,
  }) async {
    final owner = _requireOwner();
    final current = billById(bill.id);
    if (current == null) throw StateError('This bill no longer exists.');
    if (current.isPaid || _payments.any((p) => p.billId == current.id)) {
      throw StateError('This bill already has a recorded payment.');
    }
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
    final paidBill = current.copyWith(paymentId: payment.id);
    final bills = [
      for (final b in _bills) b.id == current.id ? paidBill : b,
      ?nextCycle,
    ];
    final payments = [..._payments, payment];
    await repository.recordPayment(
      owner,
      paidBill,
      payment,
      nextCycle,
      bills,
      payments,
    );
    _applyState(bills, payments);
    await _safely(() => reminders.cancel(current));
    if (nextCycle != null) {
      await _safely(() => reminders.schedule(nextCycle, now));
    }
    return PaymentReceipt(current, payment, nextCycle);
  }

  Future<void> undoPayment(PaymentReceipt receipt) async {
    final owner = _requireOwner();
    if (!_payments.any((p) => p.id == receipt.payment.id)) return;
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
    await repository.undoPayment(
      owner,
      receipt.before,
      receipt.payment.id,
      next?.id,
      bills,
      payments,
    );
    _applyState(bills, payments);
    if (next != null) await _safely(() => reminders.cancel(next));
    await _safely(() => reminders.schedule(receipt.before, now));
  }

  MonthSummary month(DateTime month) {
    if (_monthCacheRev != _rev) {
      _monthCache.clear();
      _monthCacheRev = _rev;
    }
    final key = month.year * 12 + month.month;
    final cached = _monthCache[key];
    if (cached != null) return cached;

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
    var total = 0;
    var remaining = 0;
    for (final b in bills) {
      total += b.amountCentavos;
      if (!b.isPaid) remaining += b.amountCentavos;
    }
    final summary = MonthSummary(
      List.unmodifiable(bills),
      total,
      paid,
      remaining,
    );
    _monthCache[key] = summary;
    return summary;
  }

  void _ensureDueCaches() {
    final day = today;
    if (_cacheRev == _rev && _cacheDay == day) return;
    final unpaid = <Bill>[];
    for (final b in _bills) {
      if (!b.isPaid) unpaid.add(b);
    }
    unpaid.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final overdue = <Bill>[];
    final soon = <Bill>[];
    for (final b in unpaid) {
      switch (dueState(b, day)) {
        case DueState.overdue:
          overdue.add(b);
        case DueState.soon:
          soon.add(b);
        case DueState.later:
        case DueState.paid:
          break;
      }
    }
    _unpaidCache = List.unmodifiable(unpaid);
    _overdueCache = List.unmodifiable(overdue);
    _dueThisWeekCache = List.unmodifiable(soon);
    _cacheDay = day;
    _cacheRev = _rev;
  }

  List<Bill> get unpaid {
    _ensureDueCaches();
    return _unpaidCache;
  }

  List<Bill> get overdue {
    _ensureDueCaches();
    return _overdueCache;
  }

  List<Bill> get dueThisWeek {
    _ensureDueCaches();
    return _dueThisWeekCache;
  }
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

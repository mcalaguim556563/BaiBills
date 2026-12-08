import 'package:bai_bills/src/bill_store.dart';
import 'package:bai_bills/src/models.dart';
import 'package:bai_bills/src/reminders.dart';
import 'package:bai_bills/src/storage/bill_repository.dart';
import 'package:flutter_test/flutter_test.dart';

Bill makeBill({
  String name = 'Rent',
  DateTime? due,
  bool repeat = true,
  int pesos = 8500,
}) {
  final d = due ?? DateTime(2026, 1, 31);
  return Bill(
    id: newId(),
    seriesId: newId(),
    name: name,
    category: 'Rent',
    amountCentavos: pesos * 100,
    dueDate: d,
    repeatMonthly: repeat,
    anchorDay: d.day,
    reminderEnabled: true,
    reminderDays: 3,
    reminderMinutes: 480,
  );
}

class SpyReminders extends NoopReminders {
  final scheduled = <String>[];
  final cancelled = <String>[];
  int cancelAllCount = 0;
  @override
  Future<void> schedule(Bill bill, DateTime now) async =>
      scheduled.add(bill.id);
  @override
  Future<void> cancel(Bill bill) async => cancelled.add(bill.id);
  @override
  Future<void> cancelAll() async => cancelAllCount++;
}

void main() {
  test('monthly dates clamp to short months and return to the anchor day', () {
    expect(addMonthClamped(DateTime(2026, 1, 31), 31), DateTime(2026, 2, 28));
    expect(addMonthClamped(DateTime(2028, 1, 31), 31), DateTime(2028, 2, 29));
    expect(addMonthClamped(DateTime(2026, 2, 28), 31), DateTime(2026, 3, 31));
    expect(addMonthClamped(DateTime(2026, 12, 15), 15), DateTime(2027, 1, 15));
  });

  test('peso parsing and formatting use exact centavos', () {
    expect(parseCentavos('2,840.5'), 284050);
    expect(parseCentavos('₱ 460'), 46000);
    expect(parseCentavos('0'), isNull);
    expect(parseCentavos('-5'), isNull);
    expect(parseCentavos('1.234'), isNull);
    expect(parseCentavos('abc'), isNull);
    expect(peso(284050), '₱2,840.50');
    expect(peso(1349900), '₱13,499');
    expect(amountInput(284000), '2840');
    expect(amountInput(283050), '2830.50');
  });

  test('reminder time respects lead days, time of day, and paid state', () {
    final bill = makeBill(due: DateTime(2026, 6, 10));
    final now = DateTime(2026, 6, 1);
    expect(reminderTime(bill, now), DateTime(2026, 6, 7, 8));
    expect(reminderTime(bill, DateTime(2026, 6, 8)), isNull);
    expect(reminderTime(bill.copyWith(paymentId: 'x'), now), isNull);
    expect(reminderTitle(bill), 'Upcoming bill: Rent');
    expect(
      reminderBody(bill),
      '₱8,500 is due in 3 days (Jun 10). Tap to view or record your payment.',
    );
  });

  test(
    'payment settles the cycle, creates the next one, and undo reverts',
    () async {
      final repo = MemoryBillRepository();
      final reminders = SpyReminders();
      final store = BillStore(
        repository: repo,
        reminders: reminders,
        clock: () => DateTime(2026, 1, 20),
      );
      await store.open('alice');
      final bill = makeBill();
      await store.saveBill(bill);

      final receipt = await store.recordPayment(
        bill,
        amountCentavos: 840000,
        paidOn: DateTime(2026, 1, 20),
        method: 'Bank',
      );
      expect(store.billById(bill.id)!.isPaid, isTrue);
      expect(receipt.nextCycle!.dueDate, DateTime(2026, 2, 28));
      expect(store.bills, hasLength(2));
      expect(store.payments.single.amountCentavos, 840000);
      expect(reminders.cancelled, contains(bill.id));
      expect(store.month(DateTime(2026, 1)).paid, 840000);
      expect(store.month(DateTime(2026, 1)).remaining, 0);
      await expectLater(
        store.recordPayment(
          store.billById(bill.id)!,
          amountCentavos: 1,
          paidOn: DateTime(2026, 1, 20),
          method: 'Cash',
        ),
        throwsStateError,
      );

      await store.undoPayment(receipt);
      expect(store.bills.single.isPaid, isFalse);
      expect(store.payments, isEmpty);

      // Persisted: a fresh store reading the same storage sees the same state.
      final reopened = BillStore(repository: repo, reminders: NoopReminders());
      await reopened.open('alice');
      expect(reopened.bills.single.id, bill.id);
    },
  );

  test(
    'payment history keeps its snapshot after the bill is renamed',
    () async {
      final store = BillStore(
        repository: MemoryBillRepository(),
        reminders: NoopReminders(),
        clock: () => DateTime(2026, 1, 20),
      );
      await store.open('alice');
      final bill = makeBill(repeat: false);
      await store.saveBill(bill);
      await store.recordPayment(
        bill,
        amountCentavos: 100,
        paidOn: DateTime(2026, 1, 20),
        method: 'Cash',
      );
      await store.saveBill(store.billById(bill.id)!.copyWith(name: 'Condo'));
      expect(store.payments.single.name, 'Rent');
      expect(store.bills, hasLength(1), reason: 'one-time bills do not repeat');
    },
  );

  test(
    'accounts are isolated and sign-out clears memory and reminders',
    () async {
      final repo = MemoryBillRepository();
      final reminders = SpyReminders();
      final store = BillStore(repository: repo, reminders: reminders);
      await store.open('alice');
      await store.saveBill(makeBill(name: 'Alice rent'));
      await store.close();
      expect(store.bills, isEmpty);
      expect(reminders.cancelAllCount, greaterThanOrEqualTo(2));

      await store.open('bob');
      expect(store.bills, isEmpty);
      await store.close();
      await store.open('alice');
      expect(store.bills.single.name, 'Alice rent');
    },
  );

  test('a failed save leaves state unchanged', () async {
    final store = BillStore(
      repository: _FailingRepository(),
      reminders: NoopReminders(),
    );
    await store.open('alice');
    await expectLater(store.saveBill(makeBill()), throwsStateError);
    expect(store.bills, isEmpty);
  });

  test('clearAccountData wipes only the target account', () async {
    final repo = MemoryBillRepository();
    final reminders = SpyReminders();
    final store = BillStore(repository: repo, reminders: reminders);
    await store.open('alice');
    await store.saveBill(makeBill(name: 'Alice rent'));
    await store.close();

    await store.open('bob');
    await store.saveBill(makeBill(name: 'Bob rent'));
    await store.clearAccountData();
    expect(store.bills, isEmpty);
    expect((await repo.load('bob')).bills, isEmpty);
    expect((await repo.load('alice')).bills.single.name, 'Alice rent');
  });

  test(
    'deleteBill rejects missing bills and reminder failures do not block saves',
    () async {
      final store = BillStore(
        repository: MemoryBillRepository(),
        reminders: _ThrowingReminders(),
      );
      await store.open('alice');
      final bill = makeBill(name: 'Internet');
      await store.saveBill(bill);
      expect(store.bills.single.name, 'Internet');

      await store.deleteBill(bill);
      expect(store.bills, isEmpty);
      await expectLater(store.deleteBill(bill), throwsStateError);
    },
  );

  test(
    'failed storage load clears loading and records error for retry',
    () async {
      final repo = _FlakyLoadRepository();
      final store = BillStore(repository: repo, reminders: NoopReminders());
      await store.open('alice');
      expect(store.loading, isFalse);
      expect(store.error, isNotNull);

      repo.shouldFail = false;
      await store.open('alice');
      expect(store.loading, isFalse);
      expect(store.error, isNull);
    },
  );
  test(
    'derived caches refresh when clock crosses midnight or bills mutate',
    () async {
      var current = DateTime(2026, 5, 20, 23);
      final store = BillStore(
        repository: MemoryBillRepository(),
        reminders: NoopReminders(),
        clock: () => current,
      );
      await store.open('alice');
      await store.saveBill(
        makeBill(name: 'Due Tomorrow', due: DateTime(2026, 5, 21)),
      );
      expect(store.dueThisWeek, hasLength(1));
      expect(store.overdue, isEmpty);

      // Advance clock by 2 days so the same bill moves from soon -> overdue.
      current = DateTime(2026, 5, 22, 9);
      expect(store.overdue, hasLength(1));
      expect(store.dueThisWeek, isEmpty);
    },
  );

  test('saveBill rejects duplicate name and due date cleanly', () async {
    final store = BillStore(
      repository: MemoryBillRepository(),
      reminders: NoopReminders(),
    );
    await store.open('alice');
    final first = makeBill(name: 'Davao Light', due: DateTime(2026, 5, 25));
    await store.saveBill(first);

    // Same name (different casing/spacing) and same due date throws StateError.
    final dup = makeBill(name: ' davao light ', due: DateTime(2026, 5, 25));
    await expectLater(store.saveBill(dup), throwsStateError);
    expect(store.bills, hasLength(1));

    // Different due date succeeds, and editing the same bill succeeds.
    await store.saveBill(
      makeBill(name: 'Davao Light', due: DateTime(2026, 6, 25)),
    );
    await store.saveBill(first.copyWith(amountCentavos: 310000));
    expect(store.bills, hasLength(2));
  });

  test('undoPayment is safe if called twice rapidly', () async {
    final store = BillStore(
      repository: MemoryBillRepository(),
      reminders: NoopReminders(),
      clock: () => DateTime(2026, 1, 20),
    );
    await store.open('alice');
    final bill = makeBill(repeat: false);
    await store.saveBill(bill);
    final receipt = await store.recordPayment(
      bill,
      amountCentavos: 10000,
      paidOn: DateTime(2026, 1, 20),
      method: 'Cash',
    );
    await store.undoPayment(receipt);
    await store.undoPayment(receipt);
    expect(store.bills.single.isPaid, isFalse);
    expect(store.payments, isEmpty);
  });
}

class _ThrowingReminders extends NoopReminders {
  @override
  Future<void> schedule(Bill bill, DateTime now) =>
      throw StateError('exact alarms disabled');
  @override
  Future<void> cancel(Bill bill) => throw StateError('cancel failed');
}

class _FlakyLoadRepository extends MemoryBillRepository {
  bool shouldFail = true;
  @override
  Future<BillData> load(String owner) async {
    if (shouldFail) throw StateError('db locked');
    return super.load(owner);
  }
}

class _FailingRepository extends MemoryBillRepository {
  @override
  Future<void> replaceAll(
    String owner,
    List<Bill> bills,
    List<Payment> payments,
  ) => throw StateError('disk full');
}

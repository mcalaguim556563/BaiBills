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
  });

  test('reminder time respects lead days, time of day, and paid state', () {
    final bill = makeBill(due: DateTime(2026, 6, 10));
    final now = DateTime(2026, 6, 1);
    expect(reminderTime(bill, now), DateTime(2026, 6, 7, 8));
    expect(reminderTime(bill, DateTime(2026, 6, 8)), isNull);
    expect(reminderTime(bill.copyWith(paymentId: 'x'), now), isNull);
    expect(reminderBody(bill), 'Rent bill of ₱8,500 is due in 3 days.');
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
}

class _FailingRepository extends MemoryBillRepository {
  @override
  Future<void> replaceAll(
    String owner,
    List<Bill> bills,
    List<Payment> payments,
  ) => throw StateError('disk full');
}

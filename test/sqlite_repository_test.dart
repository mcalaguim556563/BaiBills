import 'package:bai_bills/src/models.dart';
import 'package:bai_bills/src/storage/sqlite_bill_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('SQLite stores records per account and replaces atomically', () async {
    final repo = SqliteBillRepository(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final bill = Bill(
      id: 'b1',
      seriesId: 's1',
      name: 'Davao Light',
      category: 'Electricity',
      amountCentavos: 284050,
      dueDate: DateTime(2026, 5, 31),
      repeatMonthly: true,
      anchorDay: 31,
      reminderEnabled: true,
      reminderDays: 7,
      reminderMinutes: 1290,
      paymentId: 'p1',
    );
    final payment = Payment(
      id: 'p1',
      billId: 'b1',
      name: 'Davao Light',
      category: 'Electricity',
      amountCentavos: 283000,
      paidOn: DateTime(2026, 5, 30),
      method: 'Payment Center',
      createdAt: DateTime.utc(2026, 5, 30, 4),
    );
    await repo.replaceAll('alice', [bill], [payment]);
    await repo.replaceAll('bob', [bill.copyWith(id: 'b2', name: 'Bob')], []);

    final alice = await repo.load('alice');
    expect(alice.bills.single.toMap(), bill.toMap());
    expect(alice.payments.single.toMap(), payment.toMap());
    expect((await repo.load('bob')).bills.single.name, 'Bob');
    expect((await repo.load('mallory')).bills, isEmpty);

    await repo.replaceAll('alice', [], []);
    expect((await repo.load('alice')).bills, isEmpty);
    expect((await repo.load('bob')).bills, hasLength(1));

    // Verify O(1) incremental row mutations keep SQLite atomic and accurate.
    final unpaid = bill.copyWith(id: 'b3', clearPayment: true);
    final nextCycle = bill.copyWith(
      id: 'b4',
      dueDate: DateTime(2026, 6, 30),
      clearPayment: true,
    );
    await repo.saveBill('alice', unpaid, const [], const []);
    expect((await repo.load('alice')).bills.single.id, 'b3');

    final paid = unpaid.copyWith(paymentId: 'p2');
    final payment2 = Payment(
      id: 'p2',
      billId: 'b3',
      name: paid.name,
      category: paid.category,
      amountCentavos: 284050,
      paidOn: DateTime(2026, 5, 31),
      method: 'Cash',
      createdAt: DateTime.utc(2026, 5, 31, 9),
    );
    await repo.recordPayment('alice', paid, payment2, nextCycle, const [], const []);
    var loaded = await repo.load('alice');
    expect(loaded.bills.map((b) => b.id).toList(), ['b3', 'b4']);
    expect(loaded.payments.single.id, 'p2');

    await repo.undoPayment(
      'alice',
      unpaid,
      'p2',
      'b4',
      const [],
      const [],
    );
    loaded = await repo.load('alice');
    expect(loaded.bills.single.id, 'b3');
    expect(loaded.bills.single.isPaid, isFalse);
    expect(loaded.payments, isEmpty);

    await repo.deleteBill('alice', 'b3', const [], const []);
    expect((await repo.load('alice')).bills, isEmpty);
    await repo.close();
  });
}

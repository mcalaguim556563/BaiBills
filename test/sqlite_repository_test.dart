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
    await repo.close();
  });
}

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models.dart';
import 'bill_repository.dart';

/// On-device SQLite storage (Android), scoped by the signed-in account id.
class SqliteBillRepository extends BillRepository {
  SqliteBillRepository({DatabaseFactory? factory, String? path})
    : _factory = factory,
      _path = path;

  final DatabaseFactory? _factory;
  final String? _path;
  Future<Database>? _database;

  Future<Database> get _db => _database ??= _open();

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    final path =
        _path ?? p.join(await factory.getDatabasesPath(), 'baibills.db');
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE bills (
              id TEXT PRIMARY KEY,
              owner TEXT NOT NULL,
              series_id TEXT NOT NULL,
              name TEXT NOT NULL,
              category TEXT NOT NULL,
              amount_centavos INTEGER NOT NULL CHECK (amount_centavos > 0),
              due_date TEXT NOT NULL,
              repeat_monthly INTEGER NOT NULL,
              anchor_day INTEGER NOT NULL,
              reminder_enabled INTEGER NOT NULL,
              reminder_days INTEGER NOT NULL,
              reminder_minutes INTEGER NOT NULL,
              payment_id TEXT
            )''');
          await db.execute('''
            CREATE TABLE payments (
              id TEXT PRIMARY KEY,
              owner TEXT NOT NULL,
              bill_id TEXT NOT NULL,
              name TEXT NOT NULL,
              category TEXT NOT NULL,
              amount_centavos INTEGER NOT NULL CHECK (amount_centavos > 0),
              paid_on TEXT NOT NULL,
              method TEXT NOT NULL,
              created_at TEXT NOT NULL
            )''');
          await db.execute('CREATE INDEX bills_owner ON bills(owner)');
          await db.execute('CREATE INDEX payments_owner ON payments(owner)');
        },
      ),
    );
  }

  @override
  Future<BillData> load(String owner) async {
    final db = await _db;
    final bills = await db.query(
      'bills',
      where: 'owner = ?',
      whereArgs: [owner],
      orderBy: 'due_date',
    );
    final payments = await db.query(
      'payments',
      where: 'owner = ?',
      whereArgs: [owner],
      orderBy: 'paid_on DESC',
    );
    return BillData(
      bills.map(Bill.fromMap).toList(),
      payments.map(Payment.fromMap).toList(),
    );
  }

  @override
  Future<void> replaceAll(
    String owner,
    List<Bill> bills,
    List<Payment> payments,
  ) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('bills', where: 'owner = ?', whereArgs: [owner]);
      await txn.delete('payments', where: 'owner = ?', whereArgs: [owner]);
      final batch = txn.batch();
      for (final bill in bills) {
        batch.insert('bills', {...bill.toMap(), 'owner': owner});
      }
      for (final payment in payments) {
        batch.insert('payments', {...payment.toMap(), 'owner': owner});
      }
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<void> saveBill(
    String owner,
    Bill bill,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) async {
    final db = await _db;
    await db.insert(
      'bills',
      {...bill.toMap(), 'owner': owner},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteBill(
    String owner,
    String billId,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) async {
    final db = await _db;
    await db.delete(
      'bills',
      where: 'owner = ? AND id = ?',
      whereArgs: [owner, billId],
    );
  }

  @override
  Future<void> recordPayment(
    String owner,
    Bill paidBill,
    Payment payment,
    Bill? nextCycle,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert(
        'bills',
        {...paidBill.toMap(), 'owner': owner},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (nextCycle != null) {
        await txn.insert(
          'bills',
          {...nextCycle.toMap(), 'owner': owner},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.insert(
        'payments',
        {...payment.toMap(), 'owner': owner},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> undoPayment(
    String owner,
    Bill restoredBill,
    String paymentId,
    String? removeNextCycleId,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.insert(
        'bills',
        {...restoredBill.toMap(), 'owner': owner},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (removeNextCycleId != null) {
        await txn.delete(
          'bills',
          where: 'owner = ? AND id = ? AND payment_id IS NULL',
          whereArgs: [owner, removeNextCycleId],
        );
      }
      await txn.delete(
        'payments',
        where: 'owner = ? AND id = ?',
        whereArgs: [owner, paymentId],
      );
    });
  }

  Future<void> close() async => (await _db).close();
}

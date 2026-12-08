import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

class BillData {
  const BillData(this.bills, this.payments);
  final List<Bill> bills;
  final List<Payment> payments;
}

/// Account-scoped storage. Every call names the owner, so one account can never
/// read another account's rows.
abstract class BillRepository {
  Future<BillData> load(String owner);

  /// Atomically replaces the owner's records.
  Future<void> replaceAll(
    String owner,
    List<Bill> bills,
    List<Payment> payments,
  );

  /// Incremental mutations default to [replaceAll] for single-blob stores.
  Future<void> saveBill(
    String owner,
    Bill bill,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) => replaceAll(owner, allBills, allPayments);

  Future<void> deleteBill(
    String owner,
    String billId,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) => replaceAll(owner, allBills, allPayments);

  Future<void> recordPayment(
    String owner,
    Bill paidBill,
    Payment payment,
    Bill? nextCycle,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) => replaceAll(owner, allBills, allPayments);

  Future<void> undoPayment(
    String owner,
    Bill restoredBill,
    String paymentId,
    String? removeNextCycleId,
    List<Bill> allBills,
    List<Payment> allPayments,
  ) => replaceAll(owner, allBills, allPayments);
}

class MemoryBillRepository extends BillRepository {
  final _data = <String, BillData>{};

  @override
  Future<BillData> load(String owner) async =>
      _data[owner] ?? const BillData([], []);

  @override
  Future<void> replaceAll(
    String owner,
    List<Bill> bills,
    List<Payment> payments,
  ) async => _data[owner] = BillData(List.of(bills), List.of(payments));
}

/// Browser storage for the web preview. Android uses SQLite.
class PrefsBillRepository extends BillRepository {
  String _key(String owner) => 'baibills.v1.$owner';

  @override
  Future<BillData> load(String owner) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(owner));
    if (raw == null) return const BillData([], []);
    final json = jsonDecode(raw) as Map<String, Object?>;
    return BillData(
      [
        for (final m in json['bills']! as List)
          Bill.fromMap((m as Map).cast<String, Object?>()),
      ],
      [
        for (final m in json['payments']! as List)
          Payment.fromMap((m as Map).cast<String, Object?>()),
      ],
    );
  }

  @override
  Future<void> replaceAll(
    String owner,
    List<Bill> bills,
    List<Payment> payments,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _key(owner),
      jsonEncode({
        'bills': [for (final b in bills) b.toMap()],
        'payments': [for (final p in payments) p.toMap()],
      }),
    );
    if (!ok) throw StateError('Could not save bills on this device.');
  }
}

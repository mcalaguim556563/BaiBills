import 'dart:math';

const billCategories = ['Electricity', 'Water', 'Internet', 'Rent', 'Others'];
const paymentMethods = ['Cash', 'E-wallet', 'Bank', 'Payment Center'];

/// One billing cycle. A monthly bill keeps its [seriesId]; each paid cycle stays
/// as a record and the next cycle is a new row with the same series.
class Bill {
  const Bill({
    required this.id,
    required this.seriesId,
    required this.name,
    required this.category,
    required this.amountCentavos,
    required this.dueDate,
    required this.repeatMonthly,
    required this.anchorDay,
    required this.reminderEnabled,
    required this.reminderDays,
    required this.reminderMinutes,
    this.paymentId,
  });

  final String id;
  final String seriesId;
  final String name;
  final String category;
  final int amountCentavos;
  final DateTime dueDate;
  final bool repeatMonthly;

  /// The day the user originally chose, so Jan 31 → Feb 28 → Mar 31.
  final int anchorDay;
  final bool reminderEnabled;
  final int reminderDays;

  /// Minutes after midnight, Asia/Manila.
  final int reminderMinutes;
  final String? paymentId;

  bool get isPaid => paymentId != null;

  Bill copyWith({
    String? id,
    String? name,
    String? category,
    int? amountCentavos,
    DateTime? dueDate,
    bool? repeatMonthly,
    int? anchorDay,
    bool? reminderEnabled,
    int? reminderDays,
    int? reminderMinutes,
    String? paymentId,
    bool clearPayment = false,
  }) {
    return Bill(
      id: id ?? this.id,
      seriesId: seriesId,
      name: name ?? this.name,
      category: category ?? this.category,
      amountCentavos: amountCentavos ?? this.amountCentavos,
      dueDate: dueDate ?? this.dueDate,
      repeatMonthly: repeatMonthly ?? this.repeatMonthly,
      anchorDay: anchorDay ?? this.anchorDay,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderDays: reminderDays ?? this.reminderDays,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      paymentId: clearPayment ? null : (paymentId ?? this.paymentId),
    );
  }

  /// The cycle that follows this one, or null for one-time bills.
  Bill? nextCycle() {
    if (!repeatMonthly) return null;
    return Bill(
      id: newId(),
      seriesId: seriesId,
      name: name,
      category: category,
      amountCentavos: amountCentavos,
      dueDate: addMonthClamped(dueDate, anchorDay),
      repeatMonthly: true,
      anchorDay: anchorDay,
      reminderEnabled: reminderEnabled,
      reminderDays: reminderDays,
      reminderMinutes: reminderMinutes,
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'series_id': seriesId,
    'name': name,
    'category': category,
    'amount_centavos': amountCentavos,
    'due_date': dateKey(dueDate),
    'repeat_monthly': repeatMonthly ? 1 : 0,
    'anchor_day': anchorDay,
    'reminder_enabled': reminderEnabled ? 1 : 0,
    'reminder_days': reminderDays,
    'reminder_minutes': reminderMinutes,
    'payment_id': paymentId,
  };

  factory Bill.fromMap(Map<String, Object?> map) => Bill(
    id: map['id']! as String,
    seriesId: map['series_id']! as String,
    name: map['name']! as String,
    category: map['category']! as String,
    amountCentavos: map['amount_centavos']! as int,
    dueDate: parseDateKey(map['due_date']! as String),
    repeatMonthly: map['repeat_monthly'] == 1,
    anchorDay: map['anchor_day']! as int,
    reminderEnabled: map['reminder_enabled'] == 1,
    reminderDays: map['reminder_days']! as int,
    reminderMinutes: map['reminder_minutes']! as int,
    paymentId: map['payment_id'] as String?,
  );
}

/// A payment made outside BaiBills. Name and category are snapshots, so later
/// bill edits never rewrite history.
class Payment {
  const Payment({
    required this.id,
    required this.billId,
    required this.name,
    required this.category,
    required this.amountCentavos,
    required this.paidOn,
    required this.method,
    required this.createdAt,
  });

  final String id;
  final String billId;
  final String name;
  final String category;
  final int amountCentavos;
  final DateTime paidOn;
  final String method;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'id': id,
    'bill_id': billId,
    'name': name,
    'category': category,
    'amount_centavos': amountCentavos,
    'paid_on': dateKey(paidOn),
    'method': method,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory Payment.fromMap(Map<String, Object?> map) => Payment(
    id: map['id']! as String,
    billId: map['bill_id']! as String,
    name: map['name']! as String,
    category: map['category']! as String,
    amountCentavos: map['amount_centavos']! as int,
    paidOn: parseDateKey(map['paid_on']! as String),
    method: map['method']! as String,
    createdAt: DateTime.parse(map['created_at']! as String).toLocal(),
  );
}

final _random = Random.secure();

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
    '${_random.nextInt(0xffffffff).toRadixString(36)}';

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

DateTime addMonthClamped(DateTime date, int anchorDay) {
  final year = date.month == 12 ? date.year + 1 : date.year;
  final month = date.month == 12 ? 1 : date.month + 1;
  return DateTime(year, month, min(anchorDay, daysInMonth(year, month)));
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String value) {
  final parts = value.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

/// Parses "2,840.5" into centavos. Returns null for invalid or non-positive input.
int? parseCentavos(String input) {
  final clean = input.replaceAll(',', '').replaceAll('₱', '').trim();
  if (!RegExp(r'^\d{1,9}(\.\d{0,2})?$').hasMatch(clean)) return null;
  final parts = clean.split('.');
  final whole = int.parse(parts[0]);
  final fraction = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
  final value = whole * 100 + int.parse(fraction.isEmpty ? '0' : fraction);
  return value > 0 ? value : null;
}

String peso(int centavos) {
  final negative = centavos < 0;
  final abs = centavos.abs();
  final whole = (abs ~/ 100).toString();
  final buffer = StringBuffer(negative ? '-₱' : '₱');
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }
  final cents = abs % 100;
  if (cents != 0) buffer.write('.${cents.toString().padLeft(2, '0')}');
  return buffer.toString();
}

String amountInput(int centavos) {
  final whole = centavos ~/ 100;
  final cents = centavos % 100;
  return cents == 0 ? '$whole' : '$whole.${cents.toString().padLeft(2, '0')}';
}

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const weekdayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
  'Sunday',
];

String monthLabel(DateTime d) => '${monthNames[d.month - 1]} ${d.year}';
String shortDate(DateTime d) =>
    '${monthNames[d.month - 1].substring(0, 3)} ${d.day}';
String fullDate(DateTime d) => '${shortDate(d)}, ${d.year}';
String longDay(DateTime d) =>
    '${weekdayNames[d.weekday - 1]}, ${monthNames[d.month - 1]} ${d.day}';

String timeLabel(int minutes) {
  final hour = minutes ~/ 60;
  final minute = (minutes % 60).toString().padLeft(2, '0');
  final display = hour % 12 == 0 ? 12 : hour % 12;
  return '$display:$minute ${hour < 12 ? 'AM' : 'PM'}';
}

enum DueState { overdue, soon, later, paid }

DueState dueState(Bill bill, DateTime today) {
  if (bill.isPaid) return DueState.paid;
  final days = dateOnly(bill.dueDate).difference(dateOnly(today)).inDays;
  if (days < 0) return DueState.overdue;
  if (days <= 6) return DueState.soon;
  return DueState.later;
}

String statusLabel(Bill bill, DateTime today) {
  if (bill.isPaid) return 'Paid';
  final days = dateOnly(bill.dueDate).difference(dateOnly(today)).inDays;
  if (days < 0) return 'Overdue ${-days} ${days == -1 ? 'day' : 'days'}';
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  if (days <= 6) return 'Due in $days days';
  return 'Due ${shortDate(bill.dueDate)}';
}

/// Stable 31-bit id for Android notifications (String.hashCode is not stable).
int notificationId(String billId) {
  var hash = 0x811c9dc5;
  for (final unit in billId.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

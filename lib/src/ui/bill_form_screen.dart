import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../bill_store.dart';
import '../models.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> openBillForm(BuildContext context, {Bill? bill}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => BillFormScreen(original: bill),
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.05),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class BillFormScreen extends StatefulWidget {
  const BillFormScreen({super.key, this.original});
  final Bill? original;

  @override
  State<BillFormScreen> createState() => _BillFormScreenState();
}

class _BillFormScreenState extends State<BillFormScreen> {
  final _form = GlobalKey<FormState>();
  late final Bill? _o = widget.original;
  late final _name = TextEditingController(text: _o?.name);
  late final _amount = TextEditingController(
    text: _o == null ? '' : amountInput(_o.amountCentavos),
  );
  late String _category = _o?.category ?? billCategories.first;
  late DateTime _due =
      _o?.dueDate ??
      context.read<BillStore>().today.add(const Duration(days: 7));
  late bool _repeat = _o?.repeatMonthly ?? true;
  late bool _remind = _o?.reminderEnabled ?? true;
  late int _days = _o?.reminderDays ?? 3;
  late int _minutes = _o?.reminderMinutes ?? 8 * 60;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _toggleReminder(bool on) async {
    if (!on) return setState(() => _remind = false);
    final reminders = context.read<BillStore>().reminders;
    final granted = await reminders.requestPermission();
    if (!mounted) return;
    setState(() => _remind = granted);
    if (!granted) {
      showMessage(
        context,
        'Notifications are off for BaiBills. Tap Settings to turn them on.',
        action: SnackBarAction(
          label: 'Settings',
          onPressed: () => reminders.openSettings(),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final store = context.read<BillStore>();
    final bill = Bill(
      id: _o?.id ?? newId(),
      seriesId: _o?.seriesId ?? newId(),
      name: _name.text.trim(),
      category: _category,
      amountCentavos: parseCentavos(_amount.text)!,
      dueDate: dateOnly(_due),
      repeatMonthly: _repeat,
      anchorDay: _o != null && _o.dueDate == _due ? _o.anchorDay : _due.day,
      reminderEnabled: _remind,
      reminderDays: _days,
      reminderMinutes: _minutes,
      paymentId: _o?.paymentId,
    );
    try {
      if (_remind && store.reminders.supported) {
        await store.reminders.requestPermission();
      }
      await store.saveBill(bill);
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, _o == null ? '${bill.name} added' : 'Changes saved');
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, 'Couldn’t save the bill. $error');
    }
  }

  Future<void> _delete() async {
    final p = BaiPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this bill?'),
        content: const Text(
          'Its reminder is cancelled. Payments already recorded stay in History.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: p.overdueFg),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await deleteBillWithUndo(context, _o!);
    if (deleted && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<BillStore>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    final candidate = Bill(
      id: _o?.id ?? '',
      seriesId: '',
      name: _name.text,
      category: _category,
      amountCentavos: 100,
      dueDate: dateOnly(_due),
      repeatMonthly: _repeat,
      anchorDay: _due.day,
      reminderEnabled: _remind,
      reminderDays: _days,
      reminderMinutes: _minutes,
    );
    final duplicate = store.findDuplicate(candidate);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded),
        ),
        title: Text(_o == null ? 'Add bill' : 'Edit bill'),
        actions: [
          if (_o != null)
            IconButton(
              tooltip: 'Delete bill',
              onPressed: _delete,
              icon: Icon(Icons.delete_outline_rounded, color: p.overdueFg),
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: duplicate == null
                  ? const SizedBox.shrink()
                  : Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: p.soonBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.soonBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: p.soonFg,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${duplicate.name} for ${shortDate(_due)} already exists. Use another name or due date.',
                              style: TextStyle(
                                color: p.soonFg,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            if (_o?.isPaid == true) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: p.paidBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: p.paidBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: p.paidFg,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Paid · Reminders are off for settled bills.',
                        style: TextStyle(
                          color: p.paidFg,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Bill details', style: text.titleMedium),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Bill name',
                      hintText: 'e.g. Davao Light',
                    ),
                    validator: (v) {
                      final trimmed = (v ?? '').trim();
                      if (trimmed.isEmpty) return 'Enter a bill name.';
                      if (duplicate != null) {
                        return 'A bill with this name and due date already exists.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Bill type'),
                    items: [
                      for (final c in billCategories)
                        DropdownMenuItem(
                          value: c,
                          child: Row(
                            children: [
                              Icon(
                                categoryIcon(c),
                                size: 18,
                                color: p.greenDeep,
                              ),
                              const SizedBox(width: 10),
                              Text(c),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _category = v!),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      prefixText: '₱ ',
                    ),
                    validator: (v) => parseCentavos(v ?? '') == null
                        ? 'Enter an amount greater than ₱0.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  _DateField(
                    label: 'Due date',
                    date: _due,
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _due,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setState(() => _due = picked);
                    },
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Repeats every month'),
                    subtitle: Text(
                      _due.day > 28
                          ? 'Shorter months use their last day.'
                          : 'Next month’s bill is created when you mark it paid.',
                      style: text.bodySmall,
                    ),
                    value: _repeat,
                    onChanged: (v) => setState(() => _repeat = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Remind me', style: text.titleMedium),
                    subtitle: Text(
                      store.reminders.supported
                          ? 'A notification on this phone, even offline.'
                          : 'Saved here. Notifications are sent by the Android app.',
                      style: text.bodySmall,
                    ),
                    value: _remind,
                    onChanged: _toggleReminder,
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: !_remind
                        ? const SizedBox.shrink()
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final d in [0, 1, 3, 7])
                                    ChoiceChip(
                                      label: Text(
                                        d == 0
                                            ? 'Same day'
                                            : '$d ${d == 1 ? 'day' : 'days'} before',
                                        style: TextStyle(
                                          color: _days == d ? p.paidFg : p.ink,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      selected: _days == d,
                                      showCheckmark: false,
                                      onSelected: (_) =>
                                          setState(() => _days = d),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  Icons.schedule_rounded,
                                  color: p.green,
                                ),
                                title: const Text('Time'),
                                trailing: Text(
                                  timeLabel(_minutes),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: TimeOfDay(
                                      hour: _minutes ~/ 60,
                                      minute: _minutes % 60,
                                    ),
                                  );
                                  if (picked != null) {
                                    setState(
                                      () => _minutes =
                                          picked.hour * 60 + picked.minute,
                                    );
                                  }
                                },
                              ),
                              Builder(
                                builder: (context) {
                                  if (_o?.isPaid == true) {
                                    return Text(
                                      'Applies if you restore this bill as unpaid.',
                                      style: text.bodySmall,
                                    );
                                  }
                                  final at = DateTime(
                                    _due.year,
                                    _due.month,
                                    _due.day - _days,
                                    _minutes ~/ 60,
                                    _minutes % 60,
                                  );
                                  final willRing = at.isAfter(store.now);
                                  return Text(
                                    willRing
                                        ? 'Will ring on ${fullDate(at)} at ${timeLabel(_minutes)}'
                                        : 'That reminder time already passed — pick a closer day or time.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: willRing ? p.greenDeep : p.soonFg,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(backgroundColor: p.green),
              child: Text(_saving ? 'Saving…' : 'Save bill'),
            ),
            if (_o != null && !_o.isPaid) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () async {
                        final navigator = Navigator.of(context);
                        final paid = await recordPaymentFlow(context, _o);
                        if (paid && mounted) navigator.pop();
                      },
                icon: const Icon(Icons.task_alt_rounded),
                label: const Text('Record payment'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });
  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
        ),
        child: Text(fullDate(date)),
      ),
    );
  }
}

/// Deletes a bill and shows an Undo snackbar. Returns true on success.
Future<bool> deleteBillWithUndo(BuildContext context, Bill bill) async {
  final store = context.read<BillStore>();
  final messenger = ScaffoldMessenger.of(context);
  try {
    final deleted = await store.deleteBill(bill);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${deleted.bill.name} deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => store.restoreBill(deleted),
          ),
        ),
      );
    return true;
  } catch (error) {
    if (context.mounted) showMessage(context, 'Couldn’t delete. $error');
    return false;
  }
}

/// Payment confirmation, then a SnackBar with Undo. Returns true if paid.
Future<bool> recordPaymentFlow(BuildContext context, Bill bill) async {
  final store = context.read<BillStore>();
  final messenger = ScaffoldMessenger.of(context);
  final receipt = await showModalBottomSheet<PaymentReceipt>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ChangeNotifierProvider.value(
      value: store,
      child: PaymentSheet(bill: bill),
    ),
  );
  if (receipt == null) return false;
  final next = receipt.nextCycle;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          next == null
              ? '${bill.name} marked as paid'
              : '${bill.name} paid · next due ${shortDate(next.dueDate)}',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => store.undoPayment(receipt),
        ),
      ),
    );
  return true;
}

class PaymentSheet extends StatefulWidget {
  const PaymentSheet({super.key, required this.bill});
  final Bill bill;

  @override
  State<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<PaymentSheet> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: amountInput(widget.bill.amountCentavos),
  );
  late DateTime _date = context.read<BillStore>().today;
  String _method = 'E-wallet';
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_form.currentState!.validate() || _saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final receipt = await context.read<BillStore>().recordPayment(
        widget.bill,
        amountCentavos: parseCentavos(_amount.text)!,
        paidOn: _date,
        method: _method,
      );
      if (mounted) Navigator.pop(context, receipt);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, 'Couldn’t record the payment. $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<BillStore>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CategoryBadge(widget.bill.category),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Record payment', style: text.titleLarge),
                        Text(
                          '${widget.bill.name} · due ${fullDate(widget.bill.dueDate)}',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount paid',
                  prefixText: '₱ ',
                ),
                validator: (v) => parseCentavos(v ?? '') == null
                    ? 'Enter an amount greater than ₱0.'
                    : null,
              ),
              const SizedBox(height: 12),
              _DateField(
                label: 'Date paid',
                date: _date,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: store.today,
                  );
                  if (picked != null) setState(() => _date = picked);
                },
              ),
              const SizedBox(height: 18),
              Text('Paid with', style: text.titleMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in paymentMethods)
                    ChoiceChip(
                      label: Text(
                        m,
                        style: TextStyle(
                          color: _method == m ? p.paidFg : p.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      selected: _method == m,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _method = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'This records a payment you already made. BaiBills never sends money.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _confirm,
                style: FilledButton.styleFrom(backgroundColor: p.green),
                child: Text(_saving ? 'Saving…' : 'Confirm payment'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../bill_store.dart';
import '../models.dart';
import 'account_sheet.dart';
import 'bill_form_screen.dart';
import 'history_tab.dart';
import 'home_tab.dart';
import 'reminders_tab.dart';
import 'theme.dart';
import 'widgets.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  late final BillStore _store = context.read<BillStore>();

  @override
  void initState() {
    super.initState();
    _store.addListener(_openFromNotification);
    _store.reminders.opened.addListener(_openFromNotification);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _openFromNotification(),
    );
  }

  @override
  void dispose() {
    _store.removeListener(_openFromNotification);
    _store.reminders.opened.removeListener(_openFromNotification);
    super.dispose();
  }

  /// A tapped reminder opens its bill, but only if it belongs to this account.
  void _openFromNotification() {
    final id = _store.reminders.opened.value;
    if (id == null || !mounted || _store.loading || _store.owner == null) {
      return;
    }
    final bill = _store.billById(id);
    if (bill == null) return;
    _store.reminders.clearOpened();
    setState(() => _tab = 1);
    openBillForm(context, bill: bill);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BillStore>();
    final p = BaiPalette.of(context);
    final ready = !store.loading && store.owner != null;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: !ready
            ? Center(child: CircularProgressIndicator(color: p.green))
            : switch (_tab) {
                0 => HomeTab(onOpenTab: (i) => setState(() => _tab = i)),
                1 => const BillsTab(),
                2 => const RemindersTab(),
                _ => const HistoryTab(),
              },
      ),
      floatingActionButton: _tab > 1
          ? null
          : FloatingActionButton(
              tooltip: 'Add bill',
              onPressed: () => openBillForm(context),
              backgroundColor: p.green,
              foregroundColor: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.add_rounded, size: 28),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Bills',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            selectedIcon: Icon(Icons.notifications_rounded),
            label: 'Reminders',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            label: 'History',
          ),
        ],
      ),
    );
  }
}

class BillsTab extends StatefulWidget {
  const BillsTab({super.key});

  @override
  State<BillsTab> createState() => _BillsTabState();
}

class _BillsTabState extends State<BillsTab> {
  String _query = '';
  String _filter = 'Unpaid';

  Future<void> _delete(Bill bill) async {
    final store = context.read<BillStore>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final deleted = await store.deleteBill(bill);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${bill.name} deleted'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => store.restoreBill(deleted),
            ),
          ),
        );
    } catch (error) {
      if (mounted) showMessage(context, 'Couldn’t delete. $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BillStore>();
    final p = BaiPalette.of(context);
    final q = _query.toLowerCase();
    final bills =
        store.bills
            .where((b) => '${b.name} ${b.category}'.toLowerCase().contains(q))
            .where(
              (b) => switch (_filter) {
                'Unpaid' => !b.isPaid,
                'Paid' => b.isPaid,
                _ => true,
              },
            )
            .toList()
          ..sort((a, b) {
            if (a.isPaid != b.isPaid) return a.isPaid ? 1 : -1;
            return a.isPaid
                ? b.dueDate.compareTo(a.dueDate)
                : a.dueDate.compareTo(b.dueDate);
          });
    final unpaidCount = store.unpaid.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
      children: [
        Text('Bills', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          '$unpaidCount unpaid · ${peso(store.unpaid.fold(0, (s, b) => s + b.amountCentavos))} to pay',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'Search bills',
            prefixIcon: const Icon(Icons.search_rounded),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: p.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: p.line),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final f in ['Unpaid', 'Paid', 'All'])
              ChoiceChip(
                label: Text(
                  f,
                  style: TextStyle(
                    color: _filter == f ? p.paidFg : p.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                selected: _filter == f,
                showCheckmark: false,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (bills.isEmpty)
          EmptyState(
            mascot: store.bills.isEmpty,
            mascotPose: MascotPose.checklist,
            icon: Icons.receipt_long_outlined,
            title: store.bills.isEmpty ? 'No bills yet' : 'Nothing here',
            message: store.bills.isEmpty
                ? 'Add electricity, water, internet, or rent to start tracking.'
                : 'Try another search or filter.',
          ),
        for (final bill in bills)
          Dismissible(
            key: ValueKey(bill.id),
            direction: DismissDirection.endToStart,
            background: Container(
              margin: const EdgeInsets.only(bottom: 12),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              decoration: BoxDecoration(
                color: p.overdueBg,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(Icons.delete_outline_rounded, color: p.overdueFg),
            ),
            onDismissed: (_) => _delete(bill),
            child: BillCard(
              bill: bill,
              today: store.today,
              showSchedule: true,
              onTap: () => openBillForm(context, bill: bill),
              onPay: () => recordPaymentFlow(context, bill),
            ),
          ),
        if (bills.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Tap a bill to edit · swipe left to delete',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

void openAccount(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const AccountSheet(),
  );
}

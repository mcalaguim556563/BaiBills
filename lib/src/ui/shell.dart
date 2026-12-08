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
    final loading = store.loading || store.owner == null;
    final error = store.error;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: loading
            ? Center(child: CircularProgressIndicator(color: p.green))
            : error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: EmptyState(
                    mascot: true,
                    mascotPose: MascotPose.standing,
                    icon: Icons.error_outline_rounded,
                    title: 'Unable to open your bills',
                    message: error,
                    action: FilledButton(
                      onPressed: () => store.open(store.owner!),
                      style: FilledButton.styleFrom(backgroundColor: p.green),
                      child: const Text('Try again'),
                    ),
                  ),
                ),
              )
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, 0.02),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: switch (_tab) {
                  0 => HomeTab(
                    key: const ValueKey('tab-0'),
                    onOpenTab: (i) => setState(() => _tab = i),
                  ),
                  1 => const BillsTab(key: ValueKey('tab-1')),
                  2 => const RemindersTab(key: ValueKey('tab-2')),
                  _ => const HistoryTab(key: ValueKey('tab-3')),
                },
              ),
      ),
      floatingActionButton: AnimatedScale(
        scale: _tab > 1 || loading || error != null ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: _tab > 1 || loading || error != null
            ? const SizedBox.shrink()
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
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _filter = 'Unpaid';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
    final allUnpaid = store.unpaid;
    final unpaidTotal = allUnpaid.fold(0, (s, b) => s + b.amountCentavos);
    final unpaidCount = allUnpaid.length;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Bills', style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  '$unpaidCount unpaid · ${peso(unpaidTotal)} to pay',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search bills',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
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
              ],
            ),
          ),
        ),
        if (bills.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 110),
            sliver: SliverToBoxAdapter(
              child: EmptyState(
                mascot: store.bills.isEmpty,
                mascotPose: MascotPose.checklist,
                icon: Icons.receipt_long_outlined,
                title: store.bills.isEmpty ? 'No bills yet' : 'Nothing here',
                message: store.bills.isEmpty
                    ? 'Add electricity, water, internet, or rent to start tracking.'
                    : 'Try another search or filter.',
              ),
            ),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.builder(
              itemCount: bills.length,
              itemBuilder: (context, index) {
                final bill = bills[index];
                return Dismissible(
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
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: p.overdueFg,
                    ),
                  ),
                  onDismissed: (_) => deleteBillWithUndo(context, bill),
                  child: BillCard(
                    bill: bill,
                    today: store.today,
                    showSchedule: true,
                    onTap: () => openBillForm(context, bill: bill),
                    onPay: () => recordPaymentFlow(context, bill),
                  ),
                );
              },
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 110),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Tap a bill to edit · swipe left to delete',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        ],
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

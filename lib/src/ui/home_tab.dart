import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth.dart';
import '../bill_store.dart';
import '../models.dart';
import 'bill_form_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  DateTime? _month;

  String _greeting(DateTime now) => now.hour < 12
      ? 'Good morning'
      : now.hour < 18
      ? 'Good afternoon'
      : 'Good evening';

  String _tip(BillStore store) {
    final overdue = store.overdue;
    if (overdue.isNotEmpty) {
      final b = overdue.first;
      return '${b.name} is ${statusLabel(b, store.today).toLowerCase()}. '
          'Tap Paid once you’ve settled it.';
    }
    final week = store.dueThisWeek;
    if (week.isNotEmpty) {
      final sum = week.fold(0, (s, b) => s + b.amountCentavos);
      return '${week.length} ${week.length == 1 ? 'bill is' : 'bills are'} due '
          'this week. Set aside ${peso(sum)}.';
    }
    if (store.bills.isEmpty) {
      return 'Add your first bill and BaiBills will remind you before it’s due.';
    }
    final next = store.unpaid.isEmpty ? null : store.unpaid.first;
    return next == null
        ? 'All caught up. Nothing left to pay right now.'
        : 'Next up: ${next.name} on ${shortDate(next.dueDate)}.';
  }

  MascotPose _heroPose(BillStore store) {
    if (store.bills.isEmpty) return MascotPose.standing;
    if (store.unpaid.isEmpty) return MascotPose.thumbsUp;
    return MascotPose.pointing;
  }

  Future<void> _pickBillToPay(BillStore store) async {
    final unpaid = store.unpaid;
    if (unpaid.isEmpty) {
      showMessage(context, 'No unpaid bills right now.');
      return;
    }
    if (unpaid.length == 1) {
      await recordPaymentFlow(context, unpaid.first);
      return;
    }
    final bill = await showModalBottomSheet<Bill>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            'Which bill did you pay?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          for (final b in unpaid)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CategoryBadge(b.category, size: 40),
              title: Text(b.name),
              subtitle: Text(statusLabel(b, store.today)),
              trailing: Text(
                peso(b.amountCentavos),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              onTap: () => Navigator.pop(context, b),
            ),
        ],
      ),
    );
    if (bill != null && mounted) await recordPaymentFlow(context, bill);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BillStore>();
    final auth = context.read<AuthService>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    final today = store.today;
    final currentMonth = DateTime(today.year, today.month);
    final month = _month ?? currentMonth;
    final isCurrentMonth =
        month.year == currentMonth.year && month.month == currentMonth.month;
    final summary = store.month(month);
    final overdueBills = <Bill>[];
    final soonBills = <Bill>[];
    final laterBills = <Bill>[];
    var unpaidCount = 0;
    for (final bill in summary.bills) {
      if (bill.isPaid) continue;
      unpaidCount++;
      switch (dueState(bill, today)) {
        case DueState.overdue:
          overdueBills.add(bill);
        case DueState.soon:
          soonBills.add(bill);
        case DueState.later:
          laterBills.add(bill);
        case DueState.paid:
          break;
      }
    }
    final groups = [
      ('Overdue', overdueBills),
      ('Due this week', soonBills),
      ('Later', laterBills),
    ];
    final week = store.dueThisWeek;
    final overdue = store.overdue;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      children: [
        Row(
          children: [
            const BrandMark(size: 32),
            const Spacer(),
            const ThemeToggleButton(),
            const SizedBox(width: 8),
            CircleIconButton(
              icon: Icons.person_outline_rounded,
              tooltip: 'Account',
              onPressed: () => openAccount(context),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          longDay(store.now).toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: p.muted,
          ),
        ),
        const SizedBox(height: 4),
        StreamBuilder<AppUser?>(
          stream: auth.changes,
          initialData: auth.current,
          builder: (context, snapshot) {
            final user = snapshot.data;
            return Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.6,
                  color: p.ink,
                ),
                children: [
                  TextSpan(text: '${_greeting(store.now)}, '),
                  TextSpan(
                    text: '${user?.firstName ?? 'there'}!',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        _HeroCard(
          month: month,
          isCurrentMonth: isCurrentMonth,
          summary: summary,
          tip: _tip(store),
          pose: _heroPose(store),
          onResetMonth: () => setState(() => _month = null),
          onMonth: (delta) => setState(
            () => _month = DateTime(month.year, month.month + delta),
          ),
        ),
        const SizedBox(height: 24),
        Text('Quick actions', style: text.titleLarge),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _QuickAction(
              icon: Icons.add_card_rounded,
              label: 'Add bill',
              onTap: () => openBillForm(context),
            ),
            const SizedBox(width: 8),
            _QuickAction(
              icon: Icons.task_alt_rounded,
              label: 'Record\npayment',
              onTap: () => _pickBillToPay(store),
            ),
            const SizedBox(width: 8),
            _QuickAction(
              icon: Icons.receipt_long_outlined,
              label: 'All bills',
              onTap: () => widget.onOpenTab(1),
            ),
            const SizedBox(width: 8),
            _QuickAction(
              icon: Icons.notifications_none_rounded,
              label: 'Reminders',
              onTap: () => widget.onOpenTab(2),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                title: 'This week',
                amount: week.fold(0, (s, b) => s + b.amountCentavos),
                caption: '${week.length} due in 7 days',
                accent: p.soonFg,
                tint: p.soonBg,
                icon: Icons.calendar_today_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                title: 'Overdue',
                amount: overdue.fold(0, (s, b) => s + b.amountCentavos),
                caption: overdue.isEmpty
                    ? 'Nothing late'
                    : '${overdue.length} ${overdue.length == 1 ? 'bill' : 'bills'} late',
                accent: overdue.isEmpty ? p.paidFg : p.overdueFg,
                tint: overdue.isEmpty ? p.paidBg : p.overdueBg,
                icon: overdue.isEmpty
                    ? Icons.verified_outlined
                    : Icons.error_outline_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        for (final (label, list) in groups)
          if (list.isNotEmpty) ...[
            SectionHeader(
              label,
              trailing: Text(
                '${list.length}',
                style: TextStyle(color: p.muted, fontWeight: FontWeight.w700),
              ),
            ),
            for (final bill in list)
              BillCard(
                bill: bill,
                today: today,
                onTap: () => openBillForm(context, bill: bill),
                onPay: () => recordPaymentFlow(context, bill),
              ),
            const SizedBox(height: 6),
          ],
        if (unpaidCount == 0)
          EmptyState(
            mascot: true,
            mascotPose: summary.bills.isEmpty
                ? MascotPose.checklist
                : MascotPose.celebrate,
            icon: summary.bills.isEmpty
                ? Icons.add_card_rounded
                : Icons.celebration_outlined,
            title: summary.bills.isEmpty
                ? 'No bills in ${monthNames[month.month - 1]}'
                : 'All settled for ${monthNames[month.month - 1]}',
            message: summary.bills.isEmpty
                ? 'Add a bill with a due date in this month.'
                : 'Your payments are in History.',
            action: summary.bills.isEmpty
                ? FilledButton(
                    onPressed: () => openBillForm(context),
                    style: FilledButton.styleFrom(backgroundColor: p.green),
                    child: const Text('Add bill'),
                  )
                : null,
          ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.month,
    required this.isCurrentMonth,
    required this.summary,
    required this.tip,
    required this.pose,
    required this.onResetMonth,
    required this.onMonth,
  });
  final DateTime month;
  final bool isCurrentMonth;
  final MonthSummary summary;
  final String tip;
  final MascotPose pose;
  final VoidCallback onResetMonth;
  final ValueChanged<int> onMonth;

  @override
  Widget build(BuildContext context) {
    const white70 = Color(0xCCFFFFFF);
    final p = BaiPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.heroBg,
        borderRadius: BorderRadius.circular(26),
        boxShadow: p.cardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 10, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        monthLabel(month),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!isCurrentMonth) ...[
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: onResetMonth,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x2EFFFFFF),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Today',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Previous month',
                color: Colors.white,
                onPressed: () => onMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: 'Next month',
                color: Colors.white,
                onPressed: () => onMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const Text(
            'Remaining',
            style: TextStyle(color: white70, fontSize: 13),
          ),
          const SizedBox(height: 2),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previousChildren, ?currentChild],
            ),
            child: Text(
              peso(summary.remaining),
              key: ValueKey(
                '${month.year}-${month.month}-${summary.remaining}',
              ),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: summary.progress),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 7,
                  color: Colors.white,
                  backgroundColor: const Color(0x40FFFFFF),
                  semanticsLabel: 'Share of this month’s bills settled',
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Row(
              children: [
                _HeroFigure('Paid', peso(summary.paid)),
                _HeroFigure('Total due', peso(summary.totalDue)),
                _HeroFigure(
                  'Settled',
                  '${summary.settled} of ${summary.bills.length}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Mascot with a speech bubble.
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Mascot(height: 92, pose: pose),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    decoration: BoxDecoration(
                      color: p.bubbleBg,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(18),
                        topRight: Radius.circular(18),
                        bottomRight: Radius.circular(18),
                        bottomLeft: Radius.circular(4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BaiBills',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: p.greenDeep,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tip,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFigure extends StatelessWidget {
  const _HeroFigure(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatefulWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_QuickAction> createState() => _QuickActionState();
}

class _QuickActionState extends State<_QuickAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return Expanded(
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) {
            if (_pressed != v) setState(() => _pressed = v);
          },
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.line),
                    boxShadow: p.cardShadow,
                  ),
                  child: Icon(widget.icon, color: p.green),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 30,
                  child: Center(
                    child: Text(
                      widget.label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.amount,
    required this.caption,
    required this.accent,
    required this.tint,
    required this.icon,
  });
  final String title;
  final int amount;
  final String caption;
  final Color accent;
  final Color tint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = BaiPalette.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                child: Icon(icon, size: 15, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              peso(amount),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: amount == 0 ? p.ink : accent,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(caption, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

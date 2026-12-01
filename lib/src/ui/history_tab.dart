import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../bill_store.dart';
import '../models.dart';
import 'theme.dart';
import 'widgets.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BillStore>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    final payments =
        store.payments
            .where((p) => _filter == 'All' || p.category == _filter)
            .toList()
          ..sort((a, b) {
            final byDate = b.paidOn.compareTo(a.paidOn);
            return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
          });
    final months = <String, List<Payment>>{};
    for (final p in payments) {
      months.putIfAbsent(monthLabel(p.paidOn), () => []).add(p);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        Text('History', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text('Payments you’ve recorded, newest first.', style: text.bodySmall),
        const SizedBox(height: 16),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final c in ['All', ...billCategories])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(
                      c,
                      style: TextStyle(
                        color: _filter == c ? p.paidFg : p.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    selected: _filter == c,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = c),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (payments.isEmpty)
          EmptyState(
            mascot: true,
            mascotPose: MascotPose.thumbsUp,
            icon: Icons.history_rounded,
            title: _filter != 'All' && store.payments.isNotEmpty
                ? 'No $_filter payments'
                : 'No payments yet',
            message: _filter != 'All' && store.payments.isNotEmpty
                ? 'Tap All to see payments from other categories.'
                : 'Tap Paid on a bill to record a payment here.',
          ),
        for (final entry in months.entries) ...[
          SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(entry.key, style: text.titleMedium)),
                    Text(
                      peso(entry.value.fold(0, (s, p) => s + p.amountCentavos)),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: p.greenDeep,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(),
                for (final item in entry.value)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        CategoryBadge(item.category, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, style: text.titleMedium),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    shortDate(item.paidOn),
                                    style: text.bodySmall,
                                  ),
                                  Pill(
                                    'Paid',
                                    background: p.paidBg,
                                    foreground: p.paidFg,
                                    borderColor: p.paidBorder,
                                    fontSize: 11,
                                  ),
                                  Pill(
                                    item.method,
                                    background: p.neutralBg,
                                    foreground: p.neutralFg,
                                    borderColor: p.neutralBorder,
                                    fontSize: 11,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Text(
                          peso(item.amountCentavos),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}

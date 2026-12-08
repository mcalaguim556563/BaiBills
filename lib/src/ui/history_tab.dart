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
    final months = <int, _MonthGroup>{};
    for (final item in payments) {
      final key = item.paidOn.year * 12 + item.paidOn.month;
      final group = months.putIfAbsent(
        key,
        () => _MonthGroup(monthLabel(item.paidOn)),
      );
      group.items.add(item);
      group.totalCentavos += item.amountCentavos;
    }
    final groups = months.values.toList(growable: false);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('History', style: text.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Payments you’ve recorded, newest first.',
                  style: text.bodySmall,
                ),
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
              ],
            ),
          ),
        ),
        if (groups.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
            sliver: SliverToBoxAdapter(
              child: EmptyState(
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
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
            sliver: SliverList.builder(
              itemCount: groups.length,
              itemBuilder: (context, index) {
                final group = groups[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(group.label, style: text.titleMedium),
                            ),
                            Text(
                              peso(group.totalCentavos),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: p.greenDeep,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(),
                        for (final item in group.items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                CategoryBadge(item.category, size: 38),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name, style: text.titleMedium),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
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
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _MonthGroup {
  _MonthGroup(this.label);
  final String label;
  final items = <Payment>[];
  int totalCentavos = 0;
}

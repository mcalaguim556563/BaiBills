import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../bill_store.dart';
import '../models.dart';
import '../reminders.dart';
import 'bill_form_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class RemindersTab extends StatefulWidget {
  const RemindersTab({super.key});

  @override
  State<RemindersTab> createState() => _RemindersTabState();
}

class _RemindersTabState extends State<RemindersTab>
    with WidgetsBindingObserver {
  bool? _allowed;
  int? _queuedCount;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshStatus(rescheduleIfAllowed: true);
    }
  }

  Future<void> _refreshStatus({bool rescheduleIfAllowed = false}) async {
    final store = context.read<BillStore>();
    final allowed = await store.reminders.hasPermission();
    if (rescheduleIfAllowed && allowed && store.owner != null) {
      await store.rescheduleAll();
    }
    final queued = await store.reminders.scheduledCount();
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _queuedCount = queued;
    });
  }

  Future<void> _allowNotifications() async {
    final store = context.read<BillStore>();
    final granted = await store.reminders.requestPermission();
    if (granted) {
      await store.rescheduleAll();
      await _refreshStatus();
      if (!mounted) return;
      showMessage(context, 'Notifications and sound are now on.');
      return;
    }
    await store.reminders.openSettings();
  }

  Future<void> _sendTest() async {
    if (_testing) return;
    setState(() => _testing = true);
    final store = context.read<BillStore>();
    final sent = await store.reminders.sendTestNotification();
    if (sent) {
      await store.rescheduleAll();
    }
    await _refreshStatus();
    if (!mounted) return;
    setState(() => _testing = false);
    if (!store.reminders.supported) {
      showMessage(
        context,
        'Sound and popup alerts work when installed on an Android phone.',
      );
      return;
    }
    if (sent) {
      showMessage(
        context,
        'Test alert sent. Make sure notification volume is up and Do Not Disturb is off.',
      );
    } else {
      showMessage(
        context,
        'Notifications are blocked on this phone.',
        action: SnackBarAction(
          label: 'Settings',
          onPressed: () => store.reminders.openSettings(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BillStore>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    final supported = store.reminders.supported;
    final allowed = _allowed ?? true;

    final upcoming = <(Bill, DateTime)>[];
    final needsSetup = <Bill>[];
    for (final bill in store.unpaid) {
      final at = reminderTime(bill, store.now);
      if (at != null) {
        upcoming.add((bill, at));
      } else {
        needsSetup.add(bill);
      }
    }
    upcoming.sort((a, b) => a.$2.compareTo(b.$2));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        Text('Reminders', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          upcoming.isEmpty
              ? 'No upcoming alerts scheduled yet.'
              : '${upcoming.length} ${upcoming.length == 1 ? 'reminder' : 'reminders'} waiting to alert you.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Phone alerts & sound',
                      style: text.titleMedium,
                    ),
                  ),
                  Pill(
                    !supported
                        ? 'Android only'
                        : allowed
                        ? 'Allowed'
                        : 'Blocked',
                    background: !supported
                        ? p.neutralBg
                        : allowed
                        ? p.paidBg
                        : p.overdueBg,
                    foreground: !supported
                        ? p.neutralFg
                        : allowed
                        ? p.paidFg
                        : p.overdueFg,
                    borderColor: !supported
                        ? p.neutralBorder
                        : allowed
                        ? p.paidBorder
                        : p.overdueBorder,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                !supported
                    ? 'On your Android phone, BaiBills uses your phone notification sound and shows a popup alert offline.'
                    : allowed
                    ? _queuedCount != null && _queuedCount! > 0
                          ? 'Uses your phone notification sound and popup banners. $_queuedCount ${_queuedCount == 1 ? 'alert is' : 'alerts are'} ready on this phone.'
                          : 'Uses your phone notification sound and popup banners, even offline.'
                    : 'Turn on notifications so BaiBills can ring and pop up before a bill is due.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 14),
              if (supported && !allowed) ...[
                FilledButton.icon(
                  onPressed: _allowNotifications,
                  style: FilledButton.styleFrom(backgroundColor: p.green),
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('Allow notifications & sound'),
                ),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                onPressed: _testing ? null : _sendTest,
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(
                  _testing ? 'Sending...' : 'Test notification sound',
                ),
              ),
              if (supported) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () => store.reminders.openSettings(),
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('Phone notification settings'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (upcoming.isEmpty && needsSetup.isEmpty)
          const EmptyState(
            mascot: true,
            mascotPose: MascotPose.standing,
            icon: Icons.notifications_none_rounded,
            title: 'No unpaid bills to remind',
            message:
                'Add a bill with a due date and BaiBills will alert you before it is due.',
          ),
        if (upcoming.isNotEmpty) ...[
          SectionHeader(
            'Scheduled alerts',
            trailing: Text(
              '${upcoming.length}',
              style: TextStyle(color: p.muted, fontWeight: FontWeight.w700),
            ),
          ),
          for (final (bill, at) in upcoming)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                onTap: () => openBillForm(context, bill: bill),
                child: Row(
                  children: [
                    CategoryBadge(bill.category, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(bill.name, style: text.titleMedium),
                          const SizedBox(height: 3),
                          Text(
                            'Rings ${fullDate(at)} at ${timeLabel(at.hour * 60 + at.minute)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.greenDeep,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      peso(bill.amountCentavos),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: p.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
        if (needsSetup.isNotEmpty) ...[
          const SizedBox(height: 6),
          SectionHeader(
            'Bills without an active alert',
            trailing: Text(
              '${needsSetup.length}',
              style: TextStyle(color: p.muted, fontWeight: FontWeight.w700),
            ),
          ),
          for (final bill in needsSetup)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                onTap: () => openBillForm(context, bill: bill),
                child: Row(
                  children: [
                    CategoryBadge(bill.category, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(bill.name, style: text.titleMedium),
                          const SizedBox(height: 3),
                          Text(
                            bill.reminderEnabled
                                ? 'Reminder date passed · tap to set same-day alert'
                                : 'Reminder is off · tap to turn on',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.chevron_right_rounded, color: p.muted),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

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
  ReminderDiagnostics? _diag;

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
      _refreshStatus(rescheduleIfAllowed: _diag?.notificationsAllowed != true);
    }
  }

  Future<void> _refreshStatus({bool rescheduleIfAllowed = false}) async {
    final store = context.read<BillStore>();
    final diag = await store.reminders.diagnostics();
    if (rescheduleIfAllowed &&
        diag.notificationsAllowed &&
        store.owner != null) {
      await store.rescheduleAll();
    }
    final refreshed = rescheduleIfAllowed
        ? await store.reminders.diagnostics()
        : diag;
    if (!mounted) return;
    setState(() => _diag = refreshed);
  }

  Future<void> _allowNotifications() async {
    final store = context.read<BillStore>();
    final granted = await store.reminders.requestPermission();
    if (granted) {
      await store.rescheduleAll();
      await _refreshStatus();
      if (!mounted) return;
      showMessage(context, 'Notifications are now enabled.');
      return;
    }
    await store.reminders.openSettings();
  }

  Future<void> _allowExactAlarms() async {
    final store = context.read<BillStore>();
    await store.reminders.requestExactAlarms();
    await _refreshStatus(rescheduleIfAllowed: true);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BillStore>();
    final text = Theme.of(context).textTheme;
    final p = BaiPalette.of(context);
    final supported = store.reminders.supported;
    final allowed = _diag?.notificationsAllowed ?? true;
    final canExact = _diag?.exactAlarmsAllowed ?? true;
    final channelMuted =
        supported &&
        allowed &&
        ((_diag?.channelPopupsAllowed == false) ||
            (_diag?.channelSoundAllowed == false));
    final queuedCount = _diag?.queuedCount;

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
              ? 'No upcoming alerts scheduled.'
              : '${upcoming.length} ${upcoming.length == 1 ? 'reminder' : 'reminders'} scheduled.',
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
                      'Notifications',
                      style: text.titleMedium,
                    ),
                  ),
                  Pill(
                    !supported
                        ? 'Android'
                        : !allowed
                        ? 'Blocked'
                        : channelMuted
                        ? 'Muted'
                        : 'Allowed',
                    background: !supported
                        ? p.neutralBg
                        : !allowed
                        ? p.overdueBg
                        : channelMuted
                        ? p.soonBg
                        : p.paidBg,
                    foreground: !supported
                        ? p.neutralFg
                        : !allowed
                        ? p.overdueFg
                        : channelMuted
                        ? p.soonFg
                        : p.paidFg,
                    borderColor: !supported
                        ? p.neutralBorder
                        : !allowed
                        ? p.overdueBorder
                        : channelMuted
                        ? p.soonBorder
                        : p.paidBorder,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                !supported
                    ? 'Install BaiBills on Android to receive due-date notifications.'
                    : !allowed
                    ? 'Turn on notifications so BaiBills can alert you before a bill is due.'
                    : channelMuted
                    ? 'Sound or alerts are muted in phone settings for Bill reminders.'
                    : queuedCount != null && queuedCount > 0
                    ? '$queuedCount ${queuedCount == 1 ? 'reminder is' : 'reminders are'} scheduled on this phone.'
                    : 'Due-date reminders work offline on this phone.',
                style: text.bodySmall,
              ),
              if (supported && (!allowed || !canExact || channelMuted)) ...[
                const SizedBox(height: 14),
                if (!allowed) ...[
                  FilledButton.icon(
                    onPressed: _allowNotifications,
                    style: FilledButton.styleFrom(backgroundColor: p.green),
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Allow notifications'),
                  ),
                  const SizedBox(height: 8),
                ],
                if (!canExact) ...[
                  FilledButton.icon(
                    onPressed: _allowExactAlarms,
                    style: FilledButton.styleFrom(backgroundColor: p.green),
                    icon: const Icon(Icons.alarm_on_rounded),
                    label: const Text('Allow exact reminders'),
                  ),
                  const SizedBox(height: 8),
                ],
                OutlinedButton.icon(
                  onPressed: () => store.reminders.openSettings(),
                  icon: const Icon(Icons.settings_outlined, size: 18),
                  label: const Text('Notification settings'),
                ),
              ] else if (supported) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => store.reminders.openSettings(),
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('Notification settings'),
                  ),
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
            message: 'Add a bill to schedule a reminder.',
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
                            'Due ${shortDate(bill.dueDate)} · ${fullDate(at)}, ${timeLabel(at.hour * 60 + at.minute)}',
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
                                ? 'Reminder date passed · tap to set a closer time'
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

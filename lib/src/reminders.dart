import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

class ReminderDiagnostics {
  const ReminderDiagnostics({
    required this.notificationsAllowed,
    required this.exactAlarmsAllowed,
    this.channelPopupsAllowed = true,
    this.channelSoundAllowed = true,
    this.queuedCount,
  });

  final bool notificationsAllowed;
  final bool exactAlarmsAllowed;
  final bool channelPopupsAllowed;
  final bool channelSoundAllowed;
  final int? queuedCount;
}

abstract class Reminders {
  bool get supported;
  ValueListenable<String?> get opened;
  void clearOpened();
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<bool> canExactAlarms();
  Future<bool> requestExactAlarms();
  Future<bool> openSettings();
  Future<ReminderDiagnostics> diagnostics();
  Future<String?> sendTestNotification();
  Future<String?> sendTestAlarm();
  Future<int?> scheduledCount();
  Future<void> schedule(Bill bill, DateTime now);
  Future<void> scheduleBatch(Iterable<Bill> bills, DateTime now) async {
    for (final bill in bills) {
      await schedule(bill, now);
    }
  }
  Future<void> cancel(Bill bill);
  Future<void> cancelAll();

  static Future<Reminders> create() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return NoopReminders();
    }
    final reminders = AndroidReminders();
    await reminders.init();
    return reminders;
  }
}

DateTime? reminderTime(Bill bill, DateTime now) {
  if (!bill.reminderEnabled || bill.isPaid) return null;
  final due = bill.dueDate;
  final at = DateTime(
    due.year,
    due.month,
    due.day - bill.reminderDays,
    bill.reminderMinutes ~/ 60,
    bill.reminderMinutes % 60,
  );
  return at.isAfter(now) ? at : null;
}

String reminderBody(Bill bill) {
  final days = bill.reminderDays;
  final when = days == 0 ? 'today' : 'in $days ${days == 1 ? 'day' : 'days'}';
  return '${bill.name} bill of ${peso(bill.amountCentavos)} is due $when.';
}

class NoopReminders implements Reminders {
  final _opened = ValueNotifier<String?>(null);
  @override
  bool get supported => false;
  @override
  ValueListenable<String?> get opened => _opened;
  @override
  void clearOpened() => _opened.value = null;
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> canExactAlarms() async => true;
  @override
  Future<bool> requestExactAlarms() async => true;
  @override
  Future<bool> openSettings() async => false;
  @override
  Future<ReminderDiagnostics> diagnostics() async => const ReminderDiagnostics(
    notificationsAllowed: true,
    exactAlarmsAllowed: true,
  );
  @override
  Future<String?> sendTestNotification() async => null;
  @override
  Future<String?> sendTestAlarm() async => null;
  @override
  Future<int?> scheduledCount() async => null;
  @override
  Future<void> schedule(Bill bill, DateTime now) async {}
  @override
  Future<void> scheduleBatch(Iterable<Bill> bills, DateTime now) async {}
  @override
  Future<void> cancel(Bill bill) async {}
  @override
  Future<void> cancelAll() async {}
}

class AndroidReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _opened = ValueNotifier<String?>(null);
  bool _channelEnsured = false;

  static const _channelId = 'bill_reminders_v6';
  static const _testNotificationId = 0x7ffffffe;
  static const _testAlarmId = 0x7ffffffd;
  static final _vibration = Int64List.fromList([0, 350, 150, 350]);

  static final _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Bill reminders',
      channelDescription: 'Reminders with sound before your bills are due',
      icon: 'ic_stat_baibills',
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      audioAttributesUsage: AudioAttributesUsage.notification,
      enableVibration: true,
      vibrationPattern: _vibration,
      enableLights: true,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.reminder,
      onlyAlertOnce: false,
      ticker: 'BaiBills bill reminder',
      color: const Color(0xFF2E7D4F),
    ),
  );

  Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Manila'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_baibills'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _opened.value = response.payload,
    );
    for (final oldId in const [
      'bill_reminders',
      'bill_reminders_sound',
      'bill_reminders_general',
      'bill_reminders_v4',
      'bill_reminders_v5',
    ]) {
      await _android?.deleteNotificationChannel(channelId: oldId);
    }
    await _ensureChannel();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _opened.value = launch!.notificationResponse?.payload;
    }
  }

  Future<void> _ensureChannel({bool force = false}) async {
    if (_channelEnsured && !force) return;
    await _android?.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        'Bill reminders',
        description: 'Reminders with sound before your bills are due',
        importance: Importance.max,
        playSound: true,
        audioAttributesUsage: AudioAttributesUsage.notification,
        enableVibration: true,
        vibrationPattern: _vibration,
        enableLights: true,
        showBadge: true,
      ),
    );
    _channelEnsured = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  bool get supported => true;

  @override
  ValueListenable<String?> get opened => _opened;

  @override
  void clearOpened() => _opened.value = null;

  @override
  Future<bool> hasPermission() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestPermission() async {
    if (await hasPermission()) return true;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<bool> canExactAlarms() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  @override
  Future<bool> requestExactAlarms() async {
    if (await canExactAlarms()) return true;
    return await _android?.requestExactAlarmsPermission() ?? false;
  }

  @override
  Future<bool> openSettings() async =>
      await _android?.openAppNotificationSettings() ?? false;

  @override
  Future<ReminderDiagnostics> diagnostics() async {
    final allowed = await hasPermission();
    final exact = await canExactAlarms();
    final queued = await scheduledCount();
    var popupsAllowed = true;
    var soundAllowed = true;
    try {
      final channels = await _android?.getNotificationChannels();
      if (channels != null) {
        for (final ch in channels) {
          if (ch.id == _channelId) {
            popupsAllowed = ch.importance.value >= Importance.high.value;
            soundAllowed = ch.playSound && ch.importance != Importance.none;
          }
        }
      }
    } catch (_) {}
    return ReminderDiagnostics(
      notificationsAllowed: allowed,
      exactAlarmsAllowed: exact,
      channelPopupsAllowed: popupsAllowed,
      channelSoundAllowed: soundAllowed,
      queuedCount: queued,
    );
  }

  @override
  Future<String?> sendTestNotification() async {
    try {
      if (!await requestPermission()) return 'blocked';
      await _ensureChannel(force: true);
      await _plugin.cancel(id: _testNotificationId);
      await _plugin.show(
        id: _testNotificationId,
        title: 'BaiBills notification test',
        body: 'Notifications and sound are working on your phone.',
        notificationDetails: _details,
      );
      try {
        final active = await _plugin.getActiveNotifications();
        final posted = active.any((n) => n.id == _testNotificationId);
        if (!posted) return 'not_in_bar';
      } catch (_) {}
      return null;
    } catch (error) {
      return '$error';
    }
  }

  @override
  Future<String?> sendTestAlarm() async {
    try {
      if (!await requestPermission()) return 'blocked';
      await _ensureChannel(force: true);
      await _plugin.cancel(id: _testAlarmId);
      final canExact = await canExactAlarms();
      final scheduledAt = tz.TZDateTime.now(
        tz.UTC,
      ).add(const Duration(seconds: 5));
      await _plugin.zonedSchedule(
        id: _testAlarmId,
        scheduledDate: scheduledAt,
        notificationDetails: _details,
        androidScheduleMode: canExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'BaiBills reminder test',
        body: 'Your scheduled bill reminders are ready.',
      );
      return null;
    } catch (error) {
      return '$error';
    }
  }

  @override
  Future<int?> scheduledCount() async {
    final pending = await _plugin.pendingNotificationRequests();
    return pending.length;
  }

  @override
  Future<void> schedule(Bill bill, DateTime now) async {
    final at = reminderTime(bill, now);
    if (at == null) {
      await cancel(bill);
      return;
    }
    await cancel(bill);
    if (!await hasPermission()) return;
    await _ensureChannel();
    final canExact = await canExactAlarms();
    await _scheduleOne(bill, at, canExact);
  }

  @override
  Future<void> scheduleBatch(Iterable<Bill> bills, DateTime now) async {
    final pending = <(Bill, DateTime)>[];
    for (final bill in bills) {
      final at = reminderTime(bill, now);
      if (at != null) pending.add((bill, at));
    }
    if (pending.isEmpty) return;
    if (!await hasPermission()) return;
    await _ensureChannel();
    final canExact = await canExactAlarms();
    for (final (bill, at) in pending) {
      try {
        await _scheduleOne(bill, at, canExact);
      } catch (error) {
        debugPrint('BaiBills reminder schedule failed for ${bill.id}: $error');
      }
    }
  }

  Future<void> _scheduleOne(Bill bill, DateTime at, bool canExact) {
    final scheduledAt = tz.TZDateTime.from(at.toUtc(), tz.UTC);
    return _plugin.zonedSchedule(
      id: notificationId(bill.id),
      scheduledDate: scheduledAt,
      notificationDetails: _details,
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      title: '${bill.name} is due soon',
      body: reminderBody(bill),
      payload: bill.id,
    );
  }

  @override
  Future<void> cancel(Bill bill) => _plugin.cancel(id: notificationId(bill.id));

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}

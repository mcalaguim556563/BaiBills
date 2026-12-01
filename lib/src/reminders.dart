import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

abstract class Reminders {
  bool get supported;
  ValueListenable<String?> get opened;
  void clearOpened();
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<bool> openSettings();
  Future<bool> sendTestNotification();
  Future<int?> scheduledCount();
  Future<void> schedule(Bill bill, DateTime now);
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
  Future<bool> openSettings() async => false;
  @override
  Future<bool> sendTestNotification() async => true;
  @override
  Future<int?> scheduledCount() async => null;
  @override
  Future<void> schedule(Bill bill, DateTime now) async {}
  @override
  Future<void> cancel(Bill bill) async {}
  @override
  Future<void> cancelAll() async {}
}

class AndroidReminders implements Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _opened = ValueNotifier<String?>(null);
  late final tz.Location _manila;

  static const _channelId = 'bill_reminders_general';
  static const _testNotificationId = 0x7ffffffe;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Bill reminders',
      channelDescription: 'Popup and sound reminders before your bills are due',
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      enableVibration: true,
      enableLights: true,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.reminder,
      ticker: 'BaiBills bill reminder',
      color: Color(0xFF2E7D4F),
    ),
  );

  Future<void> init() async {
    tzdata.initializeTimeZones();
    _manila = tz.getLocation('Asia/Manila');
    tz.setLocalLocation(_manila);
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_baibills'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _opened.value = response.payload,
    );
    // Remove older channels so upgrading users get the clean general channel.
    await _android?.deleteNotificationChannel(channelId: 'bill_reminders');
    await _android?.deleteNotificationChannel(
      channelId: 'bill_reminders_sound',
    );
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        'Bill reminders',
        description: 'Popup and sound reminders before your bills are due',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        enableLights: true,
        showBadge: true,
      ),
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _opened.value = launch!.notificationResponse?.payload;
    }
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
  Future<bool> openSettings() async =>
      await _android?.openAppNotificationSettings() ?? false;

  @override
  Future<bool> sendTestNotification() async {
    if (!await requestPermission()) return false;
    await _plugin.show(
      id: _testNotificationId,
      title: 'BaiBills reminder test',
      body: 'Sound and popup notifications are working on your phone.',
      notificationDetails: _details,
    );
    return true;
  }

  @override
  Future<int?> scheduledCount() async {
    final pending = await _plugin.pendingNotificationRequests();
    return pending.length;
  }

  @override
  Future<void> schedule(Bill bill, DateTime now) async {
    await cancel(bill);
    final at = reminderTime(bill, now);
    if (at == null) return;
    if (!await hasPermission()) return;
    final canExact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: notificationId(bill.id),
      scheduledDate: tz.TZDateTime(
        _manila,
        at.year,
        at.month,
        at.day,
        at.hour,
        at.minute,
      ),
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

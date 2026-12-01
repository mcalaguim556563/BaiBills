import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'models.dart';

/// Local due-date reminders. Delivered by Android even offline.
abstract class Reminders {
  /// False on web/tests: settings are saved but nothing is scheduled.
  bool get supported;

  /// Bill id from a tapped notification.
  ValueListenable<String?> get opened;
  void clearOpened();
  Future<bool> requestPermission();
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

/// When a reminder fires, or null if the time has already passed.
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
  Future<bool> requestPermission() async => true;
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

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      'Bill reminders',
      channelDescription: 'Reminders before your bills are due',
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.private,
      color: Color(0xFF2E7D4F),
    ),
  );

  Future<void> init() async {
    tzdata.initializeTimeZones();
    _manila = tz.getLocation('Asia/Manila');
    tz.setLocalLocation(_manila);
    await _plugin.initialize(
      settings: const InitializationSettings(
        // White house-and-bell glyph from the BaiBills logo (res/drawable-*).
        android: AndroidInitializationSettings('ic_stat_baibills'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _opened.value = response.payload,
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
  Future<bool> requestPermission() async {
    if (await _android?.areNotificationsEnabled() ?? false) return true;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> schedule(Bill bill, DateTime now) async {
    await cancel(bill);
    final at = reminderTime(bill, now);
    if (at == null) return;
    if (!(await _android?.areNotificationsEnabled() ?? false)) return;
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
      // Inexact avoids the restricted exact-alarm permission; Android may
      // deliver a few minutes late to save battery.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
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

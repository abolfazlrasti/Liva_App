import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:timezone/timezone.dart' as tz;

/// Thin wrapper over flutter_local_notifications.
///  - normal notifications: daily tasks ("walking time")
///  - alarms: ring like an alarm clock (deadlines and alarm reminders)
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _taskChannel = 'liva_tasks';
  static const String _alarmChannel = 'liva_alarm';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  static final Int64List _vibration = Int64List.fromList([
    0, 700, 400, 700, 400, 700,
  ]);

  Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );

      final android = _android;
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          _taskChannel,
          'Daily reminders',
          description: 'Reminders for your daily tasks',
          importance: Importance.high,
        ),
      );
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          _alarmChannel,
          'Alarms',
          description: 'Deadlines and alarms that ring',
          importance: Importance.max,
          playSound: true,
          sound: const UriAndroidNotificationSound(
            'content://settings/system/alarm_alert',
          ),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
          vibrationPattern: _vibration,
        ),
      );
      _ready = true;
    } catch (error) {
      debugPrint('NotificationService.init failed: $error');
    }
  }

  /// Notification permission, exact alarms and full-screen alarm screen.
  /// Returns true when notifications may be shown afterwards.
  Future<bool> requestPermissions() async {
    final android = _android;
    if (android == null) return false;
    try {
      await android.requestNotificationsPermission();
    } catch (error) {
      debugPrint('requestNotificationsPermission failed: $error');
    }
    try {
      if (await android.canScheduleExactNotifications() != true) {
        await android.requestExactAlarmsPermission();
      }
    } catch (error) {
      debugPrint('requestExactAlarmsPermission failed: $error');
    }
    try {
      await android.requestFullScreenIntentPermission();
    } catch (error) {
      debugPrint('requestFullScreenIntentPermission failed: $error');
    }
    return canPostNotifications;
  }

  Future<bool> get canPostNotifications async {
    final android = _android;
    if (android == null) return false;
    try {
      return await android.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  AndroidNotificationDetails _details({required bool alarm}) {
    if (!alarm) {
      return const AndroidNotificationDetails(
        _taskChannel,
        'Daily reminders',
        channelDescription: 'Reminders for your daily tasks',
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
      );
    }
    return AndroidNotificationDetails(
      _alarmChannel,
      'Alarms',
      channelDescription: 'Deadlines and alarms that ring',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      playSound: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      enableVibration: true,
      vibrationPattern: _vibration,
      autoCancel: false,
      visibility: NotificationVisibility.public,
      // FLAG_INSISTENT: keep ringing until dismissed (or the timeout).
      additionalFlags: Int32List.fromList(<int>[4]),
      timeoutAfter: 60000,
    );
  }

  /// Returns true when the notification was handed to the system.
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required bool alarm,
  }) async {
    if (!_ready) await init(); // retry when the first init failed
    if (!_ready) return false;

    // An absolute instant, so no device time-zone lookup is needed.
    final when = tz.TZDateTime.from(at, tz.UTC);
    final details = NotificationDetails(android: _details(alarm: alarm));

    Future<void> go(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: details,
      androidScheduleMode: mode,
    );

    try {
      await go(
        alarm
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.exactAllowWhileIdle,
      );
      return true;
    } on PlatformException {
      // Exact alarms not allowed: fall back to an inexact schedule.
      try {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
        return true;
      } catch (error) {
        debugPrint('NotificationService.schedule failed: $error');
        return false;
      }
    } catch (error) {
      debugPrint('NotificationService.schedule failed: $error');
      return false;
    }
  }

  /// Shows a notification immediately (no alarm manager involved).
  Future<bool> showNow({
    required String title,
    required String body,
    required bool alarm,
  }) async {
    if (!_ready) await init();
    if (!_ready) return false;
    try {
      await _plugin.show(
        id: 900001,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(android: _details(alarm: alarm)),
      );
      return true;
    } catch (error) {
      debugPrint('NotificationService.showNow failed: $error');
      return false;
    }
  }

  /// Current state, used by the "Test alarm" button in Settings.
  Future<({bool ready, bool allowed, bool exact, int pending})> diagnose() async {
    final android = _android;
    var exact = false;
    var pending = 0;
    try {
      exact = await android?.canScheduleExactNotifications() ?? false;
    } catch (_) {}
    try {
      pending = (await _plugin.pendingNotificationRequests()).length;
    } catch (_) {}
    return (
      ready: _ready,
      allowed: await canPostNotifications,
      exact: exact,
      pending: pending,
    );
  }

  Future<void> cancelAllPending() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAllPendingNotifications();
    } catch (error) {
      debugPrint('NotificationService.cancelAllPending failed: $error');
    }
  }
}

import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart' show debugPrint;
import 'package:timezone/timezone.dart' as tz;

import 'notif_model.dart';

/// The only file that talks to flutter_local_notifications.
///  - tasks     → normal notification with sound
///  - deadlines → alarm that rings until dismissed
class NotifPlatform {
  NotifPlatform._();
  static final NotifPlatform instance = NotifPlatform._();

  static const String _taskChannel = 'liva_tasks';
  static const String _alarmChannel = 'liva_alarm';
  static const String _icon = 'ic_stat_liva';

  static final Int64List _vibration = Int64List.fromList([
    0,
    700,
    400,
    700,
    400,
    700,
  ]);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool get ready => _ready;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
        ),
      );
      final android = _android;
      if (android != null) {
        await android.createNotificationChannel(
          const AndroidNotificationChannel(
            _taskChannel,
            'Daily reminders',
            description: 'Reminders for your daily tasks',
            importance: Importance.high,
          ),
        );
        await android.createNotificationChannel(
          AndroidNotificationChannel(
            _alarmChannel,
            'Alarms',
            description: 'Deadlines that ring like an alarm',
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
      }
      _ready = true;
    } catch (error) {
      debugPrint('NotifPlatform.init failed: $error');
    }
  }

  // ---- permissions ----------------------------------------------------------

  /// Notification permission and exact alarms.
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
    return canPost;
  }

  Future<bool> get canPost async {
    try {
      return await _android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  // ---- show / schedule / cancel ----------------------------------------------

  Future<bool> show(Notif n) async {
    if (!_ready) return false;
    try {
      await _plugin.show(
        id: n.resolvedId,
        title: n.title,
        body: n.body,
        notificationDetails: NotificationDetails(android: _details(n)),
      );
      return true;
    } catch (error) {
      debugPrint('NotifPlatform.show failed: $error');
      return false;
    }
  }

  /// Hands a future notification to the system. True when accepted.
  Future<bool> schedule(Notif n) async {
    final at = n.at;
    if (at == null) return show(n);
    if (!_ready) return false;

    Future<void> go(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: n.resolvedId,
      title: n.title,
      body: n.body,
      // An absolute instant, so no device time-zone lookup is needed.
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: NotificationDetails(android: _details(n)),
      androidScheduleMode: mode,
    );

    final preferred = n.kind == NotifKind.alarm
        ? AndroidScheduleMode.alarmClock
        : AndroidScheduleMode.exactAllowWhileIdle;

    try {
      await go(preferred);
      return true;
    } on PlatformException {
      // Exact alarms not allowed: fall back to an inexact schedule.
      try {
        await go(AndroidScheduleMode.inexactAllowWhileIdle);
        return true;
      } catch (error) {
        debugPrint('NotifPlatform.schedule failed: $error');
        return false;
      }
    } catch (error) {
      debugPrint('NotifPlatform.schedule failed: $error');
      return false;
    }
  }

  Future<void> cancel(int id) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: id);
    } catch (error) {
      debugPrint('NotifPlatform.cancel failed: $error');
    }
  }

  Future<void> cancelAllPending() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAllPendingNotifications();
    } catch (error) {
      debugPrint('NotifPlatform.cancelAllPending failed: $error');
    }
  }

  /// Ids the system is still holding for the future.
  Future<Set<int>> pendingIds() async {
    if (!_ready) return const {};
    try {
      final list = await _plugin.pendingNotificationRequests();
      return {for (final r in list) r.id};
    } catch (error) {
      debugPrint('NotifPlatform.pendingIds failed: $error');
      return const {};
    }
  }

  AndroidNotificationDetails _details(Notif n) {
    if (n.kind == NotifKind.alarm) {
      return AndroidNotificationDetails(
        _alarmChannel,
        'Alarms',
        channelDescription: 'Deadlines that ring like an alarm',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        playSound: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
        vibrationPattern: _vibration,
        autoCancel: false,
        // Content stays hidden on a locked screen.
        visibility: NotificationVisibility.private,
        // FLAG_INSISTENT: keep ringing until dismissed (or the timeout).
        additionalFlags: Int32List.fromList(<int>[4]),
        timeoutAfter: 60000,
      );
    }
    return const AndroidNotificationDetails(
      _taskChannel,
      'Daily reminders',
      channelDescription: 'Reminders for your daily tasks',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      playSound: true,
      visibility: NotificationVisibility.private,
    );
  }
}

import 'notif_model.dart';
import 'notif_platform.dart';
import 'notif_scheduler.dart';
import '../l10n/strings.dart';

/// The one door into the notification system.
///
///   platform  → NotifPlatform   (talks to Android)
///   planner   → NotifPlanner    (what should be scheduled)
///   scheduler → NotifScheduler  (keeps Android equal to the plan)
class Notifications {
  Notifications._();
  static final Notifications instance = Notifications._();

  Future<void> init() => NotifPlatform.instance.init();

  /// Starts keeping everything in sync with the data and the settings.
  void start() => NotifScheduler.instance.start();

  Future<bool> requestPermissions() =>
      NotifPlatform.instance.requestPermissions();

  Future<bool> get canPost => NotifPlatform.instance.canPost;

  /// After a permission was granted in the system settings.
  void forceSync() => NotifScheduler.instance.forceSync();

  /// Rings right away through the alarm channel (settings → test).
  Future<bool> testAlarm() => NotifPlatform.instance.show(
    Notif(
      id: NotifIds.test,
      kind: NotifKind.alarm,
      title: 'Liva',
      body: tr('n_alarm'),
    ),
  );
}

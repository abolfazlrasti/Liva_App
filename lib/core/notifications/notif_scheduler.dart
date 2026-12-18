import 'dart:async';

import '../../data/storage/app_storage.dart';
import '../../data/stores/daily_store.dart';
import '../../data/stores/deadline_store.dart';
import '../settings/app_settings.dart';
import 'notif_model.dart';
import 'notif_planner.dart';
import 'notif_platform.dart';
import 'notif_prefs.dart';

/// Keeps the system's scheduled notifications equal to what [NotifPlanner]
/// says they should be, touching only the difference.
class NotifScheduler {
  NotifScheduler._();
  static final NotifScheduler instance = NotifScheduler._();

  final NotifPlatform _platform = NotifPlatform.instance;

  Timer? _debounce;
  bool _started = false;
  bool _syncing = false;
  bool _again = false;

  void start() {
    if (_started) return;
    _started = true;
    DailyStore.instance.addListener(requestSync);
    DeadlineStore.instance.addListener(requestSync);
    AppSettings.instance.addListener(requestSync);
    AppStorage.revision.addListener(requestSync);
    requestSync();
  }

  /// Debounced: many edits in a row cause a single sync.
  void requestSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _run);
  }

  /// Also forgets what it believes is scheduled (used after a permission
  /// was granted in the system settings).
  void forceSync() {
    unawaited(NotifPrefs.saveScheduled(const {}));
    requestSync();
  }

  Future<void> _run() async {
    if (_syncing) {
      _again = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _again = false;
        await _sync();
      } while (_again);
    } finally {
      _syncing = false;
    }
  }

  Future<void> _sync() async {
    if (!_platform.ready) return;

    if (!AppSettings.instance.notificationsEnabled) {
      await _platform.cancelAllPending();
      await NotifPrefs.saveScheduled(const {});
      return;
    }

    final wanted = <int, Notif>{
      for (final n in NotifPlanner.build(DateTime.now())) n.resolvedId: n,
    };
    final pending = await _platform.pendingIds();
    final known = await NotifPrefs.scheduled();
    final next = <int, String>{};

    // Remove what is no longer wanted.
    for (final id in pending) {
      if (!wanted.containsKey(id)) await _platform.cancel(id);
    }

    // Schedule what is new, changed, or has gone missing from the system.
    for (final entry in wanted.entries) {
      final n = entry.value;
      final upToDate =
          pending.contains(entry.key) && known[entry.key] == n.signature;
      if (upToDate || await _platform.schedule(n)) {
        next[entry.key] = n.signature;
      }
    }
    await NotifPrefs.saveScheduled(next);
  }
}

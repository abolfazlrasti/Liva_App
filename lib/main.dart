import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app.dart';
import 'core/services/notification_service.dart';
import 'core/services/reminder_scheduler.dart';
import 'core/settings/app_settings.dart';
import 'data/storage/app_storage.dart';
import 'data/stores/daily_store.dart';
import 'data/stores/deadline_store.dart';
import 'data/stores/shopping_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Everything every page needs is loaded before the first frame, so no page
  // ever shows stale / empty data (this is what fixes the Dashboard bug where
  // deadlines only appeared after visiting the Deadline page).
  await AppStorage.init();
  await AppSettings.instance.load();
  await Future.wait([
    DailyStore.instance.load(),
    DeadlineStore.instance.load(),
    ShoppingStore.instance.load(),
  ]);

  runApp(const LivaApp());

  // Notifications are not needed for the first frame, so they start after it
  // (faster cold start). The scheduler waits until they are ready.
  unawaited(
    NotificationService.instance.init().then(
      (_) => ReminderScheduler.instance.start(),
    ),
  );
}

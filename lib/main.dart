import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app.dart';
import 'core/notifications/notifications.dart';
import 'core/settings/app_settings.dart';
import 'core/services/update_service.dart';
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
  await UpdateService.loadSettings();
  await Future.wait([
    DailyStore.instance.load(),
    DeadlineStore.instance.load(),
    ShoppingStore.instance.load(),
  ]);

  runApp(const LivaApp());
  unawaited(
    Future<void>.delayed(const Duration(seconds: 2), UpdateService.checkIfDue),
  );
  Timer.periodic(
    const Duration(minutes: 10),
    (_) => UpdateService.checkIfDue(),
  );

  // Notifications are not needed for the first frame, so they start after it
  // (faster cold start). The scheduler waits until they are ready.
  unawaited(
    Notifications.instance.init().then((_) => Notifications.instance.start()),
  );
}

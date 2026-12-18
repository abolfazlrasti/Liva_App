import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The only place in the app that talks to the device storage.
/// Stores keep their own keys (unchanged, so old data survives) and call
/// [read] / [write].
abstract final class AppStorage {
  static SharedPreferences? _prefs;

  /// Bumped after an import so open pages reload their data.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Every key that belongs in a .liv backup.
  static const List<String> backupKeys = [
    'daily_tasks_v1',
    'daily_collections_v1',
    'deadlines_v1',
    'wallet_v2',
    'shopping_v1',
  ];

  static Future<SharedPreferences> _instance() async =>
      _prefs ??= await SharedPreferences.getInstance();

  static Future<void> init() async => _instance();

  /// Refreshes the SharedPreferences cache after a notification action may
  /// have written from Android's background Flutter isolate.
  static Future<void> reload() async {
    final prefs = await _instance();
    await prefs.reload();
  }

  static Future<String?> read(String key) async =>
      (await _instance()).getString(key);

  static Future<void> write(String key, String value) async =>
      (await _instance()).setString(key, value);

  static Future<void> remove(String key) async =>
      (await _instance()).remove(key);

  static Future<bool> readBool(String key, {bool fallback = false}) async =>
      (await _instance()).getBool(key) ?? fallback;

  static Future<void> writeBool(String key, bool value) async =>
      (await _instance()).setBool(key, value);
}

import '../../data/storage/app_storage.dart';

/// Remembers what is currently scheduled (`id=signature` lines), so only
/// the difference has to be sent to Android.
abstract final class NotifPrefs {
  static const _kScheduled = 'notif_scheduled_v2';

  static Future<Map<int, String>> scheduled() async {
    final raw = await AppStorage.read(_kScheduled) ?? '';
    final out = <int, String>{};
    for (final line in raw.split('\n')) {
      final i = line.indexOf('=');
      final id = i > 0 ? int.tryParse(line.substring(0, i)) : null;
      if (id != null) out[id] = line.substring(i + 1);
    }
    return out;
  }

  static Future<void> saveScheduled(Map<int, String> map) => AppStorage.write(
    _kScheduled,
    map.entries
        .map((e) => '${e.key}=${e.value.replaceAll('\n', ' ')}')
        .join('\n'),
  );
}

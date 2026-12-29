import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/storage/app_storage.dart';

enum UpdateStatus { upToDate, available, failed }

enum UpdateInterval { daily, weekly, monthly }

class UpdateRelease {
  final String version;
  final String tag;
  final String notes;
  final bool prerelease;
  final Uri? apkUri;
  final String? assetName;

  const UpdateRelease({
    required this.version,
    required this.tag,
    required this.notes,
    required this.prerelease,
    required this.apkUri,
    required this.assetName,
  });
}

class UpdateResult {
  final UpdateStatus status;
  final UpdateRelease? release;
  final String? error;
  const UpdateResult(this.status, {this.release, this.error});
}

abstract final class UpdateService {
  static const _base =
      'https://api.github.com/repos/abolfazlrasti/Liva_App/releases';
  static const _channel = MethodChannel('com.example.liva/update');
  static final ValueNotifier<UpdateRelease?> availableUpdate = ValueNotifier(
    null,
  );
  static final ValueNotifier<double?> downloadProgress = ValueNotifier(null);
  static final ValueNotifier<String?> downloadSpeed = ValueNotifier(null);
  static bool _checking = false;
  static bool get autoCheck => _autoCheck;
  static bool _autoCheck = true;
  static bool get includeBeta => _includeBeta;
  static bool _includeBeta = false;
  static UpdateInterval get interval => _interval;
  static UpdateInterval _interval = UpdateInterval.daily;
  static DateTime? _lastCheck;

  static Future<void> loadSettings() async {
    _autoCheck = await AppStorage.readBool(
      'update_auto_check_v1',
      fallback: true,
    );
    _includeBeta = await AppStorage.readBool(
      'update_include_beta_v1',
      fallback: false,
    );
    final savedInterval =
        await AppStorage.read('update_interval_v1') ?? 'daily';
    _interval = UpdateInterval.values.firstWhere(
      (e) => e.name == savedInterval,
      orElse: () => UpdateInterval.daily,
    );
    final raw = await AppStorage.read('update_last_check_v1');
    _lastCheck = raw == null ? null : DateTime.tryParse(raw);
  }

  static Future<void> setAutoCheck(bool value) async {
    _autoCheck = value;
    await AppStorage.writeBool('update_auto_check_v1', value);
  }

  static Future<void> setIncludeBeta(bool value) async {
    _includeBeta = value;
    await AppStorage.writeBool('update_include_beta_v1', value);
  }

  static Future<void> setInterval(UpdateInterval value) async {
    _interval = value;
    await AppStorage.write('update_interval_v1', value.name);
  }

  static const Duration _period = Duration(days: 1);

  static Future<void> checkIfDue() async {
    if (!_autoCheck || _checking) return;
    if (_lastCheck != null && DateTime.now().difference(_lastCheck!) < _period) {
      return;
    }
    await check();
  }

  static Future<UpdateResult> check({bool force = true}) async {
    if (_checking) {
      return const UpdateResult(
        UpdateStatus.failed,
        error: 'A check is already running.',
      );
    }
    _checking = true;
    HttpClient? client;
    try {
      final package = await PackageInfo.fromPlatform();
      final uri = Uri.parse('$_base?per_page=30');
      client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final request = await client.getUrl(uri);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      request.headers.set(HttpHeaders.userAgentHeader, 'Liva-Android-Updater');
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200) {
        throw HttpException('GitHub returned ${response.statusCode}');
      }
      final body = await utf8.decoder.bind(response).join();
      final releases = jsonDecode(body) as List<dynamic>;
      final candidates = releases
          .whereType<Map<String, dynamic>>()
          .where(
            (r) =>
                r['draft'] != true && (_includeBeta || r['prerelease'] != true),
          )
          .toList();
      candidates.sort((a, b) => _compareVersions(_versionOf(b), _versionOf(a)));
      UpdateRelease? selected;
      for (final item in candidates) {
        final version = _versionOf(item);
        if (_compareVersions(version, package.version) <= 0) continue;
        final assets = (item['assets'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
        final asset = await _selectAsset(assets);
        if (asset == null) continue;
        selected = UpdateRelease(
          version: version,
          tag: '${item['tag_name'] ?? version}',
          notes: '${item['body'] ?? ''}',
          prerelease: item['prerelease'] == true,
          apkUri: Uri.tryParse('${asset['browser_download_url']}'),
          assetName: '${asset['name']}',
        );
        break;
      }
      _lastCheck = DateTime.now();
      await AppStorage.write(
        'update_last_check_v1',
        _lastCheck!.toIso8601String(),
      );
      availableUpdate.value = selected;
      return selected == null
          ? const UpdateResult(UpdateStatus.upToDate)
          : UpdateResult(UpdateStatus.available, release: selected);
    } catch (e) {
      return UpdateResult(UpdateStatus.failed, error: e.toString());
    } finally {
      client?.close(force: true);
      _checking = false;
    }
  }

  static String _versionOf(Map<String, dynamic> item) =>
      '${item['tag_name'] ?? ''}'
          .replaceFirst(RegExp(r'^v'), '')
          .split('+')
          .first;

  static int _compareVersions(String a, String b) {
    final aa = RegExp(r'\d+')
        .allMatches(a)
        .map((m) => int.parse(m.group(0)!))
        .toList();
    final bb = RegExp(r'\d+')
        .allMatches(b)
        .map((m) => int.parse(m.group(0)!))
        .toList();
    for (var i = 0; i < 3; i++) {
      final x = i < aa.length ? aa[i] : 0;
      final y = i < bb.length ? bb[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  static Future<Map<String, dynamic>?> _selectAsset(
    List<Map<String, dynamic>> assets,
  ) async {
    final info = await DeviceInfoPlugin().androidInfo;
    final abi = info.supportedAbis.isEmpty ? '' : info.supportedAbis.first;
    final preferred = switch (abi) {
      'arm64-v8a' => 'arm64-v8a',
      'armeabi-v7a' => 'armeabi-v7a',
      'x86_64' => 'x86_64',
      _ => '',
    };
    final apk = assets
        .where((a) => '${a['name']}'.toLowerCase().endsWith('.apk'))
        .toList();
    if (preferred.isNotEmpty) {
      for (final a in apk) {
        if ('${a['name']}'.contains(preferred)) return a;
      }
    }
    for (final a in apk) {
      if ('${a['name']}' == 'app-release.apk') return a;
    }
    return apk.length == 1 ? apk.first : null;
  }

  static Future<void> downloadAndInstall(
    UpdateRelease release, {
    required void Function(int received, int total, double bytesPerSecond)
    onProgress,
  }) async {
    final uri = release.apkUri;
    if (uri == null) {
      throw StateError('No APK asset is available for this device.');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'Liva-Android-Updater');
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      if (response.statusCode != 200) {
        throw HttpException('Download failed: ${response.statusCode}');
      }
      final total = response.contentLength;
      final dir = Directory(
        (await _channel.invokeMethod<String>('updateDir'))!,
      );
      if (!await dir.exists()) await dir.create(recursive: true);
      final file = File('${dir.path}/liva-${release.version}.apk');
      final sink = file.openWrite();
      var received = 0;
      var lastBytes = 0;
      var lastTime = DateTime.now();
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        final now = DateTime.now();
        final elapsed = now.difference(lastTime).inMilliseconds;
        if (elapsed >= 500) {
          final speed = (received - lastBytes) * 1000 / elapsed;
          onProgress(received, total, speed);
          lastBytes = received;
          lastTime = now;
        }
      }
      await sink.flush();
      await sink.close();
      onProgress(received, total, 0);
      if (total > 0 && received != total) {
        throw const FileSystemException(
          'Downloaded APK size does not match the server response.',
        );
      }
      final installResult = await _channel.invokeMethod<String>('installApk', {
        'path': file.path,
      });
      if (installResult == 'permission_required') {
        throw PlatformException(
          code: 'INSTALL_PERMISSION_REQUIRED',
          message: 'Allow Liva to install unknown apps in Android settings, then return to Liva and tap Download & install again.',
        );
      }
    } finally {
      client.close(force: true);
    }
  }
}

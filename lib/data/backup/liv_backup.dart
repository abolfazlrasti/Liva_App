import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../storage/app_storage.dart';
import 'liv_crypto.dart';

export 'liv_crypto.dart' show BackupError, BackupException, LivCrypto;

/// Reads and writes the app data as an encrypted .liv file.
abstract final class LivBackup {
  static const String extension = 'liv';

  static Future<Uint8List> encode(String password) async {
    final data = <String, String>{};

    for (final key in AppStorage.backupKeys) {
      final value = await AppStorage.read(key);
      if (value != null && value.isNotEmpty) data[key] = value;
    }

    final json = jsonEncode({
      'app': 'liva',
      'created': DateTime.now().toIso8601String(),
      'data': data,
    });

    final bytes = await LivCrypto.seal(json, password);
    if (bytes.length > LivCrypto.maxFileBytes) {
      throw const BackupException(BackupError.tooLarge);
    }
    return bytes;
  }

  /// Opens the system save dialog. Returns false when the user cancels.
  static Future<bool> save(Uint8List bytes) async {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final name =
        'liva-${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}.$extension';

    // The dialog copies from a real file, so write a temporary one first.
    final temp = File('${Directory.systemTemp.path}/$name');
    await temp.writeAsBytes(bytes, flush: true);

    try {
      final path = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(sourceFilePath: temp.path),
      );
      return path != null;
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  /// Opens the file picker and checks the file name and header.
  /// Returns null when the user cancels.
  static Future<Uint8List?> pick() async {
    // No extension filter here: Android often does not know ".liv".
    final path = await FlutterFileDialog.pickFile(
      params: const OpenFileDialogParams(),
    );
    if (path == null) return null;

    final file = File(path);
    try {
      if (!path.toLowerCase().endsWith('.$extension')) {
        throw const BackupException(BackupError.wrongExtension);
      }
      if (await file.length() > LivCrypto.maxFileBytes) {
        throw const BackupException(BackupError.tooLarge);
      }
      final bytes = await file.readAsBytes();
      LivCrypto.checkHeader(bytes);
      return bytes;
    } finally {
      // The picker copied the file into the app cache; clean it up.
      if (await file.exists()) await file.delete();
    }
  }

  /// Replaces the app data. Nothing is written unless the whole file is valid.
  static Future<void> restore(Uint8List bytes, String password) async {
    final text = await LivCrypto.open(bytes, password);

    final data = <String, String>{};
    try {
      final root = jsonDecode(text) as Map<String, dynamic>;
      if (root['app'] != 'liva') throw const FormatException();
      final raw = root['data'] as Map<String, dynamic>;
      for (final key in AppStorage.backupKeys) {
        final value = raw[key];
        if (value == null) continue;
        data[key] = value as String;
      }
    } catch (_) {
      throw const BackupException(BackupError.invalidData);
    }

    // Keep the current data so a failed write can be rolled back.
    final previous = <String, String>{};
    for (final key in AppStorage.backupKeys) {
      final value = await AppStorage.read(key);
      if (value != null) previous[key] = value;
    }

    try {
      await _replace(data);
    } catch (_) {
      await _replace(previous);
      rethrow;
    }

    AppStorage.revision.value++;
  }

  static Future<void> _replace(Map<String, String> data) async {
    for (final key in AppStorage.backupKeys) {
      final value = data[key];
      if (value == null) {
        await AppStorage.remove(key);
      } else {
        await AppStorage.write(key, value);
      }
    }
  }
}

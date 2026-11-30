import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';

import '../storage/app_storage.dart';

/// Liva backup file (.liv): "LIV1" + gzip(JSON).
/// JSON = { app, version, created, data: { storageKey: rawString } }
abstract final class LivBackup {
  static const String extension = 'liv';
  static const int _version = 1;
  static const List<int> _magic = [0x4C, 0x49, 0x56, 0x31];

  static Future<Uint8List> encode() async {
    final data = <String, String>{};

    for (final key in AppStorage.backupKeys) {
      final value = await AppStorage.read(key);

      if (value != null && value.isNotEmpty) {
        data[key] = value;
      }
    }

    final json = jsonEncode({
      'app': 'liva',
      'version': _version,
      'created': DateTime.now().toIso8601String(),
      'data': data,
    });

    final packed = gzip.encode(utf8.encode(json));

    return Uint8List.fromList([
      ..._magic,
      ...packed,
    ]);
  }

  /// Restores app data from a Liva backup file.
  static Future<int> restore(Uint8List bytes) async {
    if (bytes.length < 8 ||
        bytes[0] != _magic[0] ||
        bytes[1] != _magic[1] ||
        bytes[2] != _magic[2] ||
        bytes[3] != _magic[3]) {
      throw const FormatException('Not a Liva backup file.');
    }

    final Object? decoded;

    try {
      decoded = jsonDecode(
        utf8.decode(
          gzip.decode(bytes.sublist(4)),
        ),
      );
    } catch (_) {
      throw const FormatException('The backup file is damaged.');
    }

    if (decoded is! Map ||
        decoded['app'] != 'liva' ||
        decoded['data'] is! Map) {
      throw const FormatException('Not a Liva backup file.');
    }

    final data = Map<String, dynamic>.from(
      decoded['data'] as Map,
    );

    var restored = 0;

    for (final key in AppStorage.backupKeys) {
      final value = data[key];

      if (value is String) {
        await AppStorage.write(key, value);
        restored++;
      } else {
        await AppStorage.remove(key);
      }
    }

    AppStorage.revision.value++;

    return restored;
  }

  /// Opens the system save dialog. Returns false when the user cancels.
  static Future<bool> export() async {
    final bytes = await encode();
    final now = DateTime.now();

    String two(int n) => n.toString().padLeft(2, '0');

    final name =
        'liva-${now.year}${two(now.month)}${two(now.day)}.$extension';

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

  /// Opens the file picker and restores the selected backup.
  /// Returns null when the user cancels.
  static Future<int?> import() async {
    // No extension filter on purpose: Android often does not know ".liv".
    // [restore] checks the file header itself.
    final path = await FlutterFileDialog.pickFile(
      params: const OpenFileDialogParams(),
    );

    if (path == null) return null;

    final file = File(path);

    try {
      return await restore(await file.readAsBytes());
    } finally {
      // The picker copied the file into the app cache; clean it up.
      if (await file.exists()) await file.delete();
    }
  }
}

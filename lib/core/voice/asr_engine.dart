import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';

/// Offline Persian speech recognition (TinyASR, GPL-3.0). Recording is done
/// natively (VoiceChannel.kt); the engine runs on a background isolate.
abstract final class AsrEngine {
  /// The engine is built for arm64 only; elsewhere voice entry is off.
  static final bool supported = Abi.current() == Abi.androidArm64;

  static const _channel = MethodChannel('com.example.liva/voice');

  static Future<bool> requestMic() async =>
      await _channel.invokeMethod<bool>('request') ?? false;

  static Future<void> start() => _channel.invokeMethod('start');

  /// Loudness of the last chunk, 0..1.
  static Future<double> level() async =>
      await _channel.invokeMethod<double>('level') ?? 0;

  static Future<void> cancel() => _channel.invokeMethod('cancel');

  static Future<String> stopAndTranscribe() async {
    final pcm = (await _channel.invokeMethod<String>('stop'))!;
    final files = (await _channel.invokeMapMethod<String, String>('models'))!;
    final asr = files['asr']!, vad = files['vad']!;
    return Isolate.run(() => _transcribe(asr, vad, pcm));
  }
}

typedef _AllocC = Pointer<Uint8> Function(IntPtr);
typedef _Alloc = Pointer<Uint8> Function(int);
typedef _FreeC = Void Function(Pointer<Uint8>, IntPtr);
typedef _Free = void Function(Pointer<Uint8>, int);
typedef _Run =
    Pointer<Uint8> Function(Pointer<Uint8>, Pointer<Uint8>, Pointer<Uint8>);
typedef _DropC = Void Function(Pointer<Uint8>);
typedef _Drop = void Function(Pointer<Uint8>);

String _transcribe(String asr, String vad, String pcm) {
  final lib = DynamicLibrary.open('libliva_asr.so');
  final alloc = lib.lookupFunction<_AllocC, _Alloc>('liva_alloc');
  final free = lib.lookupFunction<_FreeC, _Free>('liva_free');
  final run = lib.lookupFunction<_Run, _Run>('liva_transcribe');
  final drop = lib.lookupFunction<_DropC, _Drop>('liva_free_text');

  final args = [asr, vad, pcm].map((s) {
    final bytes = utf8.encode(s);
    final p = alloc(bytes.length + 1);
    p.asTypedList(bytes.length + 1)
      ..setAll(0, bytes)
      ..[bytes.length] = 0;
    return (p, bytes.length + 1);
  }).toList();

  final out = run(args[0].$1, args[1].$1, args[2].$1);
  for (final (p, n) in args) {
    free(p, n);
  }
  var length = 0;
  while (out[length] != 0) {
    length++;
  }
  final text = utf8.decode(out.asTypedList(length));
  drop(out);
  File(pcm).deleteSync(); // the recording is not kept
  if (!text.startsWith('+')) throw StateError(text.substring(1));
  return text.substring(1);
}

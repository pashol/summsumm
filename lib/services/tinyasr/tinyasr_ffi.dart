import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:summsumm/models/transcription_config.dart';

/// Thin wrapper around the C API of libtinyasr (include/tinyasr.h). Every call
/// blocks, so use it from a background isolate.
class TinyAsrLibrary {
  TinyAsrLibrary() : _lib = DynamicLibrary.open('libtinyasr.so');

  final DynamicLibrary _lib;

  late final _load = _lib.lookupFunction<
      Pointer<Void> Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Size),
      Pointer<Void> Function(Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>,
          int)>('tinyasr_load_file');
  late final _free = _lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('tinyasr_free');
  late final _fileNew = _lib.lookupFunction<
      Pointer<Void> Function(
          Pointer<Void>, Pointer<Utf8>, Uint32, Pointer<Utf8>, Size),
      Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>, int, Pointer<Utf8>,
          int)>('tinyasr_file_new');
  late final _filePush = _lib.lookupFunction<
      Void Function(Pointer<Void>, Pointer<Float>, Size),
      void Function(Pointer<Void>, Pointer<Float>, int)>('tinyasr_file_push');
  late final _fileFinish = _lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('tinyasr_file_finish');
  late final _fileNext = _lib.lookupFunction<
      Pointer<Utf8> Function(Pointer<Void>),
      Pointer<Utf8> Function(Pointer<Void>)>('tinyasr_file_next');
  late final _fileFree = _lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('tinyasr_file_free');
  late final _sessionNew = _lib.lookupFunction<
      Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>,
          Uint32, Int32, Pointer<Utf8>, Size),
      Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>, int,
          int, Pointer<Utf8>, int)>('tinyasr_session_new');
  late final _sessionPush = _lib.lookupFunction<
      Pointer<Utf8> Function(Pointer<Void>, Pointer<Float>, Size),
      Pointer<Utf8> Function(
          Pointer<Void>, Pointer<Float>, int)>('tinyasr_session_push');
  late final _sessionFinish = _lib.lookupFunction<
      Pointer<Utf8> Function(Pointer<Void>),
      Pointer<Utf8> Function(Pointer<Void>)>('tinyasr_session_finish');
  late final _sessionFree = _lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('tinyasr_session_free');

  late final _lidLoad = _lib.lookupFunction<
      Pointer<Void> Function(Pointer<Uint8>, Size),
      Pointer<Void> Function(Pointer<Uint8>, int)>('tinylid_load');
  late final _lidSetVad = _lib.lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Uint8>, Size),
      int Function(Pointer<Void>, Pointer<Uint8>, int)>('tinylid_set_vad');
  late final _lidDetect = _lib.lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Float>, Size, Pointer<Utf8>,
          Pointer<Utf8>, Size, Pointer<Float>),
      int Function(Pointer<Void>, Pointer<Float>, int, Pointer<Utf8>,
          Pointer<Utf8>, int, Pointer<Float>)>('tinylid_detect');
  late final _lidFree = _lib.lookupFunction<Void Function(Pointer<Void>),
      void Function(Pointer<Void>)>('tinylid_free');

  static const _errorLength = 512;

  Pointer<Void> _create(Pointer<Void> Function(Pointer<Utf8> error) create) {
    final error = calloc<Uint8>(_errorLength).cast<Utf8>();
    try {
      final result = create(error);
      if (result == nullptr) {
        throw StateError('TinyASR: ${error.toDartString()}');
      }
      return result;
    } finally {
      calloc.free(error);
    }
  }

  Pointer<Void> load(String asrPath, String vadPath) {
    final asr = asrPath.toNativeUtf8();
    final vad = vadPath.toNativeUtf8();
    try {
      return _create((e) => _load(asr, vad, e, _errorLength));
    } finally {
      calloc.free(asr);
      calloc.free(vad);
    }
  }

  void free(Pointer<Void> models) => _free(models);

  T _withBytes<T>(Uint8List bytes, T Function(Pointer<Uint8>) use) {
    final pointer = calloc<Uint8>(bytes.length);
    try {
      pointer.asTypedList(bytes.length).setAll(0, bytes);
      return use(pointer);
    } finally {
      calloc.free(pointer);
    }
  }

  /// Language identification. The model copies both buffers.
  Pointer<Void> lidLoad(Uint8List model, Uint8List vad) {
    final lid = _withBytes(model, (p) => _lidLoad(p, model.length));
    if (lid == nullptr ||
        _withBytes(vad, (p) => _lidSetVad(lid, p, vad.length)) != 0) {
      if (lid != nullptr) _lidFree(lid);
      throw StateError('TinyASR: cannot load the language detection model');
    }
    return lid;
  }

  /// Which of [candidates] is spoken, null without speech.
  String? lidDetect(
      Pointer<Void> lid, Float32List samples, Iterable<String> candidates) {
    final list = candidates.join(',').toNativeUtf8();
    final out = calloc<Uint8>(32).cast<Utf8>();
    try {
      final found = _withSamples(
          samples,
          (p) => _lidDetect(
              lid, p, samples.length, list, out, 32, nullptr));
      return found == 1 ? out.toDartString() : null;
    } finally {
      calloc.free(list);
      calloc.free(out);
    }
  }

  void lidFree(Pointer<Void> lid) => _lidFree(lid);

  T _withSamples<T>(Float32List samples, T Function(Pointer<Float>) use) {
    final pointer = calloc<Float>(samples.length);
    try {
      pointer.asTypedList(samples.length).setAll(0, samples);
      return use(pointer);
    } finally {
      calloc.free(pointer);
    }
  }

  List<Object?> _json(Pointer<Utf8> text) =>
      text == nullptr ? const [] : jsonDecode(text.toDartString()) as List;

  Pointer<Void> fileNew(Pointer<Void> models, String language) {
    final lang = language.toNativeUtf8();
    try {
      return _create((e) => _fileNew(models, lang, 0, e, _errorLength));
    } finally {
      calloc.free(lang);
    }
  }

  void filePush(Pointer<Void> file, Float32List samples) =>
      _withSamples(samples, (p) => _filePush(file, p, samples.length));

  void fileFinish(Pointer<Void> file) => _fileFinish(file);

  /// The words that are ready now.
  List<TranscriptWord> fileDrain(Pointer<Void> file) {
    final words = <TranscriptWord>[];
    for (var next = _fileNext(file);
        next != nullptr;
        next = _fileNext(file)) {
      words.addAll(_json(next).cast<Map<String, dynamic>>().map((w) =>
          TranscriptWord(
            text: w['text'] as String,
            startTime: (w['start'] as num).toDouble(),
            endTime: (w['end'] as num).toDouble(),
          )));
    }
    return words;
  }

  void fileFree(Pointer<Void> file) => _fileFree(file);

  Pointer<Void> sessionNew(Pointer<Void> models, String language) {
    final lang = language.toNativeUtf8();
    try {
      return _create((e) =>
          _sessionNew(models, lang, nullptr, 0, 0, e, _errorLength));
    } finally {
      calloc.free(lang);
    }
  }

  List<Object?> sessionPush(Pointer<Void> session, Float32List samples) =>
      _withSamples(
          samples, (p) => _json(_sessionPush(session, p, samples.length)));

  List<Object?> sessionFinish(Pointer<Void> session) =>
      _json(_sessionFinish(session));

  void sessionFree(Pointer<Void> session) => _sessionFree(session);
}

import 'dart:io';
import 'dart:isolate';

import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/services/ffmpeg_service.dart';
import 'package:summsumm/services/tinyasr/tinyasr_ffi.dart';
import 'package:summsumm/services/tinyasr/tinyasr_model_store.dart';
import 'package:summsumm/services/tinyasr/wav_reader.dart';

/// Transcribes a recording in a background isolate.
Future<List<TranscriptWord>> transcribeWithTinyAsr(
  TinyAsrModelPaths models,
  String language,
  String audioPath, {
  void Function(double fraction)? onProgress,
}) async {
  final wavPath = await convertAudioToWav(audioPath);
  final progress = ReceivePort()
    ..listen((fraction) => onProgress?.call(fraction as double));
  try {
    return await _run(models, language, wavPath, progress.sendPort);
  } finally {
    progress.close();
    try {
      await File(wavPath).delete();
    } catch (_) {}
  }
}

// Separate function so that the isolate closure captures only sendable values.
Future<List<TranscriptWord>> _run(
  TinyAsrModelPaths models,
  String language,
  String wavPath,
  SendPort progress,
) {
  return Isolate.run(() {
    final library = TinyAsrLibrary();
    final handle = library.load(models.asr, models.vad);
    try {
      final file = library.fileNew(handle, language);
      try {
        final words = <TranscriptWord>[];
        readWavInChunks(wavPath, (samples, fraction) {
          library.filePush(file, samples);
          words.addAll(library.fileDrain(file));
          progress.send(fraction);
        });
        library.fileFinish(file);
        words.addAll(library.fileDrain(file));
        return words;
      } finally {
        library.fileFree(file);
      }
    } finally {
      library.free(handle);
    }
  });
}

import 'dart:io';
import 'dart:isolate';

import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/services/ffmpeg_service.dart';
import 'package:summsumm/services/tinyasr/tinyasr_ffi.dart';
import 'package:summsumm/services/tinyasr/tinyasr_model_store.dart';
import 'package:summsumm/services/tinyasr/wav_reader.dart';

/// Transcribes a recording in a background isolate. With several languages in
/// [models], the one spoken first is used for the whole recording.
Future<List<TranscriptWord>> transcribeWithTinyAsr(
  TinyAsrModelPaths models,
  String audioPath, {
  void Function(double fraction)? onProgress,
}) async {
  final wavPath = await convertAudioToWav(audioPath);
  final progress = ReceivePort()
    ..listen((fraction) => onProgress?.call(fraction as double));
  try {
    return await _run(models, wavPath, progress.sendPort);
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
  String wavPath,
  SendPort progress,
) {
  return Isolate.run(() {
    final library = TinyAsrLibrary();
    final language = _detectLanguage(library, models, wavPath);
    final handle = library.load(models.asr[language]!, models.vad);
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

/// Looks for speech minute by minute, so that a silent start does not decide.
String _detectLanguage(
  TinyAsrLibrary library,
  TinyAsrModelPaths models,
  String wavPath,
) {
  final lidPath = models.lid;
  if (lidPath == null) return models.asr.keys.first;
  final lid = library.lidLoad(
      File(lidPath).readAsBytesSync(), File(models.vad).readAsBytesSync());
  try {
    String? found;
    readWavInChunks(wavPath, (samples, _) {
      found ??= library.lidDetect(lid, samples, models.asr.keys);
    }, chunkSamples: 60 * 16000);
    return models.asr.containsKey(found) ? found! : models.asr.keys.first;
  } finally {
    library.lidFree(lid);
  }
}

import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'package:ffmpeg_kit_flutter_new_audio/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_audio/return_code.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/services/model_download_manager.dart';

Future<String> _convertToDiarizationWav(String inputPath) async {
  final tempDir = await getTemporaryDirectory();
  final outputPath =
      '${tempDir.path}/sherpa_diarization_${DateTime.now().millisecondsSinceEpoch}.wav';

  if (Platform.isLinux) {
    final result = await Process.run('ffmpeg', [
      '-y', '-i', inputPath, '-vn', '-ac', '1', '-ar', '16000',
      '-acodec', 'pcm_s16le', outputPath,
    ]);
    if (result.exitCode != 0) {
      throw StateError('Failed to convert audio to WAV for diarization: ${result.stderr}');
    }
    return outputPath;
  }

  final cmd =
      '-y -i "$inputPath" -vn -ac 1 -ar 16000 -acodec pcm_s16le "$outputPath"';
  final session = await FFmpegKit.execute(cmd);
  final returnCode = await session.getReturnCode();

  if (!ReturnCode.isSuccess(returnCode)) {
    final logs = await session.getAllLogsAsString();
    throw StateError('Failed to convert audio to WAV for diarization: $logs');
  }

  return outputPath;
}

class SherpaDiarizationEngine {
  final ModelDownloadManager _downloadManager;
  String? _modelsDir;

  SherpaDiarizationEngine({ModelDownloadManager? downloadManager})
      : _downloadManager = downloadManager ?? ModelDownloadManager();

  Future<void> loadModel() async {
    if (isInitialized) return;

    // Download models if needed
    if (!await _downloadManager.isSegmentationModelAvailable()) {
      await _downloadManager.downloadSegmentationModel();
    }
    if (!await _downloadManager.isEmbeddingModelAvailable()) {
      await _downloadManager.downloadEmbeddingModel();
    }

    _modelsDir = await _downloadManager.getModelsDir();
  }

  Future<List<SpeakerSegment>> diarize(String audioPath) async {
    final modelsDir = _modelsDir;
    if (modelsDir == null) {
      throw StateError('Engine not initialized. Call loadModel() first.');
    }

    final file = File(audioPath);
    if (!await file.exists()) {
      throw StateError('Audio file not found: $audioPath');
    }

    String wavPath = audioPath;
    var needsCleanup = false;
    if (p.extension(audioPath).toLowerCase() != '.wav') {
      wavPath = await _convertToDiarizationWav(audioPath);
      needsCleanup = true;
    }

    try {
      return await _diarizeInBackground(modelsDir, wavPath);
    } finally {
      if (needsCleanup) {
        try {
          await File(wavPath).delete();
        } catch (_) {}
      }
    }
  }

  Future<void> dispose() async {
    _modelsDir = null;
  }

  bool get isInitialized => _modelsDir != null;
}

/// Diarization takes minutes for long recordings, so it must not run on the UI
/// isolate. Top-level, so that the closure captures only the two strings.
Future<List<SpeakerSegment>> _diarizeInBackground(
  String modelsDir,
  String wavPath,
) =>
    Isolate.run(() => _diarize(modelsDir, wavPath));

List<SpeakerSegment> _diarize(String modelsDir, String wavPath) {
  sherpa.initBindings();

  final diarization = sherpa.OfflineSpeakerDiarization(
    sherpa.OfflineSpeakerDiarizationConfig(
      segmentation: sherpa.OfflineSpeakerSegmentationModelConfig(
        pyannote: sherpa.OfflineSpeakerSegmentationPyannoteModelConfig(
          model: '$modelsDir/sherpa-onnx-pyannote-segmentation-3-0.onnx',
        ),
      ),
      embedding: sherpa.SpeakerEmbeddingExtractorConfig(
        model: '$modelsDir/speaker-embedding.onnx',
      ),
      clustering: const sherpa.FastClusteringConfig(
        numClusters: -1, // Auto-detect
        threshold: 0.5,
      ),
      minDurationOn: 0.2,
      minDurationOff: 0.5,
    ),
  );
  if (diarization.ptr == nullptr) {
    throw StateError('Failed to initialize diarization engine');
  }

  try {
    final waveData = sherpa.readWave(wavPath);
    if (diarization.sampleRate != waveData.sampleRate) {
      throw StateError(
        'Sample rate mismatch: expected ${diarization.sampleRate}, got ${waveData.sampleRate}',
      );
    }
    return [
      for (final s in diarization.process(samples: waveData.samples))
        SpeakerSegment(
          speakerLabel: 'Speaker ${s.speaker + 1}',
          startTime: s.start,
          endTime: s.end,
          text: '', // Text will be filled by caller
        ),
    ];
  } finally {
    diarization.free();
  }
}

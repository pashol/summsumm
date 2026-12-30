import 'dart:async';
import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/services/model_download_manager.dart';
import 'package:summsumm/services/sherpa_asr_engine.dart';
import 'package:summsumm/services/sherpa_diarization_engine.dart';
import 'package:summsumm/services/tinyasr/tinyasr_file_transcriber.dart';
import 'package:summsumm/services/tinyasr/tinyasr_model_store.dart';
import 'package:summsumm/services/tinyasr/tinyasr_support.dart';

typedef TranscriptionRunner = Future<String> Function(
  WhisperModelConfig config,
  String audioPath,
);

class OnDeviceTranscriptionService {
  final ModelDownloadManager _downloadManager;
  final SherpaAsrEngine _asrEngine;
  final SherpaDiarizationEngine _diarizationEngine;
  final TranscriptionRunner _transcriptionRunner;
  final TinyAsrModelStore _tinyAsrStore;
  final bool _tinyAsrSupported;
  bool _isInitialized = false;
  WhisperModelConfig? _modelConfig;
  String _tinyAsrLanguage = '';
  TinyAsrModelPaths? _tinyAsrModels;
  List<TranscriptWord> _words = const [];

  /// Words with timestamps of the last [transcribeFile] call. Empty with
  /// Whisper, which does not provide them.
  List<TranscriptWord> get words => _words;

  OnDeviceTranscriptionService({
    ModelDownloadManager? downloadManager,
    SherpaAsrEngine? asrEngine,
    SherpaDiarizationEngine? diarizationEngine,
    TranscriptionRunner? transcriptionRunner,
    TinyAsrModelStore? tinyAsrStore,
    bool? supportsTinyAsr,
  })  : _tinyAsrStore = tinyAsrStore ?? TinyAsrModelStore(),
        _tinyAsrSupported = supportsTinyAsr ?? tinyAsrSupported, _downloadManager = downloadManager ?? ModelDownloadManager(),
        _asrEngine = asrEngine ?? SherpaAsrEngine(),
        _diarizationEngine = diarizationEngine ?? SherpaDiarizationEngine(),
        _transcriptionRunner =
            transcriptionRunner ?? SherpaAsrEngine.transcribeInBackground;

  /// Uses TinyASR if [tinyAsrLanguage] is set and the device supports it,
  /// otherwise the Whisper model of [modelSize]. Can be called again after
  /// the settings changed.
  Future<void> initialize(
    ModelSize modelSize, {
    String tinyAsrLanguage = '',
  }) async {
    _isInitialized = false;
    _tinyAsrModels = null;
    _tinyAsrLanguage = _tinyAsrSupported ? tinyAsrLanguage : '';

    if (_tinyAsrLanguage.isNotEmpty) {
      if (!await _tinyAsrStore.isInstalled(_tinyAsrLanguage)) {
        await _tinyAsrStore.download(_tinyAsrLanguage);
      }
      _tinyAsrModels = await _tinyAsrStore.paths(_tinyAsrLanguage);
      _isInitialized = true;
      return;
    }

    if (!await _downloadManager.isModelAvailable(modelSize)) {
      await _downloadManager.downloadModel(modelSize);
    }

    _modelConfig = await _downloadManager.getModelConfig(modelSize);

    _isInitialized = true;
  }

  Future<String> transcribeFile(
    String audioPath, {
    bool diarize = false,
    void Function(String status, double? progress)? onProgress,
  }) async {
    if (!_isInitialized) {
      throw StateError('Service not initialized. Call initialize() first.');
    }

    onProgress?.call('Loading audio…', 0.1);
    onProgress?.call('Transcribing audio…', 0.3);

    final tinyAsrModels = _tinyAsrModels;
    _words = const [];
    final String transcript;
    if (tinyAsrModels != null) {
      _words = await transcribeWithTinyAsr(
        tinyAsrModels,
        _tinyAsrLanguage,
        audioPath,
        onProgress: (fraction) =>
            onProgress?.call('Transcribing audio…', 0.3 + 0.7 * fraction),
      );
      transcript = _words.map((w) => w.text).join(' ');
    } else {
      transcript = await _transcriptionRunner(_modelConfig!, audioPath);
    }

    onProgress?.call('Done', 1.0);
    return transcript;
  }

  Future<List<SpeakerSegment>> diarizeFile(String audioPath) async {
    await _diarizationEngine.loadModel();
    return await _diarizationEngine.diarize(audioPath);
  }

  Future<void> dispose() async {
    await _asrEngine.dispose();
    await _diarizationEngine.dispose();
    _downloadManager.dispose();
    _isInitialized = false;
    _modelConfig = null;
  }

  bool get isInitialized => _isInitialized;
}

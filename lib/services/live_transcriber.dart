import 'dart:typed_data';

import 'package:summsumm/models/transcription_config.dart';

/// Transcribes 16 kHz mono 16-bit PCM while it is being recorded.
abstract interface class LiveTranscriber {
  Stream<TranscriptSegment> get transcriptStream;
  Future<void> start({required String language});
  void onAudioData(Uint8List pcm16Data);
  Future<String> stop();
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/services/real_time_transcription_service.dart';
import 'package:summsumm/services/tinyasr/tinyasr_live_transcriber.dart';

final realTimeTranscriptionServiceProvider = Provider<RealTimeTranscriptionService>((ref) {
  final service = RealTimeTranscriptionService();
  ref.onDispose(() => service.dispose());
  return service;
});

final realTimeTranscriptStreamProvider = StreamProvider<TranscriptSegment>((ref) {
  final service = ref.watch(realTimeTranscriptionServiceProvider);
  return service.transcriptStream;
});

final tinyAsrLiveTranscriberProvider = Provider<TinyAsrLiveTranscriber>((ref) {
  final service = TinyAsrLiveTranscriber();
  ref.onDispose(() => service.dispose());
  return service;
});

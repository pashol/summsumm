import 'dart:typed_data';

/// Whisper in sherpa-onnx decodes at most 30 s per stream and silently drops
/// the rest, so longer audio has to be decoded in chunks.
const _maxChunkSeconds = 28;

/// How far back from the chunk limit to look for a quiet place to cut.
const _cutSearchSeconds = 5;

/// Decodes [samples] chunk by chunk and joins the non-empty texts.
String transcribeInChunks(
  Float32List samples,
  String Function(Float32List chunk) decode, {
  int sampleRate = 16000,
}) {
  final texts = <String>[];
  var start = 0;
  while (start < samples.length) {
    final end = _chunkEnd(samples, start, sampleRate);
    final text = decode(Float32List.sublistView(samples, start, end)).trim();
    if (text.isNotEmpty) texts.add(text);
    start = end;
  }
  return texts.join(' ');
}

/// End of the chunk beginning at [start]: the middle of the quietest 200 ms
/// near the chunk limit, so that words are rarely cut in half.
int _chunkEnd(Float32List samples, int start, int sampleRate) {
  final limit = start + _maxChunkSeconds * sampleRate;
  if (limit >= samples.length) return samples.length;

  final window = sampleRate ~/ 5;
  var bestEnergy = double.infinity;
  var bestEnd = limit;
  for (var pos = limit - window;
      pos >= limit - _cutSearchSeconds * sampleRate;
      pos -= window ~/ 2) {
    var energy = 0.0;
    for (var i = pos; i < pos + window; i++) {
      energy += samples[i] * samples[i];
    }
    if (energy < bestEnergy) {
      bestEnergy = energy;
      bestEnd = pos + window ~/ 2;
    }
  }
  return bestEnd;
}

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Converts little-endian 16-bit PCM to samples in [-1, 1].
Float32List pcm16ToFloat32(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final samples = Float32List(bytes.length ~/ 2);
  for (var i = 0; i < samples.length; i++) {
    samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return samples;
}

/// Reads a 16 kHz mono 16-bit WAV file piece by piece, so that hour-long
/// recordings are never held in memory as a whole.
void readWavInChunks(
  String path,
  void Function(Float32List samples, double fraction) onChunk, {
  int chunkSamples = 160000,
}) {
  final file = File(path).openSync();
  try {
    final length = file.lengthSync();
    final riff = file.readSync(12);
    if (riff.length < 12 || String.fromCharCodes(riff, 0, 4) != 'RIFF') {
      throw const FormatException('Not a WAV file');
    }
    while (true) {
      final header = file.readSync(8);
      if (header.length < 8) throw const FormatException('WAV without data');
      final size = ByteData.sublistView(header).getUint32(4, Endian.little);
      if (String.fromCharCodes(header, 0, 4) != 'data') {
        file.setPositionSync(file.positionSync() + size + (size & 1));
        continue;
      }
      final total = math.min(size, length - file.positionSync());
      var done = 0;
      while (done < total) {
        final bytes = file.readSync(math.min(chunkSamples * 2, total - done));
        if (bytes.isEmpty) break;
        done += bytes.length;
        onChunk(pcm16ToFloat32(bytes), done / total);
      }
      return;
    }
  } finally {
    file.closeSync();
  }
}

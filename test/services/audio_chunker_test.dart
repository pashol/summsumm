import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/services/audio_chunker.dart';

const _rate = 16000;

void main() {
  group('transcribeInChunks', () {
    test('decodes audio beyond 30 s completely, in chunks below 30 s', () {
      final samples = Float32List(95 * _rate);
      for (var i = 0; i < samples.length; i++) {
        samples[i] = i.toDouble();
      }
      final decoded = <double>[];

      transcribeInChunks(samples, (chunk) {
        expect(chunk.length, lessThan(30 * _rate));
        decoded.addAll(chunk);
        return 'x';
      });

      expect(decoded, orderedEquals(samples));
    });

    test('decodes short audio in one piece', () {
      final lengths = <int>[];
      final text = transcribeInChunks(Float32List(10 * _rate), (chunk) {
        lengths.add(chunk.length);
        return ' Hallo ';
      });

      expect(lengths, [10 * _rate]);
      expect(text, 'Hallo');
    });

    test('cuts in a pause near the chunk limit', () {
      final samples = Float32List(40 * _rate)..fillRange(0, 40 * _rate, 0.5);
      samples.fillRange(25 * _rate, 25 * _rate + _rate ~/ 2, 0);
      final lengths = <int>[];

      transcribeInChunks(samples, (chunk) {
        lengths.add(chunk.length);
        return '';
      });

      expect(lengths.first, inInclusiveRange(25 * _rate, 25.5 * _rate));
    });

    test('joins texts with spaces and skips empty chunks', () {
      final texts = ['Eins.', '  ', 'Zwei.'].iterator;
      final text = transcribeInChunks(Float32List(70 * _rate), (_) {
        texts.moveNext();
        return texts.current;
      });

      expect(text, 'Eins. Zwei.');
    });
  });
}

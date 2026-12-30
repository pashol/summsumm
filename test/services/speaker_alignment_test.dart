import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/services/speaker_alignment.dart';

TranscriptWord _w(String text, double start) =>
    TranscriptWord(text: text, startTime: start, endTime: start + 0.4);

SpeakerSegment _s(String speaker, double start, double end) => SpeakerSegment(
    speakerLabel: speaker, startTime: start, endTime: end, text: '');

List<String> _lines(List<SpeakerSegment> segments) =>
    [for (final s in segments) '${s.speakerLabel}: ${s.text}'];

void main() {
  test('words go to the speaker talking at that time, not by share of time',
      () {
    // Speaker 1 talks long but slowly, speaker 2 briefly but fast.
    final result = alignWordsToSpeakers(
      [_w('Also', 1), _w('gut.', 8), _w('Ja,', 10.1), _w('genau,', 10.6), _w('klar.', 11.2)],
      [_s('1', 0, 10), _s('2', 10, 12)],
    );

    expect(_lines(result), ['1: Also gut.', '2: Ja, genau, klar.']);
  });

  test('a word between segments goes to the nearest one', () {
    final result = alignWordsToSpeakers(
      [_w('eins', 1), _w('zwei', 4.2), _w('drei', 6)],
      [_s('1', 0, 4), _s('2', 6, 8)],
    );

    expect(_lines(result), ['1: eins zwei', '2: drei']);
  });

  test('joins consecutive segments of a speaker and drops silent ones', () {
    final result = alignWordsToSpeakers(
      [_w('a', 1), _w('b', 5)],
      [_s('1', 0, 2), _s('2', 2.5, 3), _s('1', 4, 6)],
    );

    expect(_lines(result), ['1: a b']);
    expect(result.single.startTime, 0);
    expect(result.single.endTime, 6);
  });
}

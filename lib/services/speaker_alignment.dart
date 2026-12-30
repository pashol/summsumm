import 'dart:math' as math;

import 'package:summsumm/models/transcription_config.dart';

/// Gives every word to the speaker segment it was said in (or the nearest one)
/// and returns one segment per speaker turn. [segments] must not be empty.
List<SpeakerSegment> alignWordsToSpeakers(
  List<TranscriptWord> words,
  List<SpeakerSegment> segments,
) {
  final texts = [for (var i = 0; i < segments.length; i++) <String>[]];
  for (final word in words) {
    final time = (word.startTime + word.endTime) / 2;
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < segments.length; i++) {
      final distance = math.max(
          0.0,
          math.max(segments[i].startTime - time, time - segments[i].endTime));
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    texts[best].add(word.text);
  }

  final turns = <SpeakerSegment>[];
  for (var i = 0; i < segments.length; i++) {
    if (texts[i].isEmpty) continue;
    final segment = segments[i];
    final previous = turns.isEmpty ? null : turns.last;
    final sameSpeaker = previous?.speakerLabel == segment.speakerLabel;
    final turn = SpeakerSegment(
      speakerLabel: segment.speakerLabel,
      startTime: sameSpeaker ? previous!.startTime : segment.startTime,
      endTime: segment.endTime,
      text: [if (sameSpeaker) previous!.text, ...texts[i]].join(' '),
    );
    if (sameSpeaker) turns.removeLast();
    turns.add(turn);
  }
  return turns;
}

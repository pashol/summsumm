enum TranscriptionStrategy { cloud, onDevice }

enum ModelSize { tiny, base, small }

enum DownloadStatus { pending, downloading, extracting, completed, failed, cancelled }

enum DownloadType { 
  whisperTiny, 
  whisperBase, 
  whisperSmall, 
  streaming, 
  segmentation, 
  embedding 
}

class DownloadProgress {
  final DownloadType type;
  final double fraction;
  final DownloadStatus status;

  const DownloadProgress({
    required this.type,
    required this.fraction,
    required this.status,
  });
  
  ModelSize? get modelSize => switch (type) {
    DownloadType.whisperTiny => ModelSize.tiny,
    DownloadType.whisperBase => ModelSize.base,
    DownloadType.whisperSmall => ModelSize.small,
    _ => null,
  };
}

class WhisperModelConfig {
  final String encoderPath;
  final String decoderPath;
  final String tokensPath;
  final int sampleRate;
  final int featureDim;

  const WhisperModelConfig({
    required this.encoderPath,
    required this.decoderPath,
    required this.tokensPath,
    this.sampleRate = 16000,
    this.featureDim = 80,
  });
}

class TranscriptSegment {
  final String text;
  final double startTime;
  final double endTime;
  final String? speakerLabel;
  final bool isFinal;

  const TranscriptSegment({
    required this.text,
    required this.startTime,
    required this.endTime,
    this.speakerLabel,
    required this.isFinal,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TranscriptSegment &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          startTime == other.startTime &&
          endTime == other.endTime &&
          speakerLabel == other.speakerLabel &&
          isFinal == other.isFinal;

  @override
  int get hashCode => Object.hash(text, startTime, endTime, speakerLabel, isFinal);
}

class SpeakerSegment {
  final String speakerLabel;
  final double startTime;
  final double endTime;
  final String text;

  const SpeakerSegment({
    required this.speakerLabel,
    required this.startTime,
    required this.endTime,
    required this.text,
  });

  Map<String, dynamic> toJson() {
    return {
      'speakerLabel': speakerLabel,
      'startTime': startTime,
      'endTime': endTime,
      'text': text,
    };
  }

  factory SpeakerSegment.fromJson(Map<String, dynamic> json) {
    return SpeakerSegment(
      speakerLabel: json['speakerLabel'] as String? ?? 'Unknown',
      startTime: (json['startTime'] as num?)?.toDouble() ?? 0.0,
      endTime: (json['endTime'] as num?)?.toDouble() ?? 0.0,
      text: json['text'] as String? ?? '',
    );
  }
}

class TranscriptWord {
  final String text;
  final double startTime;
  final double endTime;

  const TranscriptWord({
    required this.text,
    required this.startTime,
    required this.endTime,
  });
}

class StreamingModelConfig {
  final String name;
  final String url;
  final String encoderFile;
  final String decoderFile;
  final String joinerFile;
  final String tokensFile;
  final int sampleRate;
  final String language;

  const StreamingModelConfig({
    required this.name,
    required this.url,
    required this.encoderFile,
    required this.decoderFile,
    required this.joinerFile,
    required this.tokensFile,
    this.sampleRate = 16000,
    required this.language,
  });
}

/// Engine for on-device transcription.
enum OnDeviceEngine { tinyAsr, whisper }

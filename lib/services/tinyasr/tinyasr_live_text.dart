/// Turns the events of a TinyASR live session into the transcript.
class TinyAsrLiveText {
  final _committed = <String>[];

  String get committed => _committed.join(' ');

  /// The words not final yet.
  String partial = '';

  /// Applies [events] and returns the newly final text.
  String apply(List<Object?> events) {
    final added = <String>[];
    for (final event in events.cast<Map<Object?, Object?>>()) {
      switch (event['type']) {
        case 'commit':
          added.addAll(_words(event['words']));
          partial = '';
        case 'replace':
          _committed.clear();
          added
            ..clear()
            ..addAll(_words(event['words']));
          partial = '';
        case 'partial':
          partial = [..._words(event['open']), ..._words(event['tail'])]
              .join(' ');
      }
    }
    _committed.addAll(added);
    return added.join(' ');
  }

  static Iterable<String> _words(Object? words) =>
      (words as List? ?? const []).map((w) => (w as Map)['text'] as String);
}

import 'dart:convert';

import '../models/library_rag.dart';
import 'library_rag_service.dart';

/// A library item offered to the model, with the passages found in it.
class LibraryContextSource {
  final LibraryCitation citation;
  final List<String> passages;

  const LibraryContextSource(this.citation, this.passages);
}

/// Instruction for the model that goes with [buildLibraryContext].
const citeSourcesInstruction =
    'Each source starts with its number in brackets. After each statement, add '
    'the number of the source it comes from, for example [1]. Name only sources '
    'you actually used.';

/// The items [search] found, best first.
List<LibraryContextSource> contextSources(LibraryRagSearchResult search) {
  final sources = <String, LibraryContextSource>{};
  for (final chunk in search.chunks) {
    final metadata = chunk.metadata;
    if (metadata == null || metadata.isEmpty) continue;
    final decoded = jsonDecode(metadata) as Map<String, dynamic>;
    final id = decoded['libraryItemId'] as String?;
    if (id == null) continue;
    sources
        .putIfAbsent(
          id,
          () => LibraryContextSource(
            LibraryCitation(
              libraryItemId: id,
              title: decoded['title'] as String? ?? 'Untitled',
              sourceKind: LibrarySourceKind.values.byName(
                decoded['sourceKind'] as String,
              ),
              contentType: LibraryContentType.values.byName(
                decoded['contentType'] as String,
              ),
              excerpt: chunk.content,
            ),
            [],
          ),
        )
        .passages
        .add(chunk.content.trim());
  }
  return sources.values.toList();
}

/// Numbered plain text. The engine's own text wraps passages in XML and JSON
/// that costs tokens and that small models trip over.
String buildLibraryContext(
  LibraryRagSearchResult search,
  List<LibraryContextSource> sources,
) {
  if (sources.isEmpty) return search.contextText;
  return [
    for (final (index, source) in sources.indexed)
      '[${index + 1}] ${source.citation.title}\n${source.passages.join('\n...\n')}',
  ].join('\n\n');
}

/// Numbers in brackets, but not Markdown links.
final _markerPattern = RegExp(
  r'\[(?:(?:Quellen?|Sources?)\s*)?(\d{1,2}(?:\s*[,;]\s*\d{1,2})*)\](?!\()',
  caseSensitive: false,
);

/// For chat history, where the numbers of earlier turns would be mistaken for
/// the current sources.
String withoutSourceMarkers(String text) =>
    text.replaceAll(RegExp(' ?${_markerPattern.pattern}', caseSensitive: false), '');

/// Which of [sources] the [answer] is based on. The markers in the returned
/// text are renumbered to match the order of the citations.
({String content, List<LibraryCitation> citations}) resolveAnswerSources(
  String answer,
  List<LibraryContextSource> sources,
) {
  final order = <int>[];
  final content = answer.replaceAllMapped(_markerPattern, (match) {
    final numbers = [
      for (final number in match[1]!.split(RegExp(r'[,;]')))
        int.parse(number.trim()),
    ];
    if (numbers.any((n) => n < 1 || n > sources.length)) return match[0]!;
    return numbers.map((number) {
      if (!order.contains(number)) order.add(number);
      return '[${order.indexOf(number) + 1}]';
    }).join();
  });

  final words = _contentWords(answer);
  final used = order.isNotEmpty
      ? [for (final number in order) sources[number - 1]]
      : _sourcesByOverlap(words, sources);
  return (
    content: content,
    citations: [
      for (final source in used)
        LibraryCitation(
          libraryItemId: source.citation.libraryItemId,
          title: source.citation.title,
          sourceKind: source.citation.sourceKind,
          contentType: source.citation.contentType,
          excerpt: _bestPassage(words, source),
        ),
    ],
  );
}

/// For models that leave out the numbers: the sources that share clearly the
/// most words with the answer, or none if the answer is not about them.
List<LibraryContextSource> _sourcesByOverlap(
  Set<String> words,
  List<LibraryContextSource> sources,
) {
  if (sources.length < 2) return sources;
  if (words.isEmpty) return const [];
  final shares = [
    for (final source in sources)
      words.intersection(_contentWords(source.passages.join(' '))).length /
          words.length,
  ];
  final best = shares.reduce((a, b) => a > b ? a : b);
  if (best < 0.4) return const [];
  return [
    for (final (index, source) in sources.indexed)
      if (shares[index] >= best * 0.8) source,
  ];
}

String _bestPassage(Set<String> words, LibraryContextSource source) {
  var best = source.passages.first;
  var bestCount = 0;
  for (final passage in source.passages) {
    final count = words.intersection(_contentWords(passage)).length;
    if (count > bestCount) {
      best = passage;
      bestCount = count;
    }
  }
  return best;
}

final _wordPattern = RegExp(r'[\p{L}\p{N}]+', unicode: true);

/// Numbers and longer words; short ones are mostly articles and the like.
Set<String> _contentWords(String text) => {
      for (final match in _wordPattern.allMatches(text.toLowerCase()))
        if (match[0]!.length > 3 || int.tryParse(match[0]!) != null) match[0]!,
    };

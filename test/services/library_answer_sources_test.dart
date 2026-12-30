import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/services/library_answer_sources.dart';
import 'package:summsumm/services/library_rag_service.dart';

LibraryRagSearchChunk _chunk(String title, String content) =>
    LibraryRagSearchChunk(
      sourceId: title.hashCode,
      content: content,
      metadata: jsonEncode({
        'libraryItemId': title,
        'sourceKind': 'document',
        'contentType': 'document',
        'title': title,
      }),
    );

void main() {
  final search = LibraryRagSearchResult(
    contextText: '<xml>',
    chunks: [
      _chunk('Protokoll', 'Der Vorsitzende erinnert an das Skirennen.'),
      _chunk('Webseite', 'Was sagst du dazu? Heiss diskutiert. Jetzt melden.'),
      _chunk('Protokoll', 'Anna und Theo sind Eltern von Felix geworden.'),
      _chunk('Anleitung', 'Den Kontrast stellst du im Menü Bild ein.'),
    ],
  );
  final sources = contextSources(search);

  List<String> titles(String answer) => [
        for (final c in resolveAnswerSources(answer, sources).citations) c.title,
      ];

  test('context numbers each source once', () {
    final context = buildLibraryContext(search, sources);

    expect(context, startsWith('[1] Protokoll\nDer Vorsitzende'));
    expect(context, contains('[2] Webseite'));
    expect(context, contains('[3] Anleitung'));
    expect(context, isNot(contains('libraryItemId')));
  });

  test('only cited sources remain and numbers match their order', () {
    final result = resolveAnswerSources(
      'Im Menü Bild [3]. Felix ist das Kind von Anna und Theo [1, 3].',
      sources,
    );

    expect(
      result.content,
      'Im Menü Bild [1]. Felix ist das Kind von Anna und Theo [2][1].',
    );
    expect(result.citations.map((c) => c.title), ['Anleitung', 'Protokoll']);
    expect(result.citations.last.excerpt, contains('Eltern von Felix'));
  });

  test('without numbers the source closest to the answer is used', () {
    expect(titles('Felix ist der Sohn; Anna und Theo sind die Eltern.'), [
      'Protokoll',
    ]);
  });

  test('an answer without support names no source', () {
    expect(
      titles('Dazu konnte ich nicht genügend Informationen finden.'),
      isEmpty,
    );
  });

  test('leaves other brackets alone', () {
    const answer = 'Siehe [9] und [1](https://example.org).';
    expect(resolveAnswerSources(answer, sources).content, answer);
  });

  test('markers are removed from history', () {
    expect(withoutSourceMarkers('Ja [1]. Nein [2][3].'), 'Ja. Nein.');
  });
}

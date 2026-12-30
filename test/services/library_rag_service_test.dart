import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_rag_engine/mobile_rag_engine.dart';
import 'package:summsumm/services/library_rag_service.dart';

void main() {
  test('initialize is idempotent', () async {
    final client = FakeLibraryRagClient();
    final service = LibraryRagService(client: client);

    await service.initialize();
    await service.initialize();

    expect(client.initializeCalls, 1);
  });

  test('addSource delegates metadata and title', () async {
    final client = FakeLibraryRagClient();
    final service = LibraryRagService(client: client);

    final id = await service.addSource(
      text: 'hello world',
      title: 'Greeting',
      metadataJson: '{"id":"a"}',
    );

    expect(id, 1);
    expect(client.lastText, 'hello world');
    expect(client.lastName, 'Greeting');
    expect(client.lastMetadata, '{"id":"a"}');
  });

  test('search keeps relevance order and returns only included chunks', () async {
    final rag = _RecordingRag();
    MobileRag.setMockInstance(rag);
    addTearDown(() => MobileRag.setMockInstance(null));

    final result = await MobileLibraryRagClient()
        .search('question', tokenBudget: 800);

    // Any expansion makes the engine re-sort hits by source id.
    expect(rag.searchArguments![#adjacentChunks], 0);
    expect(rag.searchArguments![#tokenBudget], 800);
    // Hits that did not fit into the context must not be cited.
    expect(result.chunks.map((c) => c.sourceId), [1]);
  });
}

ChunkSearchResult _chunk(int sourceId) => ChunkSearchResult(
  chunkId: sourceId,
  sourceId: sourceId,
  chunkIndex: 0,
  content: 'content $sourceId',
  chunkType: 'general',
  similarity: 1,
);

class _FakeEngine implements RagEngine {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingRag implements MobileRag {
  Map<Symbol, dynamic>? searchArguments;

  @override
  final RagEngine engine = _FakeEngine();

  @override
  bool get isIndexReady => true;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #searchHybridWithContext) {
      searchArguments = invocation.namedArguments;
      return Future.value(
        RagSearchResult(
          chunks: [_chunk(1), _chunk(2)],
          context: AssembledContext(
            text: 'text',
            includedChunks: [_chunk(1)],
            estimatedTokens: 0,
            remainingBudget: 0,
          ),
        ),
      );
    }
    return super.noSuchMethod(invocation);
  }
}

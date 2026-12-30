import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/models/app_settings.dart';
import 'package:summsumm/models/library_rag.dart';
import 'package:summsumm/models/meeting.dart';
import 'package:summsumm/providers/library_rag_provider.dart';
import 'package:summsumm/providers/local_llm_provider.dart';
import 'package:summsumm/providers/meeting_chat_provider.dart';
import 'package:summsumm/providers/meeting_provider.dart';
import 'package:summsumm/providers/settings_provider.dart';
import 'package:summsumm/services/ai_service.dart';
import 'package:summsumm/services/library_rag_metadata_store.dart';
import 'package:summsumm/services/library_rag_repository.dart';
import 'package:summsumm/services/library_rag_service.dart';
import 'package:summsumm/services/local_llm_service.dart';

void main() {
  test('initial state has empty messages and is not streaming', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final state = container.read(meetingChatProvider('test-id'));
    expect(state.messages, isEmpty);
    expect(state.isStreaming, false);
    expect(state.error, isNull);
  });

  test('different meetingIds get independent state', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final aNotifier = container.read(meetingChatProvider('a').notifier);
    final bNotifier = container.read(meetingChatProvider('b').notifier);
    expect(aNotifier, isNot(same(bNotifier)));
  });

  test('RAG fallback when meeting not indexed uses cloud path', () async {
    final fakeAiService = _FakeAiService(['Cloud answer']);
    final fakeMetadataStore = _FakeLibraryRagMetadataStore();
    final container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWith(_LoadedSettings.new),
        aiServiceProvider.overrideWithValue(fakeAiService),
        libraryRagMetadataStoreProvider.overrideWithValue(fakeMetadataStore),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(meetingChatProvider('meeting-1').notifier);

    await notifier.sendMessage(
      'What was discussed?',
      transcript: 'Test transcript',
      meetingId: 'meeting-1',
    );
    await _flushAsyncEvents();

    expect(fakeAiService.calls, hasLength(1));
    final prompt = fakeAiService.calls.first
        .map((message) => message['content'].toString())
        .join('\n');
    expect(prompt, contains('Test transcript'));
    expect(prompt, contains('Answer questions about this meeting concisely'));

    final state = container.read(meetingChatProvider('meeting-1'));
    expect(state.isStreaming, isFalse);
    expect(state.messages.last.content, 'Cloud answer');
  });

  test('local AI routing uses local stream when enabled', () async {
    final fakeLocalLlm = _FakeLocalLlmService(['Local answer']);
    final fakeMetadataStore = _FakeLibraryRagMetadataStore();
    final container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWith(_LocalAiSettings.new),
        localLlmServiceProvider.overrideWithValue(fakeLocalLlm),
        libraryRagMetadataStoreProvider.overrideWithValue(fakeMetadataStore),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(meetingChatProvider('meeting-1').notifier);

    await notifier.sendMessage(
      'What was discussed?',
      transcript: 'Test transcript',
      meetingId: 'meeting-1',
    );
    await _flushAsyncEvents();

    expect(fakeLocalLlm.streamChatCalls, hasLength(1));
    final state = container.read(meetingChatProvider('meeting-1'));
    expect(state.messages.last.content, 'Local answer');
    expect(state.isStreaming, isFalse);
  });

  test('local meeting chat passes the full small-budget context', () async {
    final client = _RecordingRagClient('${'x' * 2500} best passage');
    final llm = _FakeLocalLlmService(['Answer']);
    final container = _indexedLocalContainer(client, llm, 'Transcript');

    await container.read(meetingChatProvider('m').notifier).sendMessage(
      'Question',
      transcript: 'Transcript',
      meetingId: 'm',
    );
    await _flushAsyncEvents();

    expect(client.tokenBudgets, [localContextTokenBudget]);
    expect(
      llm.streamChatCalls.single['systemPrompt'],
      contains('best passage'),
    );
  });

  test('outdated index is ignored in favour of the current transcript',
      () async {
    final client = _RecordingRagClient('Old context');
    final llm = _FakeLocalLlmService(['Answer']);
    final container = _indexedLocalContainer(client, llm, 'Old transcript');

    await container.read(meetingChatProvider('m').notifier).sendMessage(
      'Question',
      transcript: 'New transcript',
      meetingId: 'm',
    );
    await _flushAsyncEvents();

    expect(client.tokenBudgets, isEmpty);
    expect(
      llm.streamChatCalls.single['systemPrompt'],
      contains('New transcript'),
    );
  });

  test('a local model that fails to load ends the loading state', () async {
    final container = _indexedLocalContainer(
      FakeLibraryRagClient(),
      _FakeLocalLlmService([], loadError: StateError('gpu init failed')),
      'Transcript',
    );

    await container.read(meetingChatProvider('m').notifier).sendMessage(
      'Question',
      transcript: 'Transcript',
      meetingId: 'm',
    );

    final state = container.read(meetingChatProvider('m'));
    expect(state.isStreaming, isFalse);
    expect(state.error, contains('gpu init failed'));
    expect(state.messages.single.content, 'Question');
  });

  test('a missing document file ends the loading state', () async {
    final container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWith(_LoadedSettings.new),
        aiServiceProvider.overrideWithValue(_FakeAiService([])),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(meetingChatProvider('doc-1').notifier)
        .sendDocumentMessage(
          'Question',
          document: _document(path: '/does/not/exist.pdf'),
        );

    final state = container.read(meetingChatProvider('doc-1'));
    expect(state.isStreaming, isFalse);
    expect(state.error, isNotNull);
    expect(state.messages.single.content, 'Question');
  });

  test('local chat sends only recent history', () async {
    final llm = _FakeLocalLlmService([for (var i = 1; i <= 5; i++) 'A$i']);
    final container =
        _indexedLocalContainer(FakeLibraryRagClient(), llm, 'Transcript');
    final notifier = container.read(meetingChatProvider('m').notifier);

    for (var i = 1; i <= 5; i++) {
      await notifier.sendMessage(
        'Q$i',
        transcript: 'Transcript',
        meetingId: 'm',
      );
      await _flushAsyncEvents();
    }

    final sent = llm.streamChatCalls.last['messages'] as List;
    expect(
      sent.map((m) => (m as Map)['content']),
      ['Q2', 'A2', 'Q3', 'A3', 'Q4', 'A4', 'Q5'],
    );
  });

  test('document follow-ups resend the file with the chat history', () async {
    final dir = Directory.systemTemp.createTempSync('meeting_chat_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/doc.pdf')..writeAsBytesSync([1, 2, 3]);
    final fakeAiService = _FakeAiService(['First answer', 'Second answer']);
    final container = ProviderContainer(
      overrides: [
        settingsProvider.overrideWith(_LoadedSettings.new),
        aiServiceProvider.overrideWithValue(fakeAiService),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(meetingChatProvider('doc-1').notifier);
    final document = _document(path: file.path);

    await notifier.sendDocumentMessage('First question', document: document);
    await _flushAsyncEvents();
    await notifier.sendDocumentMessage('Second question', document: document);
    await _flushAsyncEvents();

    final messages = fakeAiService.calls[1];
    expect(messages.map((m) => m['role']), [
      'system',
      'user',
      'assistant',
      'user',
    ]);
    final firstContent = messages[1]['content'] as List;
    expect(firstContent.first['file']['file_data'], endsWith('AQID'));
    expect(firstContent.last['text'], 'First question');
    expect(messages.last['content'], 'Second question');
  });

  test('local AI answers document questions without the cloud', () async {
    final fakeAiService = _FakeAiService([]);
    final fakeLocalLlm = _FakeLocalLlmService(['Local answer']);
    final container = _localDocumentContainer(
      fakeAiService,
      fakeLocalLlm,
      extractedText: 'Extracted document text',
    );

    await container
        .read(meetingChatProvider('doc-1').notifier)
        .sendDocumentMessage('Question', document: _document());
    await _flushAsyncEvents();

    expect(fakeAiService.calls, isEmpty);
    expect(
      fakeLocalLlm.streamChatCalls.single['systemPrompt'],
      contains('Extracted document text'),
    );
    final state = container.read(meetingChatProvider('doc-1'));
    expect(state.messages.map((m) => m.content), ['Question', 'Local answer']);
    expect(state.isStreaming, isFalse);
  });

  test('local AI reports documents without text instead of using the cloud',
      () async {
    final fakeAiService = _FakeAiService([]);
    final container = _localDocumentContainer(
      fakeAiService,
      _FakeLocalLlmService([]),
      extractedText: '',
    );

    await container
        .read(meetingChatProvider('doc-1').notifier)
        .sendDocumentMessage('Question', document: _document());

    expect(fakeAiService.calls, isEmpty);
    final state = container.read(meetingChatProvider('doc-1'));
    expect(state.isStreaming, isFalse);
    expect(state.error, contains('No text could be extracted'));
    expect(state.messages.single.content, 'Question');
  });
}

ProviderContainer _indexedLocalContainer(
  LibraryRagClient client,
  LocalLlmService localLlm,
  String indexedText,
) {
  final container = ProviderContainer(
    overrides: [
      settingsProvider.overrideWith(_LocalAiSettings.new),
      localLlmServiceProvider.overrideWithValue(localLlm),
      libraryRagServiceProvider.overrideWithValue(
        LibraryRagService(client: client),
      ),
      libraryRagMetadataStoreProvider.overrideWithValue(
        _FakeLibraryRagMetadataStore(
          LibraryRagMetadata(
            sources: [
              IndexedLibrarySource(
                libraryItemId: 'm',
                ragSourceId: 1,
                sourceKind: LibrarySourceKind.meeting,
                contentType: LibraryContentType.transcript,
                title: 'Meeting',
                contentHash: libraryContentHash(indexedText),
                contentLength: indexedText.length,
                indexedAt: DateTime.utc(2026),
              ),
            ],
          ),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

class _RecordingRagClient extends FakeLibraryRagClient {
  _RecordingRagClient(this.contextText);

  final String contextText;
  final List<int> tokenBudgets = [];

  @override
  Future<LibraryRagSearchResult> search(
    String query, {
    List<int>? sourceIds,
    int tokenBudget = 3000,
  }) async {
    tokenBudgets.add(tokenBudget);
    return LibraryRagSearchResult(contextText: contextText, chunks: const []);
  }
}

Meeting _document({String path = '/doc.pdf'}) => Meeting(
  id: 'doc-1',
  createdAt: DateTime(2026),
  durationSec: 0,
  audioPath: path,
  title: 'Doc',
  status: MeetingStatus.recorded,
  type: MeetingType.document,
);

ProviderContainer _localDocumentContainer(
  AiService aiService,
  LocalLlmService localLlm, {
  required String extractedText,
}) {
  final metadataStore = _FakeLibraryRagMetadataStore();
  final container = ProviderContainer(
    overrides: [
      settingsProvider.overrideWith(_LocalAiSettings.new),
      aiServiceProvider.overrideWithValue(aiService),
      localLlmServiceProvider.overrideWithValue(localLlm),
      libraryRagMetadataStoreProvider.overrideWithValue(metadataStore),
      libraryRagRepositoryProvider.overrideWithValue(
        LibraryRagRepository(
          ragService: LibraryRagService(client: FakeLibraryRagClient()),
          metadataStore: metadataStore,
          documentTextExtractor: (_) async => extractedText,
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _flushAsyncEvents() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

class _LoadedSettings extends Settings {
  @override
  AppSettings build() => const AppSettings.defaults().copyWith(
    provider: 'openai',
    openaiModel: 'gpt-5.4-mini',
  );

  @override
  Future<void> load() async {}

  @override
  Future<String?> getApiKey(String provider) async => 'test-key';
}

class _LocalAiSettings extends Settings {
  @override
  AppSettings build() => const AppSettings.defaults().copyWith(
    provider: 'openai',
    openaiModel: 'gpt-5.4-mini',
    localAiEnabled: true,
  );

  @override
  Future<void> load() async {}

  @override
  Future<String?> getApiKey(String provider) async => 'test-key';
}

class _FakeAiService extends AiService {
  _FakeAiService(this._responses);

  final List<String> _responses;
  final List<List<Map<String, dynamic>>> calls = [];
  var _index = 0;

  @override
  Stream<String> streamCompletion({
    required String apiKey,
    required String model,
    required List<Map<String, dynamic>> messages,
    required String provider,
  }) async* {
    calls.add(messages);
    yield _responses[_index++];
  }
}

class _FakeLibraryRagMetadataStore extends LibraryRagMetadataStore {
  _FakeLibraryRagMetadataStore([this._metadata = const LibraryRagMetadata()]);

  final LibraryRagMetadata _metadata;

  @override
  Future<LibraryRagMetadata> load() async => _metadata;
}

class _FakeLocalLlmService extends LocalLlmService {
  final List<String> _responses;
  final List<Map<String, dynamic>> streamChatCalls = [];
  var _index = 0;

  final Object? loadError;

  _FakeLocalLlmService(this._responses, {this.loadError});

  @override
  Future<bool> isModelInstalled() async => true;

  @override
  Future<void> ensureModelLoaded() async {
    if (loadError != null) throw loadError!;
  }

  @override
  Stream<String> streamChat({
    required String systemPrompt,
    required List<Map<String, dynamic>> messages,
  }) async* {
    streamChatCalls.add({
      'systemPrompt': systemPrompt,
      'messages': messages,
    });
    yield _responses[_index++];
  }
}

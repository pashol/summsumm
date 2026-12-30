import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/models/app_settings.dart';
import 'package:summsumm/models/chat_message.dart';
import 'package:summsumm/models/chat_session.dart';
import 'package:summsumm/models/library_rag.dart';
import 'package:summsumm/providers/ask_library_chat_provider.dart';
import 'package:summsumm/providers/ask_library_session_provider.dart';
import 'package:summsumm/providers/chat_repository_provider.dart';
import 'package:summsumm/providers/library_rag_provider.dart';
import 'package:summsumm/providers/models_provider.dart';
import 'package:summsumm/providers/settings_provider.dart';
import 'package:summsumm/services/ai_service.dart';
import 'package:summsumm/services/chat_repository.dart';
import 'package:summsumm/services/library_rag_metadata_store.dart';
import 'package:summsumm/services/library_rag_repository.dart';
import 'package:summsumm/services/library_rag_service.dart';
import 'package:summsumm/services/local_llm_service.dart';
import 'package:summsumm/providers/local_llm_provider.dart';

void main() {
  test('initial chat state is empty', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final state = container.read(askLibraryChatProvider);

    expect(state.messages, isEmpty);
    expect(state.isStreaming, isFalse);
    expect(state.error, isNull);
  });

  test('new chat clears messages and errors', () {
    final container = ProviderContainer(
      overrides: [
        askLibraryChatProvider.overrideWith(
          (ref) => TestAskLibraryChatNotifier(
            ref,
            const AskLibraryChatState(
              messages: [AskLibraryMessage(role: 'user', content: 'Question')],
              isStreaming: true,
              error: 'Failed',
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(askLibraryChatProvider.notifier);

    notifier.newChat();

    final state = container.read(askLibraryChatProvider);
    expect(state.messages, isEmpty);
    expect(state.isStreaming, isFalse);
    expect(state.error, isNull);
  });

  test('follow-up turns include recent chat in the llm prompt', () async {
    final fakeRepository = _FakeLibraryRagRepository([
      _searchResult('First context', 'Budget Kickoff'),
      _searchResult('Second context', 'Budget Deep Dive'),
    ]);
    final fakeAiService = _FakeAiService(['First answer', 'Second answer']);
    final container = ProviderContainer(
      overrides: [
        libraryRagRepositoryProvider.overrideWithValue(fakeRepository),
        aiServiceProvider.overrideWithValue(fakeAiService),
        settingsProvider.overrideWith(_LoadedSettings.new),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(askLibraryChatProvider.notifier);

    await notifier.sendMessage('What happened in the budget meeting?');
    await _flushAsyncEvents();
    await notifier.sendMessage('Give more context on the second point.');
    await _flushAsyncEvents();

    final secondPrompt = fakeAiService.calls[1];
    final promptText = secondPrompt
        .map((message) => message['content'].toString())
        .join('\n');

    expect(promptText, contains('What happened in the budget meeting?'));
    expect(promptText, contains('First answer'));
    expect(promptText, contains('Give more context on the second point.'));
  });

  test('follow-up turns build retrieval queries from recent chat', () async {
    final fakeRepository = _FakeLibraryRagRepository([
      _searchResult('First context', 'Budget Kickoff'),
      _searchResult('Second context', 'Budget Deep Dive'),
    ]);
    final fakeAiService = _FakeAiService(['First answer', 'Second answer']);
    final container = ProviderContainer(
      overrides: [
        libraryRagRepositoryProvider.overrideWithValue(fakeRepository),
        aiServiceProvider.overrideWithValue(fakeAiService),
        settingsProvider.overrideWith(_LoadedSettings.new),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(askLibraryChatProvider.notifier);

    await notifier.sendMessage('What happened in the budget meeting?');
    await _flushAsyncEvents();
    await notifier.sendMessage('Give more context on the second point.');
    await _flushAsyncEvents();

    expect(fakeRepository.queries, hasLength(2));
    expect(
      fakeRepository.queries[1],
      contains('What happened in the budget meeting?'),
    );
    expect(fakeRepository.queries[1], contains('First answer'));
    expect(
      fakeRepository.queries[1],
      contains('Give more context on the second point.'),
    );
  });

  test(
    'follow-up assistant message uses only fresh retrieval citations',
    () async {
      final fakeRepository = _FakeLibraryRagRepository([
        _searchResult('First context', 'Budget Kickoff'),
        _searchResult('Second context', 'Budget Deep Dive'),
      ]);
      final fakeAiService = _FakeAiService(['First answer', 'Second answer']);
      final container = ProviderContainer(
        overrides: [
          libraryRagRepositoryProvider.overrideWithValue(fakeRepository),
          aiServiceProvider.overrideWithValue(fakeAiService),
          settingsProvider.overrideWith(_LoadedSettings.new),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(askLibraryChatProvider.notifier);

      await notifier.sendMessage('What happened in the budget meeting?');
      await _flushAsyncEvents();
      await notifier.sendMessage('Give more context on the second point.');
      await _flushAsyncEvents();

      final state = container.read(askLibraryChatProvider);
      expect(state.messages, hasLength(4));
      expect(state.messages[1].citations.single.title, 'Budget Kickoff');
      expect(state.messages[3].citations.single.title, 'Budget Deep Dive');
    },
  );

  test(
    'follow-up prompt and retrieval query drop history beyond limits',
    () async {
      final fakeRepository = _FakeLibraryRagRepository([
        _searchResult('Context 1', 'Source 1'),
        _searchResult('Context 2', 'Source 2'),
        _searchResult('Context 3', 'Source 3'),
        _searchResult('Context 4', 'Source 4'),
        _searchResult('Context 5', 'Source 5'),
      ]);
      final fakeAiService = _FakeAiService([
        'Answer 1',
        'Answer 2',
        'Answer 3',
        'Answer 4',
        'Answer 5',
      ]);
      final container = ProviderContainer(
        overrides: [
          libraryRagRepositoryProvider.overrideWithValue(fakeRepository),
          aiServiceProvider.overrideWithValue(fakeAiService),
          settingsProvider.overrideWith(_LoadedSettings.new),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(askLibraryChatProvider.notifier);

      await notifier.sendMessage('Question 1');
      await _flushAsyncEvents();
      await notifier.sendMessage('Question 2');
      await _flushAsyncEvents();
      await notifier.sendMessage('Question 3');
      await _flushAsyncEvents();
      await notifier.sendMessage('Question 4');
      await _flushAsyncEvents();
      await notifier.sendMessage('Question 5');
      await _flushAsyncEvents();

      final latestPrompt = fakeAiService.calls.last
          .map((message) => message['content'].toString())
          .join('\n');
      final latestQuery = fakeRepository.queries.last;

      expect(latestPrompt, isNot(contains('Question 1')));
      expect(latestPrompt, contains('Question 2'));
      expect(latestPrompt, contains('Answer 2'));
      expect(latestPrompt, contains('Question 5'));

      expect(latestQuery, isNot(contains('Question 2')));
      expect(latestQuery, contains('Question 3'));
      expect(latestQuery, contains('Answer 3'));
      expect(latestQuery, contains('Question 5'));
    },
  );

  test('saved chat titles use the first question without a prefix', () async {
    final fakeRepository = _FakeLibraryRagRepository([
      _searchResult('Context', 'Budget Meeting'),
    ]);
    final fakeAiService = _FakeAiService(['Answer']);
    final fakeChatRepository = _FakeChatRepository();
    final container = ProviderContainer(
      overrides: [
        libraryRagRepositoryProvider.overrideWithValue(fakeRepository),
        aiServiceProvider.overrideWithValue(fakeAiService),
        settingsProvider.overrideWith(_LoadedSettings.new),
        chatRepositoryProvider.overrideWithValue(fakeChatRepository),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(askLibraryChatProvider.notifier)
        .sendMessage('What happened in the budget meeting?');
    await _flushAsyncEvents();

    expect(
      fakeChatRepository.saved.single.title,
      'What happened in the budget meeting?',
    );
  });

  test('empty API key guard shows error and stops streaming', () async {
    final fakeRepository = _FakeLibraryRagRepository([
      _searchResult('Context', 'Budget Meeting'),
    ]);
    final container = ProviderContainer(
      overrides: [
        libraryRagRepositoryProvider.overrideWithValue(fakeRepository),
        settingsProvider.overrideWith(_NoApiKeySettings.new),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(askLibraryChatProvider.notifier);

    await notifier.sendMessage('What happened in the budget meeting?');
    await _flushAsyncEvents();

    final state = container.read(askLibraryChatProvider);
    expect(state.isStreaming, isFalse);
    expect(state.error, contains('No API key configured'));
    expect(state.messages, hasLength(1));
    expect(state.messages.single.role, 'user');
  });

  test('local AI routing uses local stream when enabled', () async {
    final fakeRepository = _FakeLibraryRagRepository([
      _searchResult('Context', 'Budget Meeting'),
    ]);
    final fakeLocalLlm = _FakeLocalLlmService(['Local answer']);
    final container = ProviderContainer(
      overrides: [
        libraryRagRepositoryProvider.overrideWithValue(fakeRepository),
        settingsProvider.overrideWith(_LocalAiSettings.new),
        localLlmServiceProvider.overrideWithValue(fakeLocalLlm),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(askLibraryChatProvider.notifier);

    await notifier.sendMessage('What happened in the budget meeting?');
    await _flushAsyncEvents();

    expect(fakeLocalLlm.streamChatCalls, hasLength(1));
    final state = container.read(askLibraryChatProvider);
    expect(state.messages.last.content, 'Local answer');
    expect(state.isStreaming, isFalse);
  });

  test('retrieval query puts the question first and shortens history',
      () async {
    final longAnswer = 'start ${'x' * 3000} end';
    final fakeRepository = _FakeLibraryRagRepository([
      _searchResult('Context 1', 'Source 1'),
      _searchResult('Context 2', 'Source 2'),
    ]);
    final container = _container(
      fakeRepository,
      _FakeAiService([longAnswer, 'Answer 2']),
    );
    final notifier = container.read(askLibraryChatProvider.notifier);

    await notifier.sendMessage('First question');
    await _flushAsyncEvents();
    await notifier.sendMessage('Current question');
    await _flushAsyncEvents();

    final query = fakeRepository.queries.last;
    expect(query, startsWith('Current question'));
    expect(query, contains('First question'));
    expect(query, contains('start '));
    expect(query.length, lessThan(700));
  });

  test('a loaded session replaces the history used for follow-ups', () async {
    final fakeRepository = _FakeLibraryRagRepository([
      _searchResult('Context 1', 'Source 1'),
      _searchResult('Context 2', 'Source 2'),
    ]);
    final fakeAiService = _FakeAiService(['Other answer', 'Follow-up answer']);
    final container = _container(fakeRepository, fakeAiService);
    final notifier = container.read(askLibraryChatProvider.notifier);

    await notifier.sendMessage('Other question');
    await _flushAsyncEvents();
    notifier.loadSession(_savedSession());

    final loaded = container.read(askLibraryChatProvider).messages;
    expect(loaded.last.citations.single.title, 'Saved source');

    await notifier.sendMessage('Follow-up');
    await _flushAsyncEvents();

    final prompt =
        fakeAiService.calls.last.map((m) => m['content']).join('\n');
    expect(prompt, contains('Saved question'));
    expect(prompt, isNot(contains('Other question')));
    expect(fakeRepository.queries.last, contains('Saved question'));
    final session = container.read(askLibrarySessionProvider);
    expect(session.id, 'saved');
    expect(session.messages, hasLength(4));
  });

  test('new chat during retrieval discards the pending request', () async {
    final gate = Completer<void>();
    final fakeAiService = _FakeAiService(['Late answer']);
    final container = _container(
      _FakeLibraryRagRepository(
        [_searchResult('Context', 'Source')],
        gate: gate.future,
      ),
      fakeAiService,
    );
    final notifier = container.read(askLibraryChatProvider.notifier);

    final pending = notifier.sendMessage('Pending question');
    await notifier.newChat();
    gate.complete();
    await pending;
    await _flushAsyncEvents();

    expect(fakeAiService.calls, isEmpty);
    final state = container.read(askLibraryChatProvider);
    expect(state.messages, isEmpty);
    expect(state.isStreaming, isFalse);
    expect(state.error, isNull);
  });

  test('a pending request does not write into a loaded session', () async {
    final gate = Completer<void>();
    final fakeRepository = _FakeLibraryRagRepository(
      [_searchResult('Context', 'Source')],
      gate: gate.future,
    );
    final fakeAiService = _FakeAiService(['Late answer']);
    final container = _container(fakeRepository, fakeAiService);
    final notifier = container.read(askLibraryChatProvider.notifier);

    final pending = notifier.sendMessage('Pending question');
    notifier.loadSession(_savedSession());
    gate.complete();
    await pending;
    await _flushAsyncEvents();

    expect(fakeAiService.calls, isEmpty);
    final state = container.read(askLibraryChatProvider);
    expect(state.isStreaming, isFalse);
    expect(state.error, isNull);
    expect(state.messages.map((m) => m.content), [
      'Saved question',
      'Saved answer',
    ]);
    expect(container.read(askLibrarySessionProvider).messages, hasLength(2));
  });
}

ProviderContainer _container(
  LibraryRagRepository repository,
  AiService aiService,
) {
  final container = ProviderContainer(
    overrides: [
      libraryRagRepositoryProvider.overrideWithValue(repository),
      aiServiceProvider.overrideWithValue(aiService),
      settingsProvider.overrideWith(_LoadedSettings.new),
      chatRepositoryProvider.overrideWithValue(_FakeChatRepository()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

ChatSession _savedSession() => ChatSession(
  id: 'saved',
  title: 'Saved',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  messages: const [
    ChatMessage(role: 'user', content: 'Saved question'),
    ChatMessage(
      role: 'assistant',
      content: 'Saved answer',
      metadata: {
        'citations': [
          {
            'libraryItemId': 'meeting-9',
            'title': 'Saved source',
            'sourceKind': 'meeting',
            'contentType': 'transcript',
          },
        ],
      },
    ),
  ],
);

Future<void> _flushAsyncEvents() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

LibraryRagSearchResult _searchResult(String contextText, String title) {
  return LibraryRagSearchResult(
    contextText: contextText,
    chunks: [
      LibraryRagSearchChunk(
        sourceId: 1,
        content: contextText,
        metadata:
            '{"libraryItemId":"meeting-1","title":"$title","sourceKind":"meeting","contentType":"transcript"}',
      ),
    ],
  );
}

class TestAskLibraryChatNotifier extends AskLibraryChatNotifier {
  TestAskLibraryChatNotifier(super.ref, AskLibraryChatState initialState) {
    state = initialState;
  }
}

class _LoadedSettings extends Settings {
  @override
  AppSettings build() => const AppSettings.defaults().copyWith(
    provider: 'openai',
    openaiModel: 'gpt-5.4-mini',
    localLibraryChatEnabled: true,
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

class _FakeLibraryRagRepository extends LibraryRagRepository {
  _FakeLibraryRagRepository(this._results, {this.gate})
    : super(
        ragService: LibraryRagService(client: FakeLibraryRagClient()),
        metadataStore: _MemoryMetadataStore(),
        documentTextExtractor: (_) async => '',
      );

  final Future<void>? gate;
  final List<LibraryRagSearchResult> _results;
  final List<String> queries = [];
  var _index = 0;

  @override
  Future<LibraryRagSearchResult> search(String query, {List<int>? sourceIds, int tokenBudget = 3000}) async {
    queries.add(query);
    await gate;
    return _results[_index++];
  }
}

class _MemoryMetadataStore extends LibraryRagMetadataStore {
  _MemoryMetadataStore();

  LibraryRagMetadata _metadata = const LibraryRagMetadata();

  @override
  Future<LibraryRagMetadata> load() async => _metadata;

  @override
  Future<void> save(LibraryRagMetadata metadata) async {
    _metadata = metadata;
  }
}

class _FakeChatRepository extends ChatRepository {
  final List<ChatSession> saved = [];

  @override
  Future<void> save(ChatSession session) async {
    saved.add(session);
  }
}

class _NoApiKeySettings extends Settings {
  @override
  AppSettings build() => const AppSettings.defaults().copyWith(
    provider: 'openai',
    openaiModel: 'gpt-5.4-mini',
    localLibraryChatEnabled: true,
  );

  @override
  Future<void> load() async {}

  @override
  Future<String?> getApiKey(String provider) async => '';
}

class _LocalAiSettings extends Settings {
  @override
  AppSettings build() => const AppSettings.defaults().copyWith(
    provider: 'openai',
    openaiModel: 'gpt-5.4-mini',
    localAiEnabled: true,
    localLibraryChatEnabled: true,
  );

  @override
  Future<void> load() async {}

  @override
  Future<String?> getApiKey(String provider) async => 'test-key';
}

class _FakeLocalLlmService extends LocalLlmService {
  final List<String> _responses;
  final List<Map<String, dynamic>> streamChatCalls = [];
  var _index = 0;

  _FakeLocalLlmService(this._responses);

  @override
  Future<bool> isModelInstalled() async => true;

  @override
  Future<void> ensureModelLoaded() async {}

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

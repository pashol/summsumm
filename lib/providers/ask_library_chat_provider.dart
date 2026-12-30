import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../models/chat_session.dart';
import '../models/library_rag.dart';
import '../providers/library_rag_provider.dart';
import '../providers/models_provider.dart';
import '../providers/settings_provider.dart';
import '../services/ai_service.dart';
import '../services/library_rag_service.dart';
import '../providers/local_llm_provider.dart';
import 'ask_library_chat_history_provider.dart';
import 'ask_library_session_provider.dart';

class AskLibraryChatState {
  final List<AskLibraryMessage> messages;
  final bool isStreaming;
  final String? error;

  const AskLibraryChatState({
    this.messages = const [],
    this.isStreaming = false,
    this.error,
  });

  AskLibraryChatState copyWith({
    List<AskLibraryMessage>? messages,
    bool? isStreaming,
    String? error,
    bool clearError = false,
  }) {
    return AskLibraryChatState(
      messages: messages ?? this.messages,
      isStreaming: isStreaming ?? this.isStreaming,
      error: clearError ? null : error ?? this.error,
    );
  }
}

class AskLibraryChatNotifier extends StateNotifier<AskLibraryChatState> {
  static const _maxPromptHistoryMessages = 6;
  static const _maxRetrievalHistoryMessages = 4;
  static const _maxRetrievalHistoryChars = 150;

  final Ref _ref;
  StreamSubscription<String>? _streamSub;
  bool _mounted = true;

  /// Bumped whenever the conversation is replaced, so a request still in
  /// flight cannot write into a different chat.
  int _conversation = 0;

  bool _isCurrent(int conversation) =>
      _mounted && conversation == _conversation;

  AskLibraryChatNotifier(this._ref) : super(const AskLibraryChatState());

  void _replaceConversation(AskLibraryChatState next) {
    _conversation++;
    _streamSub?.cancel();
    _streamSub = null;
    state = next;
  }

  /// Opens a saved chat so follow-up questions continue its history.
  void loadSession(ChatSession session) {
    _replaceConversation(
      AskLibraryChatState(
        messages: [
          for (final message in session.messages)
            AskLibraryMessage(
              role: message.role,
              content: message.content,
              citations: citationsFromMetadata(message.metadata),
            ),
        ],
      ),
    );
    _ref.read(askLibrarySessionProvider.notifier).loadSession(session);
  }

  Future<void> newChat() async {
    _replaceConversation(const AskLibraryChatState());
    await _ref.read(askLibrarySessionProvider.notifier).saveCurrentSession();
    _ref.read(askLibraryChatHistoryProvider.notifier).refresh();
    _ref.read(askLibrarySessionProvider.notifier).newSession();
  }

  Future<void> sendMessage(String question) async {
    final trimmed = question.trim();
    if (state.isStreaming || trimmed.isEmpty) return;

    final conversation = _conversation;
    final userMessage = AskLibraryMessage(role: 'user', content: trimmed);
    const assistantMessage = AskLibraryMessage(role: 'assistant', content: '');
    state = state.copyWith(
      messages: [...state.messages, userMessage, assistantMessage],
      isStreaming: true,
      clearError: true,
    );

    try {
      final repository = _ref.read(libraryRagRepositoryProvider);
      final previousMessages = _previousMessagesExcludingPendingTurn();
      final settings = _ref.read(settingsProvider);
      final useLocal = settings.localAiEnabled;
      // Local models have tiny context windows (Gemma 3 1B = 2048 tokens total).
      // Use a much smaller token budget so the retrieved context actually fits.
      final search = await repository.search(
        _buildRetrievalQuery(previousMessages, trimmed),
        tokenBudget: useLocal ? 800 : 3000,
      );
      if (!_isCurrent(conversation)) return;
      if (search.contextText.trim().isEmpty) {
        final updated = List<AskLibraryMessage>.from(state.messages);
        updated[updated.length - 1] = const AskLibraryMessage(
          role: 'assistant',
          content:
              'I could not find enough relevant context in your library to answer that.',
        );
        state = state.copyWith(messages: updated, isStreaming: false);
        await _persistSession();
        return;
      }

      final citations = await _citationsForSearch(search);

      late final Stream<String> stream;

      if (useLocal) {
        final localLlm = _ref.read(localLlmServiceProvider);
        final installed = await localLlm.isModelInstalled();
        if (!_isCurrent(conversation)) return;
        if (!installed) {
          final updated = List<AskLibraryMessage>.from(state.messages)
            ..removeLast();
          state = state.copyWith(
            messages: updated,
            isStreaming: false,
            error: 'Local AI model not downloaded. Download it in Settings first.',
          );
          return;
        }
        await localLlm.ensureModelLoaded();
        if (!_isCurrent(conversation)) return;

        // Small models (Gemma 3 1B) struggle with XML-wrapped context.
        // Strip XML tags and use a simple plain-text format.
        final plainContext = _stripXmlTags(search.contextText);
        final systemPrompt =
            'Use ONLY the context below to answer. If the answer is not in the context, say "I could not find enough information."\n\n'
            'Context:\n$plainContext';

        final localMessages = <Map<String, dynamic>>[
          ..._buildPromptHistory(previousMessages),
          {'role': 'user', 'content': trimmed},
        ];

        stream = localLlm.streamChat(
          systemPrompt: systemPrompt,
          messages: localMessages,
        );
      } else {
        final apiKey = await _ref
                .read(settingsProvider.notifier)
                .getApiKey(settings.provider) ??
            '';
        if (!_isCurrent(conversation)) return;
        if (apiKey.isEmpty) {
          final updated = List<AskLibraryMessage>.from(state.messages)
            ..removeLast();
          state = state.copyWith(
            messages: updated,
            isStreaming: false,
            error: 'No API key configured. Open Settings first.',
          );
          return;
        }

        final apiMessages = <Map<String, dynamic>>[
          {
            'role': 'system',
            'content':
                'You answer questions using only the provided library context. If the context does not support an answer, say you could not find enough information. Keep answers concise and cite source labels when useful.',
          },
          {
            'role': 'system',
            'content': 'Library context for this turn:\n${search.contextText}',
          },
          ..._buildPromptHistory(previousMessages),
          {
            'role': 'user',
            'content': trimmed,
          },
        ];

        stream = _ref.read(aiServiceProvider).streamCompletion(
              apiKey: apiKey,
              model: settings.activeModel,
              messages: apiMessages,
              provider: settings.provider,
            );
      }

      var accumulated = '';
      _streamSub = stream.listen(
        (delta) {
          if (!_isCurrent(conversation)) return;
          accumulated += delta;
          final updated = List<AskLibraryMessage>.from(state.messages);
          updated[updated.length - 1] = AskLibraryMessage(
            role: 'assistant',
            content: accumulated,
            citations: citations,
          );
          state = state.copyWith(messages: updated);
        },
        onError: (Object e) {
          if (_isCurrent(conversation)) _handleError(e);
        },
        onDone: () async {
          if (!_isCurrent(conversation)) return;
          await _persistSession();
          if (!_isCurrent(conversation)) return;
          state = state.copyWith(isStreaming: false);
        },
        cancelOnError: true,
      );
    } catch (e) {
      if (!_isCurrent(conversation)) return;
      _handleError(e);
    }
  }

  Future<List<LibraryCitation>> _citationsForSearch(
    LibraryRagSearchResult search,
  ) async {
    final seen = <String>{};
    final citations = <LibraryCitation>[];
    for (final chunk in search.chunks) {
      final metadataJson = chunk.metadata;
      if (metadataJson == null || metadataJson.isEmpty) continue;
      final decoded = jsonDecode(metadataJson) as Map<String, dynamic>;
      final id = decoded['libraryItemId'] as String?;
      if (id == null || !seen.add(id)) continue;
      citations.add(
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
      );
    }
    return citations;
  }

  void _handleError(Object e) {
    if (!_mounted) return;
    final updated = List<AskLibraryMessage>.from(state.messages)..removeLast();
    final errorStr = e.toString();
    String friendlyError;
    if (errorStr.contains('OUT_OF_RANGE') && errorStr.contains('too long')) {
      friendlyError = 'The question and context are too long for the local model. Try a shorter question or use cloud AI instead.';
    } else if (errorStr.contains('maxTokens')) {
      friendlyError = 'Input is too long for the local model. Try a shorter question or use cloud AI instead.';
    } else {
      friendlyError = e is AiException ? e.message : e.toString();
    }
    state = state.copyWith(
      messages: updated,
      isStreaming: false,
      error: friendlyError,
    );
  }

  Future<void> _persistSession() async {
    final messages = state.messages;
    if (messages.length < 2) return;

    _ref.read(askLibrarySessionProvider.notifier).addMessage(
      _toChatMessage(messages[messages.length - 2]),
    );
    _ref.read(askLibrarySessionProvider.notifier).addMessage(
      _toChatMessage(messages.last),
    );
    await _ref.read(askLibrarySessionProvider.notifier).saveCurrentSession();
    _ref.read(askLibraryChatHistoryProvider.notifier).refresh();
  }

  ChatMessage _toChatMessage(AskLibraryMessage msg) => ChatMessage(
        role: msg.role,
        content: msg.content,
        metadata: msg.citations.isNotEmpty
            ? {'citations': msg.citations.map((c) => c.toJson()).toList()}
            : null,
      );

  List<AskLibraryMessage> _previousMessagesExcludingPendingTurn() {
    if (state.messages.length < 2) return const [];
    return state.messages.take(state.messages.length - 2).toList();
  }

  List<Map<String, dynamic>> _buildPromptHistory(
    List<AskLibraryMessage> messages,
  ) {
    final recentMessages = messages.length <= _maxPromptHistoryMessages
        ? messages
        : messages.sublist(messages.length - _maxPromptHistoryMessages);

    return recentMessages
        .map(
          (message) => {
            'role': message.role,
            'content': message.content,
          },
        )
        .toList();
  }

  /// The embedding model cuts off long input at the end and keyword search
  /// weighs every word, so the question comes first and history stays short.
  String _buildRetrievalQuery(
    List<AskLibraryMessage> messages,
    String question,
  ) {
    final recentMessages =
        messages.reversed.take(_maxRetrievalHistoryMessages);
    return [
      question,
      for (final message in recentMessages)
        message.content.length <= _maxRetrievalHistoryChars
            ? message.content
            : message.content.substring(0, _maxRetrievalHistoryChars),
    ].join('\n');
  }

  /// Strip XML tags from context text for small local models (Gemma 3 1B).
  /// XML wrappers like `<document>`, `<metadata>`, `<content>` add token
  /// overhead and confuse 1B-parameter models. Plain text is easier to follow.
  static final _xmlTagPattern = RegExp(r'<[^>]+>');
  String _stripXmlTags(String text) {
    return text.replaceAll(_xmlTagPattern, '').trim();
  }

  @override
  void dispose() {
    _mounted = false;
    _streamSub?.cancel();
    super.dispose();
  }
}

final askLibraryChatProvider =
    StateNotifierProvider<AskLibraryChatNotifier, AskLibraryChatState>(
  AskLibraryChatNotifier.new,
);

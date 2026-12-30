import 'dart:async';
import 'dart:convert';
import 'dart:io' as io;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../models/meeting.dart';
import '../providers/library_rag_provider.dart';
import '../providers/local_llm_provider.dart';
import '../providers/meeting_provider.dart';
import '../providers/settings_provider.dart';
import '../services/ai_service.dart';
import '../services/library_rag_repository.dart';
import '../services/local_llm_service.dart';

class MeetingChatState {
  final List<ChatMessage> messages;
  final bool isStreaming;
  final String? error;

  const MeetingChatState({
    this.messages = const [],
    this.isStreaming = false,
    this.error,
  });

  MeetingChatState copyWith({
    List<ChatMessage>? messages,
    bool? isStreaming,
    String? error,
    bool clearError = false,
  }) =>
      MeetingChatState(
        messages: messages ?? this.messages,
        isStreaming: isStreaming ?? this.isStreaming,
        error: clearError ? null : (error ?? this.error),
      );
}

class MeetingChatNotifier extends StateNotifier<MeetingChatState> {
  static const _maxLocalHistoryMessages = 6;

  final Ref _ref;
  StreamSubscription<String>? _streamSub;
  bool _mounted = true;

  MeetingChatNotifier(this._ref) : super(const MeetingChatState());

  String _truncateForLocalModel(String text, {required int maxChars}) {
    if (text.length <= maxChars) return text;
    return text.substring(0, maxChars - 3) + '...';
  }

  String _fullTranscriptPrompt(String transcript, String? summary, {bool isLocal = false, bool isDocument = false}) {
    final effectiveTranscript = isLocal
        ? _truncateForLocalModel(transcript, maxChars: 6000)
        : transcript;
    final effectiveSummary = summary != null && isLocal
        ? _truncateForLocalModel(summary, maxChars: 1500)
        : summary;
    return 'You are a helpful assistant. ${isDocument ? 'The user opened a document' : 'The user recorded a meeting'}.\n'
        '${isDocument ? 'Document' : 'Transcript'}:\n$effectiveTranscript\n'
        '${effectiveSummary != null ? '\nSummary:\n$effectiveSummary\n' : ''}'
        '\nAnswer questions about this ${isDocument ? 'document' : 'meeting'} concisely.';
  }

  Future<void> sendMessage(
    String question, {
    required String transcript,
    required String meetingId,
    String? summary,
    bool isDocument = false,
  }) async {
    if (state.isStreaming || question.trim().isEmpty) return;

    final userMsg = ChatMessage(role: 'user', content: question.trim());
    const assistantMsg = ChatMessage(role: 'assistant', content: '');
    state = state.copyWith(
      messages: [...state.messages, userMsg, assistantMsg],
      isStreaming: true,
      clearError: true,
    );

    try {
      final settings = _ref.read(settingsProvider);

      // Try RAG-first context
      String systemPrompt;
      final metadataStore = _ref.read(libraryRagMetadataStoreProvider);
      final metadata = await metadataStore.load();
      final indexedSource = metadata.sourceForLibraryItem(meetingId);

      // An outdated index would answer from the old text.
      if (indexedSource != null &&
          indexedSource.contentHash == libraryContentHash(transcript)) {
        try {
          final ragService = _ref.read(libraryRagServiceProvider);
          final searchResult = await ragService.search(
            question,
            sourceIds: [indexedSource.ragSourceId],
            tokenBudget: settings.localAiEnabled ? localContextTokenBudget : 3000,
          );
          if (searchResult.contextText.trim().isNotEmpty) {
            final summaryText = summary != null && settings.localAiEnabled
                ? _truncateForLocalModel(summary, maxChars: 1500)
                : summary;
            systemPrompt =
                'You are a helpful assistant. ${isDocument ? 'The user opened a document' : 'The user recorded a meeting'}. '
                'Here is the most relevant context from the ${isDocument ? 'document' : 'meeting'}:\n'
                '${searchResult.chunks.isEmpty ? searchResult.contextText : searchResult.chunks.map((chunk) => chunk.content.trim()).join('\n...\n')}\n'
                '${summaryText != null ? '\nSummary:\n$summaryText\n' : ''}'
                '\nAnswer questions about this ${isDocument ? 'document' : 'meeting'} concisely using the provided context.';
          } else {
            systemPrompt = _fullTranscriptPrompt(transcript, summary, isLocal: settings.localAiEnabled, isDocument: isDocument);
          }
        } catch (e, st) {
          debugPrint('RAG lookup failed for meeting $meetingId: $e\n$st');
          systemPrompt = _fullTranscriptPrompt(transcript, summary, isLocal: settings.localAiEnabled, isDocument: isDocument);
        }
      } else {
        systemPrompt = _fullTranscriptPrompt(transcript, summary, isLocal: settings.localAiEnabled, isDocument: isDocument);
      }

      final history = state.messages
          .take(state.messages.length - 1) // exclude the empty assistant msg
          .map((m) => m.toApiMap())
          .toList();

      late final Stream<String> stream;

      if (settings.localAiEnabled) {
        final localLlm = _ref.read(localLlmServiceProvider);
        final installed = await localLlm.isModelInstalled();
        if (!installed) {
          final msgs = List<ChatMessage>.from(state.messages)..removeLast();
          state = state.copyWith(
            messages: msgs,
            isStreaming: false,
            error: 'Local AI model not downloaded. Download it in Settings first.',
          );
          return;
        }
        await localLlm.ensureModelLoaded();

        stream = localLlm.streamChat(
          systemPrompt: systemPrompt,
          // Earlier turns plus the current question; more could overflow the
          // context window.
          messages: history.length <= _maxLocalHistoryMessages + 1
              ? history
              : history.sublist(history.length - _maxLocalHistoryMessages - 1),
        );
      } else {
        final apiKey =
            await _ref.read(settingsProvider.notifier).getApiKey(settings.provider) ?? '';
        if (apiKey.isEmpty) {
          final msgs = List<ChatMessage>.from(state.messages)..removeLast();
          state = state.copyWith(
            messages: msgs,
            isStreaming: false,
            error: 'No API key configured. Open Settings first.',
          );
          return;
        }

        final apiMessages = <Map<String, dynamic>>[
          {'role': 'system', 'content': systemPrompt},
          ...history,
        ];

        stream = _ref.read(aiServiceProvider).streamCompletion(
              apiKey: apiKey,
              model: settings.activeModel,
              messages: apiMessages,
              provider: settings.provider,
            );
      }

      _listenToAnswer(stream);
    } catch (e) {
      _handleError(e);
    }
  }

  void _listenToAnswer(Stream<String> stream) {
    var accumulated = '';
    _streamSub = stream.listen(
      (delta) {
        if (!_mounted) return;
        accumulated += delta;
        final updated = List<ChatMessage>.from(state.messages);
        updated[updated.length - 1] =
            ChatMessage(role: 'assistant', content: accumulated);
        state = state.copyWith(messages: updated);
      },
      onError: (Object e) => _handleError(e),
      onDone: () {
        if (!_mounted) return;
        state = state.copyWith(isStreaming: false);
      },
      cancelOnError: true,
    );
  }

  /// Drops the pending answer and ends the loading state.
  void _handleError(Object e) {
    if (!_mounted) return;
    final messages = List<ChatMessage>.from(state.messages);
    if (messages.isNotEmpty && messages.last.role == 'assistant') {
      messages.removeLast();
    }
    final errorStr = e.toString();
    final String friendlyError;
    if (errorStr.contains('OUT_OF_RANGE') && errorStr.contains('too long')) {
      friendlyError = 'The question and context are too long for the local model. Try a shorter question or use cloud AI instead.';
    } else if (errorStr.contains('maxTokens')) {
      friendlyError = 'Input is too long for the local model. Try a shorter question or use cloud AI instead.';
    } else {
      friendlyError = e is AiException ? e.message : errorStr;
    }
    state = state.copyWith(
      messages: messages,
      isStreaming: false,
      error: friendlyError,
    );
  }

  @override
  void dispose() {
    _mounted = false;
    _streamSub?.cancel();
    super.dispose();
  }

  Future<void> sendDocumentMessage(
    String question, {
    required Meeting document,
  }) async {
    if (state.isStreaming || question.trim().isEmpty) return;

    // With local AI enabled the document must never leave the device.
    if (_ref.read(settingsProvider).localAiEnabled) {
      await _sendDocumentMessageLocally(question, document);
      return;
    }

    final userMsg = ChatMessage(role: 'user', content: question.trim());
    const assistantMsg = ChatMessage(role: 'assistant', content: '');
    state = state.copyWith(
      messages: [...state.messages, userMsg, assistantMsg],
      isStreaming: true,
      clearError: true,
    );

    try {
      final settings = _ref.read(settingsProvider);
      final apiKey =
          await _ref.read(settingsProvider.notifier).getApiKey(settings.provider) ?? '';
      final aiService = _ref.read(aiServiceProvider);

      final file = io.File(document.audioPath);
      final bytes = await file.readAsBytes();
      final base64Data = base64Encode(bytes);

      final apiMessages = <Map<String, dynamic>>[
        {'role': 'system', 'content': 'You are a helpful assistant that answers questions about the provided document.'},
        ...state.messages
            .take(state.messages.length - 1) // exclude the empty assistant msg
            .map((m) => m.toApiMap()),
      ];

      // The API is stateless, so every request has to carry the file. It is
      // attached to the first user message, ahead of the follow-ups.
      final firstUser = apiMessages.indexWhere((m) => m['role'] == 'user');
      apiMessages[firstUser] = {
        'role': 'user',
        'content': [
          {
            'type': 'file',
            'file': {
              'filename': 'document.pdf',
              'file_data': 'data:application/pdf;base64,$base64Data',
            },
          },
          {'type': 'text', 'text': apiMessages[firstUser]['content']},
        ],
      };

      _listenToAnswer(
        aiService.streamCompletion(
          apiKey: apiKey,
          model: settings.activeModel,
          messages: apiMessages,
          provider: settings.provider,
        ),
      );
    } catch (e) {
      _handleError(e);
    }
  }

  Future<void> _sendDocumentMessageLocally(
    String question,
    Meeting document,
  ) async {
    state = state.copyWith(isStreaming: true, clearError: true);
    final String text;
    try {
      text = await _ref.read(libraryRagRepositoryProvider).textFor(document);
      if (text.trim().isEmpty) {
        throw const AiException(
          'No text could be extracted from this document, so local AI cannot answer questions about it.',
        );
      }
    } catch (e) {
      if (!_mounted) return;
      // Keep the question visible; sendMessage has not added it yet.
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(role: 'user', content: question.trim()),
        ],
        isStreaming: false,
        error: e is AiException ? e.message : e.toString(),
      );
      return;
    }
    if (!_mounted) return;
    state = state.copyWith(isStreaming: false);
    await sendMessage(
      question,
      transcript: text,
      meetingId: document.id,
      summary: document.summary,
      isDocument: true,
    );
  }
}

final meetingChatProvider =
    StateNotifierProvider.family<MeetingChatNotifier, MeetingChatState, String>(
  (ref, meetingId) => MeetingChatNotifier(ref),
);
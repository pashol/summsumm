import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_gemma/flutter_gemma.dart';

const _kModelName = 'gemma-4-E2B-it.litertlm';
// Pinned: later uploads are made for newer runtimes than flutter_gemma 0.14.1.
const _kModelUrl =
    'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/84b6978eff6e4eea02825bc2ee4ea48579f13109/gemma-4-E2B-it.litertlm';
const _kPreviousModelName = 'gemma3-1b-it-int4.task';

/// Input and output together. The model could handle more, but memory use and
/// waiting time grow with it.
const _kMaxTokens = 4096;

/// Share of the window for retrieved context; the rest is for instructions,
/// history and the answer.
const localContextTokenBudget = 2000;

class LocalLlmException implements Exception {
  final String message;
  const LocalLlmException(this.message);

  @override
  String toString() => message;
}

/// What a prompt may take up of the window, by [estimateTokens]. The rest is
/// left for the answer.
const _kMaxPromptTokens = 3000;

/// Upper estimate: the tokenizer splits numbers into digits and rare symbols
/// into bytes, while words take a token per few letters.
int estimateTokens(String text) {
  var letters = 0;
  var others = 0;
  for (final unit in text.codeUnits) {
    if (unit <= 0x20) continue;
    final isLatinLetter = (unit >= 0x41 && unit <= 0x5A) ||
        (unit >= 0x61 && unit <= 0x7A) ||
        (unit >= 0xC0 && unit <= 0x24F);
    isLatinLetter ? letters++ : others++;
  }
  return (letters / 3).ceil() + others;
}

String _takeTokens(String text, int maxTokens) {
  if (estimateTokens(text) <= maxTokens) return text;
  var low = 0;
  var high = text.length;
  while (low < high) {
    final middle = (low + high + 1) ~/ 2;
    if (estimateTokens(text.substring(0, middle)) <= maxTokens) {
      low = middle;
    } else {
      high = middle - 1;
    }
  }
  return text.substring(0, low);
}

/// Whether [text] ends in a short piece repeated over and over, the way small
/// models fail.
bool endsInRepetitionLoop(String text) {
  const minLoopLength = 160;
  if (text.length < minLoopLength) return false;
  final tail = text.substring(text.length - minLoopLength);
  for (var period = 1; period <= minLoopLength ~/ 4; period++) {
    var repeats = true;
    for (var i = period; i < minLoopLength; i++) {
      if (tail.codeUnitAt(i) != tail.codeUnitAt(i - period)) {
        repeats = false;
        break;
      }
    }
    if (repeats) return true;
  }
  return false;
}

/// Everything as one user message: the runtime joins several messages without
/// marking who said what.
///
/// The runtime crashes the app when the window overflows, so the prompt is cut
/// to size: first the oldest turns go, then the end of [systemPrompt].
String buildLocalPrompt(
  String systemPrompt,
  List<Map<String, dynamic>> messages,
) {
  String contentOf(Map<String, dynamic> message) {
    final content = message['content'];
    if (content is! String) {
      throw ArgumentError('Message content must be a String, got: $content');
    }
    return content;
  }

  final question = contentOf(messages.last);
  var remaining = _kMaxPromptTokens - estimateTokens(question);
  if (remaining < 0) {
    throw const LocalLlmException(
      'The question is too long for the local model. Shorten it or use cloud AI instead.',
    );
  }

  final turns = [
    for (final message in messages.take(messages.length - 1))
      '${message['role'] == 'user' ? 'User' : 'Assistant'}: ${contentOf(message)}',
  ];
  // Context matters more than old turns, but the latest should stay.
  final historyBudget = max(
    remaining - estimateTokens(systemPrompt),
    remaining ~/ 4,
  );
  var used = 0;
  var first = turns.length;
  while (first > 0 &&
      used + estimateTokens(turns[first - 1]) <= historyBudget) {
    used += estimateTokens(turns[--first]);
  }
  final history = turns.sublist(first);
  remaining -= used;

  return [
    if (systemPrompt.isNotEmpty) _takeTokens(systemPrompt, remaining),
    if (history.isNotEmpty) ['Conversation so far:', ...history].join('\n'),
    '${history.isEmpty && systemPrompt.isEmpty ? '' : 'Question: '}$question',
  ].join('\n\n');
}

class LocalLlmService {
  LocalLlmService({@visibleForTesting InferenceModel? model}) : _model = model;

  InferenceModel? _model;

  /// Completes when the running answer has released its session.
  Future<void> _lastAnswer = Future.value();

  bool _isDownloading = false;
  double _downloadProgress = 0;

  bool get isModelReady => _model != null;
  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;

  Future<bool> isModelInstalled() async {
    return FlutterGemma.isModelInstalled(_kModelName);
  }

  Future<void> downloadModel({
    void Function(double progress)? onProgress,
  }) async {
    if (await isModelInstalled()) return;
    _isDownloading = true;
    _downloadProgress = 0;
    try {
      await FlutterGemma.installModel(
        modelType: ModelType.gemma4,
        fileType: ModelFileType.litertlm,
      ).fromNetwork(_kModelUrl).withProgress((progress) {
        _downloadProgress = progress / 100.0;
        onProgress?.call(_downloadProgress);
      }).install();
      if (await FlutterGemma.isModelInstalled(_kPreviousModelName)) {
        await FlutterGemma.uninstallModel(_kPreviousModelName);
      }
    } finally {
      _isDownloading = false;
      _downloadProgress = 0;
    }
  }

  Future<void> ensureModelLoaded() async {
    if (_model != null) return;

    final installed = await isModelInstalled();
    if (!installed) throw StateError('Model not downloaded. Call downloadModel() first.');

    try {
      _model = await FlutterGemma.getActiveModel(
        maxTokens: _kMaxTokens,
        preferredBackend: PreferredBackend.gpu,
      );
    } on StateError catch (e) {
      // After app updates the model file still exists on disk but the
      // in-memory "active model spec" is lost. Re-installing from network
      // is idempotent: it skips the download when the file is already
      // present and simply re-activates the model.
      if (e.toString().contains('No active inference model set')) {
        await FlutterGemma.installModel(
          modelType: ModelType.gemma4,
        fileType: ModelFileType.litertlm,
        ).fromNetwork(_kModelUrl).install();
        _model = await FlutterGemma.getActiveModel(
          maxTokens: _kMaxTokens,
          preferredBackend: PreferredBackend.gpu,
        );
      } else {
        rethrow;
      }
    }
  }

  Stream<String> streamChat({
    required String systemPrompt,
    required List<Map<String, dynamic>> messages,
  }) async* {
    if (_model == null) throw StateError('Model not ready. Call ensureModelLoaded() first.');

    final prompt = buildLocalPrompt(systemPrompt, messages);

    // The runtime holds a single session, so answers have to take turns.
    final previousAnswer = _lastAnswer;
    final released = Completer<void>();
    _lastAnswer = released.future;
    await previousAnswer;

    InferenceChat? chat;
    final finished = Completer<void>();
    try {
      final current = chat = await _model!.createChat(
        temperature: 0.7,
        topK: 40,
        topP: 0.95,
      );
      await current.addQueryChunk(Message.text(text: prompt, isUser: true));

      var answer = '';
      final controller = StreamController<String>();
      current.generateChatResponseAsync().listen(
        (response) {
          if (response is! TextResponse || controller.isClosed) return;
          answer += response.token;
          if (endsInRepetitionLoop(answer)) {
            controller.addError(
              const LocalLlmException(
                'The local model got stuck repeating itself. Rephrase the question or use cloud AI instead.',
              ),
            );
            unawaited(controller.close());
            return;
          }
          controller.add(response.token);
        },
        onError: (Object e) {
          if (!finished.isCompleted) finished.complete();
          if (controller.isClosed) return;
          controller.addError(e);
          unawaited(controller.close());
        },
        onDone: () {
          if (!finished.isCompleted) finished.complete();
          if (controller.isClosed) return;
          if (answer.trim().isEmpty) {
            controller.addError(
              const LocalLlmException(
                'The local model gave no answer. Rephrase the question or use cloud AI instead.',
              ),
            );
          }
          unawaited(controller.close());
        },
        cancelOnError: true,
      );
      yield* controller.stream;
    } finally {
      try {
        if (chat != null) await _release(chat, finished);
      } finally {
        released.complete();
      }
    }
  }

  /// Closes the session of [chat]. Otherwise the runtime continues it with the
  /// next question, until the window overflows and the app crashes.
  Future<void> _release(InferenceChat chat, Completer<void> finished) async {
    try {
      if (!finished.isCompleted) {
        await chat.stopGeneration();
        await finished.future.timeout(
          const Duration(seconds: 10),
          onTimeout: () {},
        );
      }
      await chat.close();
    } catch (e) {
      debugPrint('Could not close the local AI session: $e');
    }
  }

  Future<void> close() async {
    await _model?.close();
    _model = null;
  }
}

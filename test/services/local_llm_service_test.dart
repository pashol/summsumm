import 'dart:async';

import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/services/local_llm_service.dart';

void main() {
  test('isModelReady returns false when not initialized', () {
    final service = LocalLlmService();
    expect(service.isModelReady, isFalse);
  });

  test('streamChat throws when model not ready', () async {
    final service = LocalLlmService();
    final stream = service.streamChat(
      systemPrompt: 'test',
      messages: [{'role': 'user', 'content': 'hi'}],
    );
    await expectLater(
      stream,
      emitsError(isA<StateError>()),
    );
  });

  group('buildLocalPrompt', () {
    test('keeps apart who said what', () {
      expect(
        buildLocalPrompt('Context: A', [
          {'role': 'user', 'content': 'Q1'},
          {'role': 'assistant', 'content': 'A1'},
          {'role': 'user', 'content': 'Q2'},
        ]),
        'Context: A\n\n'
        'Conversation so far:\nUser: Q1\nAssistant: A1\n\n'
        'Question: Q2',
      );
    });

    test('is just the question without context and history', () {
      expect(
        buildLocalPrompt('', [
          {'role': 'user', 'content': 'Hallo'},
        ]),
        'Hallo',
      );
    });
  });

  group('endsInRepetitionLoop', () {
    test('detects repeated characters and phrases', () {
      expect(endsInRepetitionLoop('Die Werte sind: ${'2' * 200}'), isTrue);
      expect(endsInRepetitionLoop('Also: ${'das ist so, ' * 20}'), isTrue);
    });

    test('accepts normal answers, lists and tables', () {
      expect(endsInRepetitionLoop('2' * 50), isFalse);
      expect(
        endsInRepetitionLoop(
          [for (var i = 1; i < 30; i++) '- Schritt $i: Taste $i drücken'].join('\n'),
        ),
        isFalse,
      );
      expect(
        endsInRepetitionLoop('| Name | Wert | Einheit |\n|---|---|---|\n' * 1),
        isFalse,
      );
      expect(
        endsInRepetitionLoop(
          'Die Bildeinstellungen findest du im Menü unter „Einstellungen“. '
          'Dort lassen sich Helligkeit, Kontrast und Farbe getrennt anpassen. '
          'Für Filme eignet sich der Kino-Modus, für Sport der Modus „Dynamisch“.',
        ),
        isFalse,
      );
    });
  });

  test('prompt stays within the window and keeps question and latest turn', () {
    final prompt = buildLocalPrompt('Context: ${'1234567890 ' * 2000}', [
      {'role': 'user', 'content': 'oldest ${'word ' * 3000}'},
      {'role': 'assistant', 'content': 'latest answer'},
      {'role': 'user', 'content': 'What now?'},
    ]);

    expect(estimateTokens(prompt), lessThan(3100));
    expect(prompt, startsWith('Context: 1234567890'));
    expect(prompt, isNot(contains('oldest')));
    expect(prompt, contains('latest answer'));
    expect(prompt, endsWith('Question: What now?'));
  });

  test('a question that does not fit is refused', () {
    expect(
      () => buildLocalPrompt('', [
        {'role': 'user', 'content': 'word ' * 4000},
      ]),
      throwsA(isA<LocalLlmException>()),
    );
  });

  group('streamChat sessions', () {
    Stream<String> ask(LocalLlmService service, String question) =>
        service.streamChat(
          systemPrompt: '',
          messages: [
            {'role': 'user', 'content': question},
          ],
        );

    test('every question gets a fresh session', () async {
      final model = _FakeModel(['A', 'B']);
      final service = LocalLlmService(model: model);

      expect(await ask(service, 'Q1').join(), 'AB');
      expect(await ask(service, 'Q2').join(), 'AB');

      expect(model.sessions.map((s) => s.prompt), ['Q1', 'Q2']);
      expect(model.sessions.every((s) => s.closed), isTrue);
    });

    test('a cancelled answer is stopped before the next one starts', () async {
      final model = _FakeModel(['A'], endless: true);
      final service = LocalLlmService(model: model);

      expect(await ask(service, 'Q1').first, 'A');
      expect(await ask(service, 'Q2').first, 'A');

      expect(model.sessions, hasLength(2));
      expect(model.sessions.every((s) => s.stopped && s.closed), isTrue);
    });

    test('an empty answer is reported and releases the session', () async {
      final model = _FakeModel([' ']);
      final service = LocalLlmService(model: model);

      await expectLater(
        ask(service, 'Q').drain<void>(),
        throwsA(isA<LocalLlmException>()),
      );
      expect(model.sessions.single.closed, isTrue);
    });

    test('a repetition loop is stopped', () async {
      final model = _FakeModel(['2' * 200], endless: true);
      final service = LocalLlmService(model: model);

      await expectLater(
        ask(service, 'Q').drain<void>(),
        throwsA(isA<LocalLlmException>()),
      );
      expect(model.sessions.single.stopped, isTrue);
    });
  });
}

/// Like the real runtime, hands out the open session again until it is closed.
class _FakeModel extends Fake implements InferenceModel {
  _FakeModel(this.tokens, {this.endless = false});

  final List<String> tokens;
  final bool endless;
  final sessions = <_FakeSession>[];

  @override
  Future<InferenceChat> createChat({
    double temperature = .8,
    int randomSeed = 1,
    int topK = 1,
    double? topP,
    int tokenBuffer = 256,
    String? loraPath,
    bool? supportImage,
    bool? supportAudio,
    List<Tool> tools = const [],
    bool? supportsFunctionCalls,
    bool isThinking = false,
    ModelType? modelType,
    ToolChoice toolChoice = ToolChoice.auto,
    int? maxFunctionBufferLength,
    String? systemInstruction,
  }) async {
    if (sessions.isEmpty || sessions.last.closed) {
      sessions.add(_FakeSession(tokens, endless: endless));
    }
    final chat = InferenceChat(
      sessionCreator: () async => sessions.last,
      maxTokens: 4096,
      modelType: ModelType.gemma4,
      fileType: ModelFileType.litertlm,
    );
    await chat.initSession();
    return chat;
  }
}

class _FakeSession extends Fake implements InferenceModelSession {
  _FakeSession(this.tokens, {required this.endless});

  final List<String> tokens;
  final bool endless;
  final _stop = Completer<void>();
  String prompt = '';
  bool closed = false;

  bool get stopped => _stop.isCompleted;

  @override
  Future<void> addQueryChunk(Message message) async => prompt += message.text;

  @override
  Future<int> sizeInTokens(String text) async => text.length;

  @override
  Stream<String> getResponseAsync() async* {
    for (final token in tokens) {
      yield token;
    }
    if (endless) await _stop.future;
  }

  @override
  Future<void> stopGeneration() async => _stop.complete();

  @override
  Future<void> close() async => closed = true;
}

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/services/live_transcriber.dart';
import 'package:summsumm/services/tinyasr/tinyasr_ffi.dart';
import 'package:summsumm/services/tinyasr/tinyasr_live_text.dart';
import 'package:summsumm/services/tinyasr/tinyasr_model_store.dart';
import 'package:summsumm/services/tinyasr/wav_reader.dart';

/// Live transcription with TinyASR, recognised in its own isolate so that the
/// UI and the audio stream never wait for it.
class TinyAsrLiveTranscriber implements LiveTranscriber {
  TinyAsrLiveTranscriber({TinyAsrModelStore? store})
      : _store = store ?? TinyAsrModelStore();

  final TinyAsrModelStore _store;
  final _segments = StreamController<TranscriptSegment>.broadcast();
  SendPort? _audio;
  Completer<String>? _done;
  var _text = TinyAsrLiveText();
  var _seconds = 0.0;

  @override
  Stream<TranscriptSegment> get transcriptStream => _segments.stream;

  /// [language] is a TinyASR language code, or several separated by commas to
  /// detect which of them is spoken.
  @override
  Future<void> start({required String language}) async {
    if (_audio != null) return;
    final models = await _store.paths(language.split(','));
    final events = ReceivePort();
    final ready = Completer<SendPort>();
    final done = Completer<String>();
    final text = TinyAsrLiveText();
    _text = text;
    _seconds = 0;
    _done = done;

    void fail(Object error) {
      if (!ready.isCompleted) {
        ready.completeError(error);
      } else if (!done.isCompleted) {
        done.complete(text.committed);
      }
      events.close();
    }

    events.listen((message) {
      switch (message) {
        case SendPort port:
          ready.complete(port);
        case ('events', List<Object?> list):
          final added = text.apply(list);
          if (added.isNotEmpty) _emit(added, isFinal: true);
          _emit(text.partial, isFinal: false);
        case 'done':
          done.complete(text.committed);
          events.close();
        case ('error', String error):
          fail(StateError(error));
        case List<Object?> error: // uncaught error in the isolate
          fail(StateError('${error.first}'));
        case null: // isolate exited
          if (!ready.isCompleted || !done.isCompleted) {
            fail(StateError('TinyASR stopped unexpectedly'));
          }
      }
    });
    await Isolate.spawn(
      _recognize,
      (events.sendPort, models),
      onError: events.sendPort,
      onExit: events.sendPort,
    );
    _audio = await ready.future;
  }

  void _emit(String text, {required bool isFinal}) {
    _segments.add(TranscriptSegment(
      text: text,
      startTime: _seconds,
      endTime: _seconds,
      isFinal: isFinal,
    ));
  }

  @override
  void onAudioData(Uint8List pcm16Data) {
    if (_audio == null) return;
    _seconds += pcm16Data.length / 32000;
    _audio!.send(pcm16Data);
  }

  @override
  Future<String> stop() async {
    final audio = _audio;
    if (audio == null) return _text.committed;
    _audio = null;
    audio.send(null);
    return _done!.future;
  }

  Future<void> dispose() async {
    await stop();
    await _segments.close();
  }
}

Future<void> _recognize((SendPort, TinyAsrModelPaths) job) async {
  final (events, models) = job;
  final input = ReceivePort();
  try {
    final library = TinyAsrLibrary();
    final lid = models.lid == null
        ? null
        : library.lidLoad(File(models.lid!).readAsBytesSync(),
            File(models.vad).readAsBytesSync());
    Pointer<Void>? handle;
    Pointer<Void>? session;
    // Audio that waits until the language is known.
    final waiting = <double>[];
    var nextAttempt = _detectionStep;

    void push(Float32List samples) =>
        events.send(('events', library.sessionPush(session!, samples)));

    void open(String language) {
      handle = library.load(models.asr[language]!, models.vad);
      session = library.sessionNew(handle!, language);
      if (waiting.isNotEmpty) push(Float32List.fromList(waiting));
      waiting.clear();
    }

    String? detect() => library.lidDetect(
        lid!, Float32List.fromList(waiting), models.asr.keys);

    if (lid == null) open(models.asr.keys.first);
    events.send(input.sendPort);
    await for (final message in input) {
      if (message == null) break;
      final samples = pcm16ToFloat32(message as Uint8List);
      if (session != null) {
        push(samples);
        continue;
      }
      waiting.addAll(samples);
      // Detecting the language takes a few seconds of speech.
      if (waiting.length < nextAttempt) continue;
      nextAttempt += _detectionStep;
      final found = detect();
      if (found != null && models.asr.containsKey(found)) {
        open(found);
      } else if (waiting.length > _detectionWindow) {
        // Nothing was said; drop the oldest audio to stay within the window.
        waiting.removeRange(0, waiting.length - _detectionWindow);
        nextAttempt = waiting.length + _detectionStep;
      }
    }
    if (session == null && waiting.isNotEmpty) {
      final found = detect();
      if (found != null) {
        open(models.asr.containsKey(found) ? found : models.asr.keys.first);
      }
    }
    if (session != null) {
      events.send(('events', library.sessionFinish(session!)));
      library.sessionFree(session!);
      library.free(handle!);
    }
    if (lid != null) library.lidFree(lid);
    events.send('done');
  } catch (e) {
    events.send(('error', '$e'));
  } finally {
    input.close();
  }
}

const _detectionStep = 2 * 16000;
const _detectionWindow = 30 * 16000;

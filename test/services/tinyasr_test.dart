import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:summsumm/services/tinyasr/tinyasr_catalog.dart';
import 'package:summsumm/services/tinyasr/tinyasr_live_text.dart';
import 'package:summsumm/services/tinyasr/tinyasr_model_store.dart';
import 'package:summsumm/services/tinyasr/wav_reader.dart';

Map<String, Object?> _word(String text) => {'text': text};

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('tinyasr'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('every selectable language has a pack', () {
    for (final code in tinyAsrLanguages.keys) {
      expect(tinyAsrPackFor(code).codes.split(','), contains(code));
    }
    expect(tinyAsrPackFor('de').name, 'fr-de.tzf.gz');
    expect(tinyAsrPackFor('en').name, 'en-es-it-pt.tzf.gz');
  });

  test('live events: commits append, partials replace each other', () {
    final text = TinyAsrLiveText();

    expect(
        text.apply([
          {
            'type': 'partial',
            'open': [_word('Grü')],
            'tail': <Object>[]
          }
        ]),
        '');
    expect(text.partial, 'Grü');
    expect(
        text.apply([
          {
            'type': 'commit',
            'words': [_word('Grüezi'), _word('mitenand.')]
          },
          {
            'type': 'partial',
            'open': <Object>[],
            'tail': [_word('Hüt')]
          },
        ]),
        'Grüezi mitenand.');
    expect(text.committed, 'Grüezi mitenand.');
    expect(text.partial, 'Hüt');
  });

  test('reads all samples of a WAV with an extra chunk before the data', () {
    final bytes = BytesBuilder();
    void chunk(String id, List<int> data) {
      bytes.add(id.codeUnits);
      bytes.add((ByteData(4)..setUint32(0, data.length, Endian.little))
          .buffer
          .asUint8List());
      bytes.add(data);
    }

    bytes.add('RIFF\x00\x00\x00\x00WAVE'.codeUnits);
    chunk('LIST', [1, 2, 3, 4]);
    chunk('data',
        (Int16List(5)..fillRange(0, 5, 16384)).buffer.asUint8List());
    final file = File('${dir.path}/a.wav')..writeAsBytesSync(bytes.toBytes());
    final samples = <double>[];

    readWavInChunks(file.path, (chunk, _) => samples.addAll(chunk),
        chunkSamples: 2);

    expect(samples, List.filled(5, 0.5));
  });

  test('download unpacks a verified file and rejects a wrong checksum',
      () async {
    final packed = gzip.encode([1, 2, 3]);
    final store = TinyAsrModelStore(
      client: MockClient((_) async => http.Response.bytes(packed, 200)),
      baseDir: () async => dir,
    );
    final good =
        TinyAsrFile('good.bin.gz', '${sha256.convert(packed)}', packed.length);

    await store.fetch(good);
    await expectLater(
        store.fetch(const TinyAsrFile('bad.bin.gz', '00', 3)),
        throwsStateError);

    expect(File('${dir.path}/tinyasr_models/good.bin').readAsBytesSync(),
        [1, 2, 3]);
    expect(Directory('${dir.path}/tinyasr_models').listSync(), hasLength(1));
  });

  group('language packs', () {
    late TinyAsrModelStore store;

    setUp(() {
      store = TinyAsrModelStore(baseDir: () async => dir);
      Directory('${dir.path}/tinyasr_models').createSync();
    });

    void install(TinyAsrFile file) =>
        File('${dir.path}/tinyasr_models/${file.localName}')
            .writeAsBytesSync([1]);

    test('a shared pack stays while another language needs it', () async {
      install(tinyAsrVad);
      install(tinyAsrPackFor('de'));

      await store.delete('de', keep: ['de', 'fr']);
      expect(await store.isInstalled('fr'), isTrue);

      await store.delete('fr', keep: ['fr']);
      expect(await store.isInstalled('fr'), isFalse);
    });

    test('several languages need the detection model', () async {
      install(tinyAsrVad);
      install(tinyAsrPackFor('de'));

      expect(await store.isReady(['de']), isTrue);
      expect(await store.isReady(['de', 'fr']), isFalse);
      expect((await store.paths(['de'])).lid, isNull);
      await expectLater(store.paths(['de', 'fr']), throwsStateError);

      install(tinyAsrLid);
      final paths = await store.paths(['de', 'fr']);
      expect(paths.lid, endsWith('tinylid.bin'));
      expect(paths.asr['de'], paths.asr['fr']);
    });

    test('any installed pack of a language is used', () async {
      install(tinyAsrVad);
      install(tinyAsrPacksFor('en')[1]);

      expect(await store.isInstalled('en'), isTrue);
    });
  });
}

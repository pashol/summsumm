import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:summsumm/services/rag_engine_setup.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rag-setup-test-');
    await Directory(p.join(dir.path, 'rag')).create();
  });
  tearDown(() => dir.delete(recursive: true));

  File file(String name) => File(p.join(dir.path, name));

  const engineFiles = [
    'tokenizer.json',
    'model.onnx',
    'library_rag.sqlite',
    'library_rag.sqlite-wal',
    'library_rag_hnsw.hnsw.data',
    'rag/library_rag_metadata.json',
  ];

  test('drops model files and index of another embedding model', () async {
    for (final name in [...engineFiles, 'notes.json']) {
      await file(name).writeAsString('x');
    }

    await discardOtherEmbeddingModel(dir);

    for (final name in engineFiles) {
      expect(file(name).existsSync(), isFalse, reason: name);
    }
    expect(file('notes.json').existsSync(), isTrue);
  });

  test('keeps everything once the current model is in use', () async {
    for (final name in engineFiles) {
      await file(name).writeAsString('x');
    }
    await file('rag_embedding_model').writeAsString('e5-small-int8');

    await discardOtherEmbeddingModel(dir);

    for (final name in engineFiles) {
      expect(file(name).existsSync(), isTrue, reason: name);
    }
  });
}

import 'dart:io';

import 'package:mobile_rag_engine/mobile_rag_engine.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'library_rag_metadata_store.dart';

/// Change this together with the model assets; it triggers a new index.
const _embeddingModelId = 'e5-small-int8';
const _tokenizerAsset = 'assets/rag/e5-small-tokenizer.json';
const _modelAsset = 'assets/rag/e5-small-int8.onnx';
const _databaseName = 'library_rag.sqlite';

Future<void>? _pending;

/// Starts the RAG engine once, however many callers need it.
Future<void> ensureRagEngineInitialized() async {
  if (MobileRag.isInitialized) return;
  try {
    await (_pending ??= _initialize());
  } finally {
    _pending = null;
  }
}

Future<void> _initialize() async {
  final dir = await getApplicationDocumentsDirectory();
  await discardOtherEmbeddingModel(dir);
  await MobileRag.initialize(
    tokenizerAsset: _tokenizerAsset,
    modelAsset: _modelAsset,
    databaseName: _databaseName,
    threadLevel: ThreadUseLevel.medium,
    deferIndexWarmup: true,
  );
  await _marker(dir).writeAsString(_embeddingModelId);
}

File _marker(Directory dir) => File(p.join(dir.path, 'rag_embedding_model'));

/// Removes everything built with another embedding model.
///
/// The engine only copies its assets if the files are missing, and vectors of
/// different models can't be told apart (same dimensions), so neither the old
/// files nor the old index may survive. The marker is written after the engine
/// started, which also replaces files from an interrupted copy.
Future<void> discardOtherEmbeddingModel(Directory dir) async {
  final marker = _marker(dir);
  if (await marker.exists() &&
      await marker.readAsString() == _embeddingModelId) {
    return;
  }

  await LibraryRagMetadataStore(getBaseDir: () async => dir).clear();
  final stem = p.basenameWithoutExtension(_databaseName);
  await for (final entity in dir.list()) {
    if (entity is! File) continue;
    final name = p.basename(entity.path);
    if (name == 'tokenizer.json' ||
        name == 'model.onnx' ||
        name == p.basename(_modelAsset) ||
        name.startsWith(stem)) {
      await entity.delete();
    }
  }
}

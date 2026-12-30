import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:summsumm/services/tinyasr/tinyasr_catalog.dart';

typedef TinyAsrModelPaths = ({String asr, String vad});

/// Downloads TinyASR model files, verifies them and stores them unpacked.
class TinyAsrModelStore {
  TinyAsrModelStore({http.Client? client, Future<Directory> Function()? baseDir})
      : _client = client ?? http.Client(),
        _baseDir = baseDir ?? getApplicationDocumentsDirectory;

  final http.Client _client;
  final Future<Directory> Function() _baseDir;

  Future<File> _file(TinyAsrFile file) async {
    final dir = Directory('${(await _baseDir()).path}/tinyasr_models');
    await dir.create(recursive: true);
    return File('${dir.path}/${file.localName}');
  }

  Future<bool> isInstalled(String language) async =>
      await (await _file(tinyAsrPackFor(language))).exists() &&
      await (await _file(tinyAsrVad)).exists();

  /// Paths of the installed models for [language].
  Future<TinyAsrModelPaths> paths(String language) async {
    if (!await isInstalled(language)) {
      throw StateError(
          'TinyASR language pack not downloaded. Download it in the transcription settings.');
    }
    return (
      asr: (await _file(tinyAsrPackFor(language))).path,
      vad: (await _file(tinyAsrVad)).path,
    );
  }

  Future<void> download(
    String language, {
    void Function(double fraction)? onProgress,
  }) async {
    await fetch(tinyAsrVad);
    await fetch(tinyAsrPackFor(language), onProgress: onProgress);
  }

  Future<void> delete(String language) async {
    final file = await _file(tinyAsrPackFor(language));
    if (await file.exists()) await file.delete();
  }

  Future<void> fetch(
    TinyAsrFile file, {
    void Function(double fraction)? onProgress,
  }) async {
    final target = await _file(file);
    if (await target.exists()) return;
    final packed = File('${target.path}.gz.part');
    final unpacked = File('${target.path}.part');
    try {
      final response = await _client.send(
          http.Request('GET', Uri.parse('$tinyAsrBaseUrl${file.name}')));
      if (response.statusCode != 200) {
        throw HttpException('Download failed: HTTP ${response.statusCode}');
      }
      var received = 0;
      await response.stream.map((chunk) {
        received += chunk.length;
        onProgress?.call((received / file.size).clamp(0, 1).toDouble());
        return chunk;
      }).pipe(packed.openWrite());

      final digest = await sha256.bind(packed.openRead()).first;
      if (digest.toString() != file.sha256) {
        throw StateError('Checksum mismatch for ${file.name}');
      }
      await packed.openRead().transform(gzip.decoder).pipe(unpacked.openWrite());
      await unpacked.rename(target.path);
    } finally {
      if (await packed.exists()) await packed.delete();
      if (await unpacked.exists()) await unpacked.delete();
    }
  }
}

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:summsumm/services/tinyasr/tinyasr_catalog.dart';

/// [asr] maps language codes to model files. [lid] is set if there is more than
/// one language to choose from.
typedef TinyAsrModelPaths = ({
  Map<String, String> asr,
  String vad,
  String? lid,
});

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

  /// The installed pack that understands [language].
  Future<TinyAsrFile?> _installedPack(String language) async {
    for (final pack in tinyAsrPacksFor(language)) {
      if (await (await _file(pack)).exists()) return pack;
    }
    return null;
  }

  Future<bool> isInstalled(String language) async =>
      await _installedPack(language) != null &&
      await (await _file(tinyAsrVad)).exists();

  /// Whether everything to transcribe any of [languages] is there.
  Future<bool> isReady(List<String> languages) async {
    for (final language in languages) {
      if (!await isInstalled(language)) return false;
    }
    return languages.length < 2 || await (await _file(tinyAsrLid)).exists();
  }

  /// Paths of the installed models for [languages]. Languages that are not
  /// downloaded are left out.
  Future<TinyAsrModelPaths> paths(List<String> languages) async {
    final asr = <String, String>{};
    for (final language in languages) {
      final pack = await _installedPack(language);
      if (pack != null) asr[language] = (await _file(pack)).path;
    }
    final vad = await _file(tinyAsrVad);
    final lid = await _file(tinyAsrLid);
    if (asr.isEmpty ||
        !await vad.exists() ||
        (asr.length > 1 && !await lid.exists())) {
      throw StateError(
          'TinyASR language pack not downloaded. Download it in the transcription settings.');
    }
    return (asr: asr, vad: vad.path, lid: asr.length > 1 ? lid.path : null);
  }

  /// Downloads what is missing for [languages].
  Future<void> download(
    List<String> languages, {
    void Function(double fraction)? onProgress,
  }) async {
    final files = <TinyAsrFile>{
      tinyAsrVad,
      if (languages.length > 1) tinyAsrLid,
      for (final language in languages)
        await _installedPack(language) ?? tinyAsrPackFor(language),
    };
    final missing = [
      for (final file in files)
        if (!await (await _file(file)).exists()) file,
    ];
    final total = missing.fold(0, (sum, file) => sum + file.size);
    var done = 0;
    for (final file in missing) {
      await fetch(file,
          onProgress: (fraction) =>
              onProgress?.call((done + fraction * file.size) / total));
      done += file.size;
    }
  }

  /// Deletes the models of [language] that no language in [keep] needs.
  Future<void> delete(String language, {List<String> keep = const []}) async {
    final needed = {
      for (final other in keep)
        if (other != language) await _installedPack(other),
    };
    for (final pack in tinyAsrPacksFor(language)) {
      if (needed.contains(pack)) continue;
      final file = await _file(pack);
      if (await file.exists()) await file.delete();
    }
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

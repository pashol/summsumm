import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../services/processing_service.dart';
import '../../services/tinyasr/tinyasr_catalog.dart';
import '../../services/tinyasr/tinyasr_model_store.dart';
import 'tinyasr_language_picker.dart';
import 'transcription_settings_screen.dart';

final tinyAsrModelStoreProvider =
    Provider<TinyAsrModelStore>((ref) => TinyAsrModelStore());

/// Progress of the running download. Outlives the screen, so that a second
/// download cannot be started on the same files.
final _progressProvider = StateProvider<double?>((ref) => null);

/// The languages TinyASR may hear, and their downloads.
class TinyAsrSection extends ConsumerWidget {
  const TinyAsrSection({super.key});

  /// Downloads what [languages] need and saves them on success.
  Future<void> _download(
      BuildContext context, WidgetRef ref, List<String> languages) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final store = ref.read(tinyAsrModelStoreProvider);
    final progress = ref.read(_progressProvider.notifier);
    final settings = ref.read(settingsProvider.notifier);
    progress.state = 0;
    try {
      await ProcessingService().start();
      await store.download(languages,
          onProgress: (fraction) => progress.state = fraction);
      await settings.setTinyAsrLanguages(languages);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.downloadFailed(e.toString()))));
    } finally {
      await ProcessingService().stop();
      progress.state = null;
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, String code) async {
    final l10n = AppLocalizations.of(context)!;
    final store = ref.read(tinyAsrModelStoreProvider);
    final settings = ref.read(settingsProvider.notifier);
    final languages = ref.read(settingsProvider).tinyAsrLanguages;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.removeLanguageTitle(tinyAsrLanguages[code] ?? code)),
        content: Text(l10n.removeLanguageMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await store.delete(code, keep: languages);
    // The last language stays selected; only its files are deleted.
    await settings.setTinyAsrLanguages(languages.length > 1
        ? [
            for (final other in languages)
              if (other != code) other,
          ]
        : [...languages]);
    ref.invalidate(_installedProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final languages = ref.watch(settingsProvider).tinyAsrLanguages;
    final progress = ref.watch(_progressProvider);
    final installed = ref.watch(_installedProvider).valueOrNull;
    final busy = progress != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsHeader(l10n.myLanguages),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(languages.length > 1
              ? l10n.languageAutoHint
              : l10n.languageSingleHint),
        ),
        for (final code in languages)
          ListTile(
            title: Text(tinyAsrLanguages[code] ?? code),
            subtitle: installed == null
                ? null
                : Text(installed.languages.contains(code)
                    ? l10n.languageDownloaded
                    : l10n.languageNotDownloaded(_megabytes(code))),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (installed != null && !installed.languages.contains(code))
                  IconButton(
                    icon: const Icon(Icons.download),
                    tooltip: l10n.download,
                    onPressed: busy
                        ? null
                        : () => _download(context, ref, [...languages]),
                  ),
                if (languages.length > 1 ||
                    (installed?.languages.contains(code) ?? false))
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: l10n.delete,
                    onPressed:
                        busy ? null : () => _remove(context, ref, code),
                  ),
              ],
            ),
          ),
        if (!busy &&
            installed != null &&
            !installed.ready &&
            languages.every(installed.languages.contains))
          ListTile(
            title: Text(l10n.detectionModelMissing),
            trailing: IconButton(
              icon: const Icon(Icons.download),
              tooltip: l10n.download,
              onPressed: () => _download(context, ref, [...languages]),
            ),
          ),
        if (busy)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 4),
                Text(l10n
                    .downloadingPercent((progress * 100).toStringAsFixed(0))),
              ],
            ),
          ),
        ListTile(
          leading: const Icon(Icons.add),
          title: Text(l10n.addLanguage),
          enabled: !busy,
          onTap: () async {
            final code = await Navigator.push<String>(
              context,
              MaterialPageRoute(
                builder: (_) => TinyAsrLanguagePicker(exclude: languages),
              ),
            );
            if (code != null && context.mounted) {
              await _download(context, ref, [...languages, code]);
            }
          },
        ),
      ],
    );
  }
}

String _megabytes(String code) =>
    (tinyAsrPackFor(code).size / 1e6).round().toString();

/// Which of the chosen languages are on the device. Checked again whenever the
/// selection changes or a download ends.
final _installedProvider =
    FutureProvider.autoDispose<({Set<String> languages, bool ready})>(
        (ref) async {
  final languages =
      ref.watch(settingsProvider.select((s) => s.tinyAsrLanguages));
  ref.watch(_progressProvider.select((p) => p == null));
  final store = ref.watch(tinyAsrModelStoreProvider);
  return (
    languages: {
      for (final code in languages)
        if (await store.isInstalled(code)) code,
    },
    ready: await store.isReady(languages),
  );
});

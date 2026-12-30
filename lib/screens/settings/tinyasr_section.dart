import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_provider.dart';
import '../../services/processing_service.dart';
import '../../services/tinyasr/tinyasr_catalog.dart';
import '../../services/tinyasr/tinyasr_model_store.dart';

/// Language selection and language pack download for TinyASR.
class TinyAsrSection extends ConsumerStatefulWidget {
  const TinyAsrSection({super.key});

  @override
  ConsumerState<TinyAsrSection> createState() => _TinyAsrSectionState();
}

class _TinyAsrSectionState extends ConsumerState<TinyAsrSection> {
  final _store = TinyAsrModelStore();
  double? _progress;

  Future<void> _download(String language) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _progress = 0);
    try {
      await ProcessingService().start();
      await _store.download(language, onProgress: (fraction) {
        if (mounted) setState(() => _progress = fraction);
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Download failed: $e')));
    } finally {
      await ProcessingService().stop();
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(settingsProvider).tinyAsrLanguage;
    final notifier = ref.read(settingsProvider.notifier);
    final progress = _progress;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: language,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'TinyASR language',
                helperText: 'Fast, also live. One language per recording.',
              ),
              items: [
                const DropdownMenuItem(value: '', child: Text('Off (Whisper)')),
                for (final entry in tinyAsrLanguages.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: progress != null
                  ? null
                  : (code) => notifier.setTinyAsrLanguage(code ?? ''),
            ),
            if (progress != null) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: progress),
            ] else if (language.isNotEmpty)
              FutureBuilder<bool>(
                future: _store.isInstalled(language),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox(height: 48);
                  return snapshot.data!
                      ? TextButton.icon(
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Delete language pack'),
                          onPressed: () async {
                            await _store.delete(language);
                            if (mounted) setState(() {});
                          },
                        )
                      : TextButton.icon(
                          icon: const Icon(Icons.download),
                          label: Text(
                              'Download language pack (${(tinyAsrPackFor(language).size / 1e6).round()} MB)'),
                          onPressed: () => _download(language),
                        );
                },
              ),
          ],
        ),
      ),
    );
  }
}

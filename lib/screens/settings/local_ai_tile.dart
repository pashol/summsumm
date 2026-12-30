import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/local_llm_provider.dart';
import '../../providers/settings_provider.dart';

/// Switch for on-device AI, which downloads the model when first turned on.
class LocalAiTile extends ConsumerStatefulWidget {
  const LocalAiTile({super.key});

  @override
  ConsumerState<LocalAiTile> createState() => _LocalAiTileState();
}

class _LocalAiTileState extends ConsumerState<LocalAiTile> {
  double? _progress;

  Future<void> _change(bool enabled) async {
    final notifier = ref.read(settingsProvider.notifier);
    final localLlm = ref.read(localLlmServiceProvider);
    if (!enabled || await localLlm.isModelInstalled()) {
      await notifier.setLocalAiEnabled(enabled);
      return;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.localAiDownloadTitle),
        content: Text(l10n.localAiDownloadMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.download),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _progress = 0);
    try {
      await localLlm.downloadModel(onProgress: (progress) {
        if (mounted) setState(() => _progress = progress);
      });
      await notifier.setLocalAiEnabled(true);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.downloadFailed(e.toString()))));
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final enabled = ref.watch(settingsProvider).localAiEnabled;
    final progress = _progress;
    return SwitchListTile(
      secondary: const Icon(Icons.smart_toy_outlined),
      title: Text(l10n.localAiTitle),
      subtitle: Text(progress != null
          ? l10n.localAiDownloading((progress * 100).toStringAsFixed(0))
          : enabled
              ? '${l10n.localAiSubtitleEnabled}\n${l10n.localAiHint}'
              : l10n.localAiSubtitleDisabled),
      value: enabled,
      onChanged: progress != null ? null : _change,
    );
  }
}

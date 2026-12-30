import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../models/transcription_config.dart';
import '../../providers/model_download_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/processing_service.dart';
import '../../services/transcription_model_download_plan.dart';
import 'transcription_settings_screen.dart';

/// Download and choice of the Whisper models.
class WhisperSection extends ConsumerWidget {
  const WhisperSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsHeader(l10n.whisperModels),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(l10n.whisperModelsHint),
        ),
            // Download progress
            Consumer(
              builder: (context, ref, child) {
                final progressAsync = ref.watch(modelDownloadProgressProvider);
                return progressAsync.when(
                  data: (progress) {
                    if (progress.status == DownloadStatus.downloading) {
                      final modelName =
                          progress.modelSize?.name ?? progress.type.name;
                      return Column(
                        children: [
                          LinearProgressIndicator(value: progress.fraction),
                          const SizedBox(height: 4),
                          Text(
                              l10n.whisperDownloading(modelName,
                                  (progress.fraction * 100).toStringAsFixed(0))),
                          const SizedBox(height: 8),
                        ],
                      );
                    } else if (progress.status == DownloadStatus.extracting) {
                      final modelName =
                          progress.modelSize?.name ?? progress.type.name;
                      return Column(
                        children: [
                          const LinearProgressIndicator(),
                          const SizedBox(height: 4),
                          Text(l10n.whisperExtracting(modelName)),
                          const SizedBox(height: 8),
                        ],
                      );
                    }
                    return const SizedBox.shrink();
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                );
              },
            ),

            Consumer(
              builder: (context, ref, child) {
                final downloadedAsync = ref.watch(downloadedModelsProvider);
                final progressAsync = ref.watch(modelDownloadProgressProvider);
                return downloadedAsync.when(
                  data: (downloaded) {
                    return Column(
                      children: downloaded.entries.map((entry) {
                        final size = entry.key;
                        final isDownloaded = entry.value;
                        final isSelected = size == settings.onDeviceModelSize;
                        final isActive = isDownloaded && isSelected;
                        final label = switch (size) {
                          ModelSize.tiny => 'Tiny',
                          ModelSize.base => 'Base',
                          ModelSize.small => 'Small',
                        };
                        final sizeLabel = switch (size) {
                          ModelSize.tiny => '~75MB',
                          ModelSize.base => '~150MB',
                          ModelSize.small => '~500MB',
                        };

                        // Check if this model is currently downloading
                        final isDownloading =
                            progressAsync.valueOrNull?.status ==
                                    DownloadStatus.downloading &&
                                progressAsync.valueOrNull?.modelSize == size;
                        final isExtracting =
                            progressAsync.valueOrNull?.status ==
                                    DownloadStatus.extracting &&
                                progressAsync.valueOrNull?.modelSize == size;
                        final isBusy = isDownloading || isExtracting;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: isActive
                                ? const Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                  )
                                : (isDownloaded
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.circle_outlined,
                                          color: Colors.grey,
                                        ),
                                        onPressed: () =>
                                            notifier.setOnDeviceModelSize(size),
                                      )
                                    : (isBusy
                                        ? Icon(
                                            isExtracting
                                                ? Icons.archive
                                                : Icons.downloading,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          )
                                        : IconButton(
                                            icon: Icon(
                                              Icons.download,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                            ),
                                            onPressed: () async {
                                              final confirmed =
                                                  await showDialog<bool>(
                                                context: context,
                                                builder: (context) =>
                                                    AlertDialog(
                                                  title: Text(
                                                      l10n.whisperDownloadTitle),
                                                  content: Text(l10n
                                                      .whisperDownloadMessage(
                                                          label, sizeLabel)),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              context, false),
                                                      child:
                                                          Text(l10n.cancel),
                                                    ),
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              context, true),
                                                      child: Text(l10n.download),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              if (confirmed == true) {
                                                final manager = ref.read(
                                                    modelDownloadManagerProvider);
                                                final scaffoldMessenger =
                                                    ScaffoldMessenger.of(
                                                        context);

                                                final plan =
                                                    transcriptionModelDownloadPlan(
                                                  enableRealTimeTranscription:
                                                      settings.enableRealTimeTranscription,
                                                  onDeviceDiarization: settings
                                                      .onDeviceDiarization,
                                                );

                                                try {
                                                  await ProcessingService()
                                                      .start();
                                                  await manager
                                                      .downloadModel(size);
                                                  ref.invalidate(
                                                      downloadedModelsProvider);

                                                  if (plan.downloadStreamingModel &&
                                                      !await manager
                                                          .isStreamingModelAvailable(
                                                              'English')) {
                                                    scaffoldMessenger
                                                        .showSnackBar(
                                                      SnackBar(
                                                          content: Text(l10n
                                                              .whisperDownloadingExtra)),
                                                    );
                                                    await manager
                                                        .downloadStreamingModel(
                                                            'English');
                                                  }

                                                  if (plan.downloadDiarizationModels &&
                                                      !await manager
                                                          .isSegmentationModelAvailable()) {
                                                    scaffoldMessenger
                                                        .showSnackBar(
                                                      SnackBar(
                                                          content: Text(l10n
                                                              .whisperDownloadingExtra)),
                                                    );
                                                    await manager
                                                        .downloadSegmentationModel();
                                                  }

                                                  if (plan.downloadDiarizationModels &&
                                                      !await manager
                                                          .isEmbeddingModelAvailable()) {
                                                    scaffoldMessenger
                                                        .showSnackBar(
                                                      SnackBar(
                                                          content: Text(l10n
                                                              .whisperDownloadingExtra)),
                                                    );
                                                    await manager
                                                        .downloadEmbeddingModel();
                                                  }

                                                  scaffoldMessenger
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(l10n
                                                          .whisperAllDownloaded),
                                                      backgroundColor:
                                                          Colors.green,
                                                    ),
                                                  );
                                                } catch (e) {
                                                  scaffoldMessenger
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content: Text(l10n
                                                          .downloadFailed(
                                                              e.toString())),
                                                      backgroundColor:
                                                          Colors.red,
                                                    ),
                                                  );
                                                } finally {
                                                  await ProcessingService()
                                                      .stop();
                                                  ref.invalidate(
                                                      downloadedModelsProvider);
                                                }
                                              }
                                            },
                                          ))),
                            title: Text('$label ($sizeLabel)'),
                            subtitle: isActive
                                ? Text(l10n.whisperSelected,
                                    style: const TextStyle(color: Colors.green))
                                : (isBusy
                                    ? Text(
                                        isExtracting
                                            ? l10n.whisperExtracting(label)
                                            : l10n.whisperDownloading(
                                                label,
                                                ((progressAsync.valueOrNull
                                                                ?.fraction ??
                                                            0) *
                                                        100)
                                                    .toStringAsFixed(0)),
                                        style:
                                            const TextStyle(color: Colors.blue))
                                    : null),
                            trailing: isBusy
                                ? IconButton(
                                    icon: const Icon(Icons.cancel,
                                        color: Colors.orange),
                                    onPressed: () {
                                      ref
                                          .read(modelDownloadManagerProvider)
                                          .cancelDownload();
                                      ref.invalidate(downloadedModelsProvider);
                                    },
                                  )
                                : (isDownloaded
                                    ? IconButton(
                                        icon: const Icon(Icons.delete_outline,
                                            color: Colors.red),
                                        onPressed: () async {
                                          final confirmed =
                                              await showDialog<bool>(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              title: Text(l10n.whisperDeleteTitle),
                                              content:
                                                  Text(l10n.whisperDeleteMessage(label)),
                                              actions: [
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                          context, false),
                                                  child: Text(l10n.cancel),
                                                ),
                                                TextButton(
                                                  onPressed: () =>
                                                      Navigator.pop(
                                                          context, true),
                                                  child: Text(l10n.delete,
                                                      style: const TextStyle(
                                                          color: Colors.red)),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (confirmed == true) {
                                            final manager = ref.read(
                                                modelDownloadManagerProvider);
                                            await manager.deleteModel(size);
                                            ref.invalidate(
                                                downloadedModelsProvider);
                                          }
                                        },
                                      )
                                    : null),
                          ),
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  error: (_, __) => Text(l10n.whisperLoadError),
                );
              },
            ),

      ],
    );
  }
}

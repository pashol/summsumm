import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../models/transcription_config.dart';
import '../../providers/settings_provider.dart';
import '../../services/tinyasr/tinyasr_support.dart';
import 'tinyasr_section.dart';
import 'whisper_section.dart';

enum _Model { cloud, tinyAsr, whisper }

/// Choose the model first; only its settings are shown below.
class TranscriptionSettingsScreen extends ConsumerWidget {
  const TranscriptionSettingsScreen({super.key, this.showTinyAsr});

  /// Overrides the platform check in tests.
  final bool? showTinyAsr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final hasTinyAsr = showTinyAsr ?? tinyAsrSupported;
    final model = settings.transcriptionStrategy == TranscriptionStrategy.cloud
        ? _Model.cloud
        : settings.onDeviceEngine == OnDeviceEngine.tinyAsr && hasTinyAsr
            ? _Model.tinyAsr
            : _Model.whisper;

    Future<void> choose(_Model? chosen) async {
      if (chosen == null) return;
      if (chosen != _Model.cloud) {
        await notifier.setOnDeviceEngine(chosen == _Model.tinyAsr
            ? OnDeviceEngine.tinyAsr
            : OnDeviceEngine.whisper);
      }
      await notifier.setTranscriptionStrategy(chosen == _Model.cloud
          ? TranscriptionStrategy.cloud
          : TranscriptionStrategy.onDevice);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTranscriptionRow)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 8, 16, MediaQuery.of(context).padding.bottom + 16),
        children: [
          SettingsHeader(l10n.transcriptionModelHeader),
          RadioGroup<_Model>(
            groupValue: model,
            onChanged: choose,
            child: Column(
              children: [
                RadioListTile(
                  value: _Model.cloud,
                  title: Text(l10n.settingsCloud),
                  subtitle: Text(l10n.transcriptionCloudSubtitle),
                ),
                if (hasTinyAsr)
                  RadioListTile(
                    value: _Model.tinyAsr,
                    title: const Text('TinyASR'),
                    subtitle: Text(l10n.transcriptionTinyAsrSubtitle),
                  ),
                RadioListTile(
                  value: _Model.whisper,
                  title: const Text('Whisper'),
                  subtitle: Text(l10n.transcriptionWhisperSubtitle),
                ),
              ],
            ),
          ),
          if (model != _Model.cloud) ...[
            const Divider(),
            SwitchListTile(
              title: Text(l10n.liveTranscriptionSetting),
              subtitle: Text(l10n.liveTranscriptionSettingSubtitle),
              value: settings.enableRealTimeTranscription,
              onChanged: (v) async {
                if (v &&
                    model == _Model.whisper &&
                    settings.language == 'German') {
                  await showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text(l10n.liveEnglishOnlyTitle),
                      content: Text(l10n.liveEnglishOnlyMessage),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  );
                }
                await notifier.setEnableRealTimeTranscription(v);
              },
            ),
            SwitchListTile(
              title: Text(l10n.speakerDiarization),
              subtitle: Text(l10n.speakerDiarizationSubtitle),
              value: settings.onDeviceDiarization,
              onChanged: notifier.setOnDeviceDiarization,
            ),
            if (model == _Model.tinyAsr) const TinyAsrSection(),
            if (model == _Model.whisper) const WhisperSection(),
          ],
        ],
      ),
    );
  }
}

class SettingsHeader extends StatelessWidget {
  const SettingsHeader(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

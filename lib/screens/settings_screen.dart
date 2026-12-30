import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:summsumm/l10n/app_localizations.dart';

import '../models/app_settings.dart';
import '../models/summary_style.dart';
import '../models/transcription_config.dart';
import '../providers/settings_provider.dart';
import '../services/tinyasr/tinyasr_support.dart';
import '../utils/localized_strings.dart';
import '../widgets/glass_card.dart';
import 'backup_screen.dart';
import 'settings/about_screen.dart';
import 'settings/ai_models_screen.dart';
import 'settings/local_ai_tile.dart';
import 'settings/prompt_editor_screen.dart';
import 'settings/summary_language_screen.dart';
import 'settings/transcription_settings_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.isInitialSetup = false});

  final bool isInitialSetup;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool? _hasApiKey;

  @override
  void initState() {
    super.initState();
    if (!widget.isInitialSetup) _offerShortcut();
    _loadApiKeyStatus();
  }

  Future<void> _offerShortcut() async {
    try {
      const channel = MethodChannel('app.summsumm/intent');
      await channel.invokeMethod('offerSettingsShortcut');
    } catch (_) {}
  }

  Future<void> _loadApiKeyStatus() async {
    final provider = ref.read(settingsProvider).provider;
    final key =
        await ref.read(settingsProvider.notifier).getApiKey(provider);
    if (mounted) {
      setState(() => _hasApiKey = key != null && key.isNotEmpty);
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    // The provider or its key may have changed.
    if (mounted) await _loadApiKeyStatus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
        leading: widget.isInitialSetup ? null : const BackButton(),
        automaticallyImplyLeading: !widget.isInitialSetup,
      ),
      body: ListView(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).padding.bottom + 16,
        ),
        children: [
          if (widget.isInitialSetup) ...[
            const SizedBox(height: 16),
            GlassCard(
              color: cs.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.rocket_launch, color: cs.onPrimaryContainer),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.settingsSetupHint,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          _SettingsSection(
            title: l10n.settingsAiSection,
            children: [
              _SettingsRow(
                icon: Icons.psychology,
                title: l10n.settingsAiProviderRow,
                subtitle: [
                  [
                    settings.provider == 'openrouter'
                        ? l10n.settingsOpenRouter
                        : l10n.settingsOpenAi,
                    if (settings.activeModel.isNotEmpty) settings.activeModel,
                  ].join(' — '),
                  if (_hasApiKey != null)
                    _hasApiKey!
                        ? l10n.settingsConfigured
                        : l10n.settingsNotConfigured,
                ].join('\n'),
                onTap: () => _open(const AiModelsScreen()),
              ),
              _divider,
              const LocalAiTile(),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsRecordingSection,
            children: [
              _SettingsRow(
                icon: Icons.mic,
                title: l10n.settingsTranscriptionRow,
                subtitle: settings.transcriptionStrategy ==
                        TranscriptionStrategy.cloud
                    ? l10n.settingsCloud
                    : '${l10n.settingsOnDevice} — ${settings.onDeviceEngine == OnDeviceEngine.tinyAsr && tinyAsrSupported ? 'TinyASR' : 'Whisper'}',
                onTap: () => _open(const TranscriptionSettingsScreen()),
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsSummaryGroup,
            children: [
              _SettingsRow(
                icon: Icons.summarize,
                title: l10n.settingsSummaryLanguageRow,
                subtitle:
                    '${_getSummaryStyleTitle(context, settings)}, ${localizedLanguageName(context, settings.language)}',
                onTap: () => _open(const SummaryLanguageScreen()),
              ),
              _divider,
              _SettingsRow(
                icon: Icons.edit_note,
                title: l10n.settingsPromptsRow,
                subtitle:
                    '${settings.promptOverrides.length} ${l10n.edited}, ${settings.customPrompts.length} ${l10n.custom}',
                onTap: () => _open(const PromptEditorScreen()),
              ),
              _divider,
              ListTile(
                leading: const Icon(Icons.record_voice_over),
                title: Text(
                    '${l10n.settingsTtsSection} — ${settings.ttsSpeed.toStringAsFixed(1)}×'),
                subtitle: Slider(
                  value: settings.ttsSpeed,
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  label: '${settings.ttsSpeed.toStringAsFixed(1)}×',
                  onChanged: ref.read(settingsProvider.notifier).setTtsSpeed,
                  onChangeEnd: (_) =>
                      ref.read(settingsProvider.notifier).persistSettings(),
                ),
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsLibrarySection,
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.manage_search_outlined),
                title: Text(l10n.localLibraryChatTitle),
                subtitle: Text(settings.localLibraryChatEnabled
                    ? l10n.localLibraryChatSubtitleEnabled
                    : l10n.localLibraryChatSubtitleDisabled),
                value: settings.localLibraryChatEnabled,
                onChanged: ref
                    .read(settingsProvider.notifier)
                    .setLocalLibraryChatEnabled,
              ),
              _divider,
              SwitchListTile(
                secondary: const Icon(Icons.picture_as_pdf_outlined),
                title: Text(l10n.settingsShowExtractedPdfTextOnly),
                subtitle: Text(l10n.settingsShowExtractedPdfTextOnlySubtitle),
                value: settings.showExtractedPdfTextOnly,
                onChanged: ref
                    .read(settingsProvider.notifier)
                    .setShowExtractedPdfTextOnly,
              ),
            ],
          ),
          _SettingsSection(
            title: l10n.settingsAppSection,
            children: [
              ListTile(
                leading: const Icon(Icons.translate),
                title: Text(l10n.settingsAppLanguageLabel),
                trailing: DropdownButton<String?>(
                  value: settings.localeOverride,
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(
                        value: null, child: Text(l10n.settingsSystemDefault)),
                    DropdownMenuItem(
                        value: 'en', child: Text(l10n.langEnglish)),
                    DropdownMenuItem(value: 'de', child: Text(l10n.langGerman)),
                  ],
                  onChanged:
                      ref.read(settingsProvider.notifier).setLocaleOverride,
                ),
              ),
              _divider,
              _SettingsRow(
                icon: Icons.backup,
                title: l10n.settingsBackupRestoreRow,
                subtitle: '',
                onTap: () => _open(const BackupScreen()),
              ),
              _divider,
              _SettingsRow(
                icon: Icons.info_outline,
                title: l10n.settingsAboutRow,
                subtitle: l10n.appTitle,
                onTap: () => _open(const AboutScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _getSummaryStyleTitle(BuildContext context, AppSettings settings) {
  try {
    return SummaryStyle.values
        .byName(settings.summaryStyle)
        .localizedTitle(context);
  } catch (_) {
    return SummaryStyle.structured.localizedTitle(context);
  }
}

const _divider = Divider(height: 1, indent: 16, endIndent: 16);

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        GlassCard(
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
      trailing: Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
      onTap: onTap,
    );
  }
}

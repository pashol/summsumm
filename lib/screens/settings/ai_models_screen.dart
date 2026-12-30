import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:summsumm/l10n/app_localizations.dart';

import '../../models/app_settings.dart';
import '../../models/ai_model.dart';
import '../../providers/meeting_provider.dart' show aiServiceProvider;
import '../../providers/models_provider.dart' hide aiServiceProvider;
import '../../providers/settings_provider.dart';
import '../../services/ai_service.dart';

class AiModelsScreen extends ConsumerStatefulWidget {
  const AiModelsScreen({super.key});

  @override
  ConsumerState<AiModelsScreen> createState() => _AiModelsScreenState();
}

class _AiModelsScreenState extends ConsumerState<AiModelsScreen> {
  bool _showAdvanced = false;
  String _apiKey = '';
  final _keyCtrl = TextEditingController();
  bool _keyLoaded = false;
  bool _showKey = false;
  bool _testing = false;
  String? _testResult;
  bool _testFailed = false;

  @override
  void initState() {
    super.initState();
    _loadApiKey();
  }

  Future<void> _loadApiKey() async {
    final provider = ref.read(settingsProvider).provider;
    final key =
        await ref.read(settingsProvider.notifier).getApiKey(provider) ?? '';
    // The provider may have changed while reading.
    if (!mounted || ref.read(settingsProvider).provider != provider) return;
    setState(() {
      _apiKey = key;
      _keyCtrl.text = key;
      _keyLoaded = true;
    });
  }

  Future<void> _saveKey() async {
    // An unloaded, empty field must not overwrite the stored key.
    if (!_keyLoaded) return;
    final key = _keyCtrl.text.trim();
    await ref
        .read(settingsProvider.notifier)
        .saveApiKey(ref.read(settingsProvider).provider, key);
    if (mounted) setState(() => _apiKey = key);
  }

  Future<void> _switchProvider(String provider) async {
    await _saveKey();
    if (!mounted) return;
    setState(() {
      _keyLoaded = false;
      _keyCtrl.clear();
      _apiKey = '';
      _testResult = null;
    });
    await ref.read(settingsProvider.notifier).setProvider(provider);
    await _loadApiKey();
  }

  void _showResult(String message, {required bool failed}) {
    if (!mounted) return;
    setState(() {
      _testResult = message;
      _testFailed = failed;
    });
  }

  Future<void> _testConnection() async {
    final l10n = AppLocalizations.of(context)!;
    await _saveKey();
    final settings = ref.read(settingsProvider);
    if (_apiKey.isEmpty) {
      return _showResult(l10n.settingsEnterApiKeyFirst, failed: true);
    }
    if (settings.activeModel.isEmpty) {
      return _showResult(l10n.settingsSelectModelFirst, failed: true);
    }
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      await ref.read(aiServiceProvider).testConnection(
            apiKey: _apiKey,
            model: settings.activeModel,
            provider: settings.provider,
          );
      _showResult(l10n.settingsConnectionSuccess, failed: false);
    } on AiException catch (e) {
      _showResult(e.message, failed: true);
    } catch (e) {
      _showResult(e.toString(), failed: true);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final isProviderOpenAi = settings.provider == 'openai';

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsAiProviderRow),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.of(context).padding.bottom + 16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: settings.provider,
            decoration: InputDecoration(
              labelText: l10n.settingsProviderLabel,
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.dns_outlined),
            ),
            items: [
              DropdownMenuItem(
                value: 'openrouter',
                child: Text(l10n.settingsOpenRouter),
              ),
              DropdownMenuItem(
                value: 'openai',
                child: Text(l10n.settingsOpenAi),
              ),
            ],
            onChanged: (v) {
              if (v != null && v != settings.provider) _switchProvider(v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _keyCtrl,
            obscureText: !_showKey,
            decoration: InputDecoration(
              labelText: l10n.settingsApiKeyLabel,
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.key),
              suffixIcon: IconButton(
                icon: Icon(_showKey ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _showKey = !_showKey),
              ),
            ),
            onEditingComplete: _saveKey,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: _saveKey,
                  child: Text(l10n.settingsSaveKey),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _testing ? null : _testConnection,
                  icon: _testing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering),
                  label: Text(l10n.settingsTestButton),
                ),
              ),
            ],
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 8),
            Text(
              _testResult!,
              style: TextStyle(
                color: _testFailed
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 24),
          if (isProviderOpenAi) ...[
            DropdownButtonFormField<String>(
              initialValue: settings.openaiModel.isEmpty
                  ? kOpenAiModels.first.id
                  : settings.openaiModel,
              decoration: InputDecoration(
                labelText: l10n.settingsModelSection,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.psychology_outlined),
              ),
              items: kOpenAiModels
                  .map((m) => DropdownMenuItem(
                        value: m.id,
                        child: Text(m.name),
                      ),)
                  .toList(),
              onChanged: (v) {
                if (v != null) notifier.setOpenAiModel(v);
              },
            ),
          ] else ...[
            DropdownButtonFormField<String>(
              // Rebuilt when a model is picked from the full list below.
              key: ValueKey(settings.openrouterModel),
              isExpanded: true,
              initialValue: settings.openrouterModel.isEmpty
                  ? null
                  : settings.openrouterModel,
              decoration: InputDecoration(
                labelText: l10n.settingsModelSection,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.psychology_outlined),
              ),
              items: [
                for (final m in kCuratedModels)
                  DropdownMenuItem(value: m.id, child: Text(m.name)),
                if (settings.openrouterModel.isNotEmpty &&
                    !kCuratedModels
                        .any((m) => m.id == settings.openrouterModel))
                  DropdownMenuItem(
                    value: settings.openrouterModel,
                    child: Text(settings.openrouterModel),
                  ),
              ],
              onChanged: (v) {
                if (v != null) notifier.setOpenRouterModel(v);
              },
            ),
            const Divider(),
            ListTile(
              leading: Icon(
                _showAdvanced ? Icons.expand_less : Icons.expand_more,
              ),
              title: Text(l10n.settingsMoreModels),
              subtitle: Text(l10n.settingsSearchAllModels),
              contentPadding: EdgeInsets.zero,
              dense: true,
              onTap: () => setState(() => _showAdvanced = !_showAdvanced),
            ),
            if (_showAdvanced) ...[
              if (_apiKey.trim().isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    l10n.settingsEnterKeyFirst,
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                )
              else
                _AdvancedModelPicker(
                  settings: settings,
                  notifier: notifier,
                  apiKey: _apiKey.trim(),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _AdvancedModelPicker extends ConsumerStatefulWidget {
  const _AdvancedModelPicker({
    required this.settings,
    required this.notifier,
    required this.apiKey,
  });

  final AppSettings settings;
  final Settings notifier;
  final String apiKey;

  @override
  ConsumerState<_AdvancedModelPicker> createState() =>
      _AdvancedModelPickerState();
}

class _AdvancedModelPickerState extends ConsumerState<_AdvancedModelPicker> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final modelsAsync = ref.watch(openRouterModelsProvider(widget.apiKey));
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return modelsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.only(top: 8),
        child: LinearProgressIndicator(),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          AppLocalizations.of(context)!.settingsFailedToLoadModels(e.toString()),
          style: TextStyle(color: cs.error),
        ),
      ),
      data: (allModels) {
        var models = allModels;
        if (_searchQuery.isNotEmpty) {
          final q = _searchQuery.toLowerCase();
          models = models.where((m) {
            return m.name.toLowerCase().contains(q) ||
                m.id.toLowerCase().contains(q);
          }).toList();
        }

        final seriesMap = <String, List<AIModel>>{};
        for (final m in models) {
          final s = m.series;
          seriesMap.putIfAbsent(s, () => []).add(m);
        }
        final seriesList = seriesMap.keys.toList()..sort();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(context)!.settingsSearchModelsHint,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.4,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: seriesList.length,
                itemBuilder: (context, index) {
                  final series = seriesList[index];
                  final seriesModels = seriesMap[series]!;
                  return _SeriesGroup(
                    seriesName: series,
                    models: seriesModels,
                    selectedId: widget.settings.openrouterModel,
                    onSelected: (id) {
                      if (id != null) {
                        widget.notifier.setOpenRouterModel(id);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SeriesGroup extends StatelessWidget {
  const _SeriesGroup({
    required this.seriesName,
    required this.models,
    required this.selectedId,
    required this.onSelected,
  });

  final String seriesName;
  final List<AIModel> models;
  final String selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExpansionTile(
      title: Text(
        seriesName,
        style:
            theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      initiallyExpanded: false,
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      children: models.map((m) {
        final isSelected = m.id == selectedId;
        return ListTile(
          dense: true,
          selected: isSelected,
          title: Row(
            children: [
              Expanded(
                child: Text(
                  m.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              if (m.contextLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Text(
                    m.contextLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          trailing:
              isSelected ? const Icon(Icons.check_circle, size: 18) : null,
          onTap: () => onSelected(m.id),
        );
      }).toList(),
    );
  }
}

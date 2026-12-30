import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'custom_prompt.dart';
import 'transcription_config.dart';

/// Marks a nullable `copyWith` argument as not passed.
const _keep = Object();

// Older versions had one TinyASR language, empty to use Whisper.
OnDeviceEngine _engineFromJson(Map<String, dynamic> json) {
  final name = json['onDeviceEngine'] as String?;
  if (name != null) return OnDeviceEngine.values.byName(name);
  return json['tinyAsrLanguage'] == ''
      ? OnDeviceEngine.whisper
      : OnDeviceEngine.tinyAsr;
}

List<String> _languagesFromJson(Map<String, dynamic> json) {
  final languages = (json['tinyAsrLanguages'] as List<dynamic>?)?.cast<String>();
  if (languages != null && languages.isNotEmpty) return languages;
  final old = json['tinyAsrLanguage'] as String? ?? '';
  return [old.isEmpty ? 'de' : old];
}

class AppSettings {
  final String provider;
  final String openrouterModel;
  final String openaiModel;
  final String language;
  final String summaryStyle;
  final double ttsSpeed;
  final String? localeOverride;
  final TranscriptionStrategy transcriptionStrategy;
  final ModelSize onDeviceModelSize;
  final bool enableRealTimeTranscription;
  final bool onDeviceDiarization;
  final OnDeviceEngine onDeviceEngine;
  /// TinyASR language codes. With more than one, the language is detected.
  final List<String> tinyAsrLanguages;
  final bool localLibraryChatEnabled;
  final bool showExtractedPdfTextOnly;
  final bool localAiEnabled;
  final Map<String, String> promptOverrides;
  final List<CustomPrompt> customPrompts;
  final String? selectedCustomPromptId;

  const AppSettings({
    required this.provider,
    required this.openrouterModel,
    required this.openaiModel,
    required this.language,
    required this.summaryStyle,
    required this.ttsSpeed,
    this.localeOverride,
    this.transcriptionStrategy = TranscriptionStrategy.cloud,
    this.onDeviceModelSize = ModelSize.tiny,
    this.enableRealTimeTranscription = false,
    this.onDeviceDiarization = true,
    this.onDeviceEngine = OnDeviceEngine.tinyAsr,
    this.tinyAsrLanguages = const ['de'],
    this.localLibraryChatEnabled = false,
    this.showExtractedPdfTextOnly = false,
    this.localAiEnabled = false,
    this.promptOverrides = const {},
    this.customPrompts = const [],
    this.selectedCustomPromptId,
  });

  const AppSettings.defaults()
      : this(
          provider: 'openrouter',
          openrouterModel: '',
          openaiModel: '',
          language: 'Same as input',
          summaryStyle: 'structured',
          ttsSpeed: 1.0,
          localeOverride: null,
          transcriptionStrategy: TranscriptionStrategy.cloud,
          onDeviceModelSize: ModelSize.tiny,
          enableRealTimeTranscription: false,
          onDeviceDiarization: true,
          onDeviceEngine: OnDeviceEngine.tinyAsr,
          tinyAsrLanguages: const ['de'],
          localLibraryChatEnabled: false,
          showExtractedPdfTextOnly: false,
          localAiEnabled: false,
          promptOverrides: const {},
          customPrompts: const [],
          selectedCustomPromptId: null,
        );

  AppSettings copyWith({
    String? provider,
    String? openrouterModel,
    String? openaiModel,
    String? language,
    String? summaryStyle,
    double? ttsSpeed,
    Object? localeOverride = _keep,
    TranscriptionStrategy? transcriptionStrategy,
    ModelSize? onDeviceModelSize,
    bool? enableRealTimeTranscription,
    bool? onDeviceDiarization,
    OnDeviceEngine? onDeviceEngine,
    List<String>? tinyAsrLanguages,
    bool? localLibraryChatEnabled,
    bool? showExtractedPdfTextOnly,
    bool? localAiEnabled,
    Map<String, String>? promptOverrides,
    List<CustomPrompt>? customPrompts,
    Object? selectedCustomPromptId = _keep,
  }) =>
      AppSettings(
        provider: provider ?? this.provider,
        openrouterModel: openrouterModel ?? this.openrouterModel,
        openaiModel: openaiModel ?? this.openaiModel,
        language: language ?? this.language,
        summaryStyle: summaryStyle ?? this.summaryStyle,
        ttsSpeed: ttsSpeed ?? this.ttsSpeed,
        localeOverride: identical(localeOverride, _keep)
            ? this.localeOverride
            : localeOverride as String?,
        transcriptionStrategy: transcriptionStrategy ?? this.transcriptionStrategy,
        onDeviceModelSize: onDeviceModelSize ?? this.onDeviceModelSize,
        enableRealTimeTranscription: enableRealTimeTranscription ?? this.enableRealTimeTranscription,
        onDeviceDiarization: onDeviceDiarization ?? this.onDeviceDiarization,
        onDeviceEngine: onDeviceEngine ?? this.onDeviceEngine,
        tinyAsrLanguages: tinyAsrLanguages ?? this.tinyAsrLanguages,
        localLibraryChatEnabled: localLibraryChatEnabled ?? this.localLibraryChatEnabled,
        showExtractedPdfTextOnly:
            showExtractedPdfTextOnly ?? this.showExtractedPdfTextOnly,
        localAiEnabled: localAiEnabled ?? this.localAiEnabled,
        promptOverrides: promptOverrides ?? this.promptOverrides,
        customPrompts: customPrompts ?? this.customPrompts,
        selectedCustomPromptId: identical(selectedCustomPromptId, _keep)
            ? this.selectedCustomPromptId
            : selectedCustomPromptId as String?,
      );

  Map<String, dynamic> toJson() => {
        'provider': provider,
        'openrouterModel': openrouterModel,
        'openaiModel': openaiModel,
        'language': language,
        'summaryStyle': summaryStyle,
        'ttsSpeed': ttsSpeed,
        'localeOverride': localeOverride,
        'transcriptionStrategy': transcriptionStrategy.name,
        'onDeviceModelSize': onDeviceModelSize.name,
        'enableRealTimeTranscription': enableRealTimeTranscription,
        'onDeviceDiarization': onDeviceDiarization,
        'onDeviceEngine': onDeviceEngine.name,
        'tinyAsrLanguages': tinyAsrLanguages,
        'localLibraryChatEnabled': localLibraryChatEnabled,
        'showExtractedPdfTextOnly': showExtractedPdfTextOnly,
        'localAiEnabled': localAiEnabled,
        'promptOverrides': promptOverrides,
        'customPrompts': customPrompts.map((p) => p.toJson()).toList(),
        'selectedCustomPromptId': selectedCustomPromptId,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        provider: json['provider'] as String? ?? 'openrouter',
        openrouterModel: json['openrouterModel'] as String? ?? '',
        openaiModel: json['openaiModel'] as String? ?? '',
        language: json['language'] as String? ?? 'English',
        summaryStyle: json['summaryStyle'] as String? ?? 'structured',
        ttsSpeed: (json['ttsSpeed'] as num?)?.toDouble() ?? 1.0,
        localeOverride: json['localeOverride'] as String?,
        transcriptionStrategy: TranscriptionStrategy.values.byName(
          json['transcriptionStrategy'] as String? ?? 'cloud',
        ),
        onDeviceModelSize: ModelSize.values.byName(
          json['onDeviceModelSize'] as String? ?? 'base',
        ),
        enableRealTimeTranscription:
            json['enableRealTimeTranscription'] as bool? ?? false,
        onDeviceDiarization: json['onDeviceDiarization'] as bool? ?? true,
        onDeviceEngine: _engineFromJson(json),
        tinyAsrLanguages: _languagesFromJson(json),
        localLibraryChatEnabled: json['localLibraryChatEnabled'] as bool? ?? false,
        showExtractedPdfTextOnly:
            json['showExtractedPdfTextOnly'] as bool? ?? false,
        localAiEnabled: json['localAiEnabled'] as bool? ?? false,
        promptOverrides: (json['promptOverrides'] as Map<String, dynamic>?)?.map(
              (k, v) => MapEntry(k, v?.toString() ?? ''),
            ) ??
            const {},
        customPrompts: (json['customPrompts'] as List<dynamic>?)
            ?.map((e) => CustomPrompt.fromJson(e as Map<String, dynamic>))
            .toList() ??
            const [],
        selectedCustomPromptId: json['selectedCustomPromptId'] as String?,
      );

  String get activeModel =>
      provider == 'openai' ? openaiModel : openrouterModel;

  String toJsonString() => jsonEncode(toJson());

  factory AppSettings.fromJsonString(String s) =>
      AppSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppSettings &&
        other.provider == provider &&
        other.openrouterModel == openrouterModel &&
        other.openaiModel == openaiModel &&
        other.language == language &&
        other.summaryStyle == summaryStyle &&
        other.ttsSpeed == ttsSpeed &&
        other.localeOverride == localeOverride &&
        other.transcriptionStrategy == transcriptionStrategy &&
        other.onDeviceModelSize == onDeviceModelSize &&
        other.onDeviceEngine == onDeviceEngine &&
        listEquals(other.tinyAsrLanguages, tinyAsrLanguages) &&
        other.enableRealTimeTranscription == enableRealTimeTranscription &&
        other.onDeviceDiarization == onDeviceDiarization &&
        other.localLibraryChatEnabled == localLibraryChatEnabled &&
        other.showExtractedPdfTextOnly == showExtractedPdfTextOnly &&
        other.localAiEnabled == localAiEnabled &&
        other.promptOverrides == promptOverrides &&
        listEquals(other.customPrompts, customPrompts) &&
        other.selectedCustomPromptId == selectedCustomPromptId;
  }

  @override
  int get hashCode => Object.hashAll([
        provider,
        openrouterModel,
        openaiModel,
        language,
        summaryStyle,
        ttsSpeed,
        localeOverride,
        transcriptionStrategy,
        onDeviceModelSize,
        onDeviceEngine,
        Object.hashAll(tinyAsrLanguages),
        enableRealTimeTranscription,
        onDeviceDiarization,
        localLibraryChatEnabled,
        showExtractedPdfTextOnly,
        localAiEnabled,
        promptOverrides,
        Object.hashAll(customPrompts),
        selectedCustomPromptId,
      ]);
}

class CuratedModel {
  final String id;
  final String name;
  final String series;

  const CuratedModel({
    required this.id,
    required this.name,
    required this.series,
  });
}

const kCuratedModels = [
  CuratedModel(
    id: 'openrouter/free',
    name: 'Auto (Best Free Model)',
    series: 'Auto',
  ),
  CuratedModel(
    id: 'google/gemini-3-flash-preview',
    name: 'Gemini 3 Flash',
    series: 'Google',
  ),
  CuratedModel(
    id: 'deepseek/deepseek-v3.2',
    name: 'DeepSeek V3.2',
    series: 'DeepSeek',
  ),
  CuratedModel(
    id: 'anthropic/claude-haiku-4.5',
    name: 'Claude Haiku 4.5',
    series: 'Anthropic',
  ),
  CuratedModel(
    id: 'openai/gpt-5.4-mini',
    name: 'GPT-5.4 Mini',
    series: 'OpenAI',
  ),
  CuratedModel(
    id: 'mistralai/mistral-small-3.2-24b-instruct',
    name: 'Mistral Small 3.2',
    series: 'Mistral',
  ),
  CuratedModel(
    id: 'anthropic/claude-sonnet-4.6',
    name: 'Claude Sonnet 4.6',
    series: 'Anthropic',
  ),
  CuratedModel(
    id: 'anthropic/claude-opus-4.6',
    name: 'Claude Opus 4.6',
    series: 'Anthropic',
  ),
];

const kOpenAiModels = [
  CuratedModel(id: 'gpt-5.4-nano', name: 'GPT-5.4 Nano', series: 'OpenAI'),
  CuratedModel(id: 'gpt-5.4-mini', name: 'GPT-5.4 Mini', series: 'OpenAI'),
  CuratedModel(id: 'gpt-5.4', name: 'GPT-5.4', series: 'OpenAI'),
];

const kSupportedLanguages = [
  'Same as input',
  'English',
  'German',
  'French',
  'Spanish',
  'Italian',
  'Portuguese',
  'Russian',
  'Chinese',
  'Japanese',
  'Korean',
  'Arabic',
  'Hindi',
  'Dutch',
  'Polish',
  'Turkish',
];

const Map<String, String> kLanguageTtsCode = {
  'English': 'en-US',
  'German': 'de-DE',
  'French': 'fr-FR',
  'Spanish': 'es-ES',
  'Italian': 'it-IT',
  'Portuguese': 'pt-BR',
  'Russian': 'ru-RU',
  'Chinese': 'zh-CN',
  'Japanese': 'ja-JP',
  'Korean': 'ko-KR',
  'Arabic': 'ar-SA',
  'Hindi': 'hi-IN',
  'Dutch': 'nl-NL',
  'Polish': 'pl-PL',
  'Turkish': 'tr-TR',
};

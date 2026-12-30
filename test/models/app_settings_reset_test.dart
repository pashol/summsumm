import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/models/app_settings.dart';
import 'package:summsumm/models/transcription_config.dart';

void main() {
  const defaults = AppSettings.defaults();

  test('locale override and custom prompt can be reset to null', () {
    final chosen = defaults.copyWith(
      localeOverride: 'de',
      selectedCustomPromptId: 'a',
    );

    final reset = chosen.copyWith(
      localeOverride: null,
      selectedCustomPromptId: null,
    );

    expect(reset.localeOverride, isNull);
    expect(reset.selectedCustomPromptId, isNull);
    expect(chosen.copyWith().localeOverride, 'de');
    expect(chosen.copyWith().selectedCustomPromptId, 'a');
  });

  Map<String, dynamic> oldJson(String? language) {
    final json = defaults.toJson()
      ..remove('onDeviceEngine')
      ..remove('tinyAsrLanguages');
    if (language != null) json['tinyAsrLanguage'] = language;
    return json;
  }

  test('migrates the single TinyASR language', () {
    final settings = AppSettings.fromJson(oldJson('fr'));

    expect(settings.onDeviceEngine, OnDeviceEngine.tinyAsr);
    expect(settings.tinyAsrLanguages, ['fr']);
  });

  test('migrates "Off (Whisper)" to the Whisper engine', () {
    final settings = AppSettings.fromJson(oldJson(''));

    expect(settings.onDeviceEngine, OnDeviceEngine.whisper);
    expect(settings.tinyAsrLanguages, ['de']);
  });

  test('keeps engine and languages across a round trip', () {
    final settings = defaults.copyWith(
      onDeviceEngine: OnDeviceEngine.whisper,
      tinyAsrLanguages: ['de', 'en'],
    );

    final restored = AppSettings.fromJson(settings.toJson());

    expect(restored.onDeviceEngine, OnDeviceEngine.whisper);
    expect(restored.tinyAsrLanguages, ['de', 'en']);
  });
}

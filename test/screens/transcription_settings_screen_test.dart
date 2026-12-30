import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/l10n/app_localizations.dart';
import 'package:summsumm/models/app_settings.dart';
import 'package:summsumm/models/transcription_config.dart';
import 'package:summsumm/providers/settings_provider.dart';
import 'package:summsumm/screens/settings/tinyasr_section.dart';
import 'package:summsumm/screens/settings/transcription_settings_screen.dart';
import 'package:summsumm/services/tinyasr/tinyasr_model_store.dart';

class _LoadedSettings extends Settings {
  _LoadedSettings(this.initial);

  final AppSettings initial;

  @override
  AppSettings build() => initial;

  @override
  Future<void> setTranscriptionStrategy(TranscriptionStrategy strategy) async {
    state = state.copyWith(transcriptionStrategy: strategy);
  }

  @override
  Future<void> setOnDeviceEngine(OnDeviceEngine engine) async {
    state = state.copyWith(onDeviceEngine: engine);
  }
}

class _EmptyStore extends TinyAsrModelStore {
  @override
  Future<bool> isInstalled(String language) async => false;

  @override
  Future<bool> isReady(List<String> languages) async => false;
}

void main() {
  Future<void> pump(WidgetTester tester, AppSettings settings) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => _LoadedSettings(settings)),
          tinyAsrModelStoreProvider.overrideWithValue(_EmptyStore()),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: TranscriptionSettingsScreen(showTinyAsr: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('only the settings of the chosen model are shown',
      (tester) async {
    await pump(tester, const AppSettings.defaults());

    expect(find.text('Live transcription'), findsNothing);
    expect(find.text('My languages'), findsNothing);

    await tester.tap(find.text('TinyASR'));
    await tester.pumpAndSettle();

    expect(find.text('Live transcription'), findsOneWidget);
    expect(find.text('My languages'), findsOneWidget);
    expect(find.text('Deutsch'), findsOneWidget);
    expect(find.text('Whisper models'), findsNothing);
  });
}

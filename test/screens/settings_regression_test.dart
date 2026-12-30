import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/l10n/app_localizations.dart';
import 'package:summsumm/models/app_settings.dart';
import 'package:summsumm/providers/settings_provider.dart';
import 'package:summsumm/screens/settings/ai_models_screen.dart';
import 'package:summsumm/screens/settings/prompt_editor_screen.dart';
import 'package:summsumm/screens/settings_screen.dart';

class _FakeSettings extends Settings {
  final keys = <String, String>{
    'openrouter': 'router-key',
    'openai': 'openai-key',
  };

  @override
  AppSettings build() => const AppSettings.defaults();

  @override
  Future<String?> getApiKey(String provider) async => keys[provider];

  @override
  Future<void> saveApiKey(String provider, String key) async {
    keys[provider] = key;
  }

  @override
  Future<void> setProvider(String provider) async {
    state = state.copyWith(provider: provider);
  }

  @override
  Future<void> setPromptOverride(String style, String text) async {
    state = state.copyWith(promptOverrides: {style: text});
  }
}

void main() {
  late _FakeSettings notifier;

  Future<void> pump(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => notifier = _FakeSettings()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String keyField(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField).first).controller!.text;

  testWidgets('switching the provider shows its key and keeps both',
      (tester) async {
    await pump(tester, const AiModelsScreen());
    expect(keyField(tester), 'router-key');

    await tester.tap(find.text('OpenRouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenAI').last);
    await tester.pumpAndSettle();

    expect(keyField(tester), 'openai-key');
    expect(notifier.keys,
        {'openrouter': 'router-key', 'openai': 'openai-key'});
  });

  testWidgets('API status is checked again after returning', (tester) async {
    await pump(tester, const SettingsScreen());
    expect(find.textContaining('Configured'), findsOneWidget);

    await tester.tap(find.text('Provider & model'));
    await tester.pumpAndSettle();
    notifier.keys.clear();
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.textContaining('Not configured'), findsOneWidget);
  });

  testWidgets('a prompt edit is saved without delay', (tester) async {
    await pump(tester, const PromptEditorScreen());

    await tester.enterText(find.byType(TextField).first, 'My prompt');

    expect(notifier.state.promptOverrides['structured'], 'My prompt');
  });
}

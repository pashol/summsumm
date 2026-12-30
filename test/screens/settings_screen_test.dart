import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:summsumm/l10n/app_localizations.dart';
import 'package:summsumm/models/app_settings.dart';
import 'package:summsumm/providers/settings_provider.dart';
import 'package:summsumm/screens/settings_screen.dart';

class _LoadedSettings extends Settings {
  @override
  AppSettings build() => const AppSettings.defaults();

  @override
  Future<void> load() async {}

  @override
  Future<String?> getApiKey(String provider) async => 'test-key';

  @override
  Future<void> setShowExtractedPdfTextOnly(bool enabled) async {
    state = state.copyWith(showExtractedPdfTextOnly: enabled);
  }

  @override
  Future<void> setLocaleOverride(String? languageCode) async {
    state = state.copyWith(localeOverride: languageCode);
  }
}

void main() {
  testWidgets('settings exposes app info through About', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'summsumm',
      packageName: 'app.summsumm',
      version: '1.2.3',
      buildNumber: '4',
      buildSignature: '',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsProvider.overrideWith(_LoadedSettings.new)],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsScreen(),
        ),
      ),
    );

    final aboutRow = find.widgetWithText(ListTile, 'About');

    await tester.scrollUntilVisible(aboutRow, 500);
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();

    expect(aboutRow, findsOneWidget);

    await tester.tap(aboutRow);
    await tester.pumpAndSettle();

    expect(find.text('AI Text Summarizer'), findsOneWidget);
    expect(find.text('Version 1.2.3  (4)'), findsOneWidget);
  });

  testWidgets('PDF text switch and app language work in the list',
      (tester) async {
    late _LoadedSettings notifier;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsProvider.overrideWith(() => notifier = _LoadedSettings()),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pdf =
        find.widgetWithText(SwitchListTile, 'Show extracted PDF text only');
    await tester.scrollUntilVisible(pdf, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(pdf);
    await tester.pumpAndSettle();
    await tester.tap(pdf);
    await tester.pumpAndSettle();
    expect(notifier.state.showExtractedPdfTextOnly, isTrue);

    Future<void> chooseLanguage(String current, String next) async {
      final selected = find.text(current);
      await tester.scrollUntilVisible(selected, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(selected);
      await tester.pumpAndSettle();
      await tester.tap(selected);
      await tester.pumpAndSettle();
      await tester.tap(find.text(next).last);
      await tester.pumpAndSettle();
    }

    await chooseLanguage('System Default', 'German');
    expect(notifier.state.localeOverride, 'de');
    await chooseLanguage('German', 'System Default');
    expect(notifier.state.localeOverride, isNull);
  });
}

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'KI-Textzusammenfassung';

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get settingsSetupHint =>
      'Lege deinen API-Schlüssel fest, um zu beginnen.';

  @override
  String get settingsModelSection => 'Modell';

  @override
  String get settingsProviderLabel => 'Anbieter';

  @override
  String get settingsOpenRouter => 'OpenRouter';

  @override
  String get settingsOpenAi => 'OpenAI';

  @override
  String get settingsMoreModels => 'Weitere Modelle';

  @override
  String get settingsSearchAllModels => 'Alle OpenRouter-Modelle durchsuchen';

  @override
  String get settingsEnterKeyFirst =>
      'Gib zuerst deinen API-Schlüssel ein, um Modelle zu laden.';

  @override
  String settingsApiKeySection(String provider) {
    return '$provider API-Schlüssel';
  }

  @override
  String get settingsApiKeyLabel => 'API-Schlüssel';

  @override
  String get settingsSaveKey => 'Schlüssel speichern';

  @override
  String get settingsTestButton => 'Testen';

  @override
  String get settingsConnectionSuccess => 'Verbindung erfolgreich!';

  @override
  String get settingsEnterApiKeyFirst => 'Zuerst einen API-Schlüssel eingeben';

  @override
  String get settingsSelectModelFirst => 'Zuerst ein Modell auswählen';

  @override
  String get settingsSummarySection => 'Zusammenfassung';

  @override
  String get settingsStyleLabel => 'Stil';

  @override
  String get settingsLanguageLabel => 'Sprache';

  @override
  String get settingsTtsSection => 'Text-to-Speech';

  @override
  String get settingsSearchModelsHint => 'Modelle suchen...';

  @override
  String settingsFailedToLoadModels(String error) {
    return 'Modelle konnten nicht geladen werden: $error';
  }

  @override
  String get settingsAppLanguageLabel => 'App-Sprache';

  @override
  String get settingsSystemDefault => 'Systemstandard';

  @override
  String get settingsShowExtractedPdfTextOnly =>
      'Nur extrahierten PDF-Text anzeigen';

  @override
  String get settingsShowExtractedPdfTextOnlySubtitle =>
      'Verwendet die extrahierte Textansicht statt des originalen eingebetteten PDFs.';

  @override
  String get libraryTitle => 'Bibliothek';

  @override
  String get libraryImportFile => 'Datei importieren';

  @override
  String get libraryArchived => 'Archiviert';

  @override
  String get librarySettings => 'Einstellungen';

  @override
  String get libraryNoItems => 'Noch keine Einträge';

  @override
  String libraryError(String error) {
    return 'Fehler: $error';
  }

  @override
  String libraryImportFailed(String error) {
    return 'Import fehlgeschlagen: $error';
  }

  @override
  String get libraryShare => 'Teilen';

  @override
  String get libraryRename => 'Umbenennen';

  @override
  String get libraryArchive => 'Archivieren';

  @override
  String get libraryDelete => 'Löschen';

  @override
  String get libraryDeleteDocument => 'Dokument löschen?';

  @override
  String get libraryDeleteMeeting => 'Meeting löschen?';

  @override
  String get libraryDeleteDocumentConfirm =>
      'Dies wird diese Dokumentzusammenfassung dauerhaft löschen.';

  @override
  String get libraryDeleteMeetingConfirm =>
      'Dies wird die Aufnahme und alle Daten dauerhaft löschen.';

  @override
  String get cancelButton => 'Abbrechen';

  @override
  String get saveButton => 'Speichern';

  @override
  String get deleteButton => 'Löschen';

  @override
  String get libraryRenameMeeting => 'Meeting umbenennen';

  @override
  String get summarizeButton => 'Zusammenfassen';

  @override
  String get transcribeButton => 'Transkribieren';

  @override
  String get retryButton => 'Wiederholen';

  @override
  String get reTranscribeButton => 'Neu transkribieren';

  @override
  String get reTranscribeConfirmTitle => 'Transkript ersetzen?';

  @override
  String get reTranscribeConfirmBody =>
      'Dadurch werden das vorhandene Transkript, die Diarisierung und alle Zusammenfassungen ersetzt. Diese Aktion kann nicht rückgängig gemacht werden.';

  @override
  String get libraryFailedDetails => 'Fehlgeschlagen — tippen für Details';

  @override
  String get libraryArchivedSnackbar => 'Meeting archiviert';

  @override
  String get undoButton => 'Rückgängig';

  @override
  String get shareTitle => 'Teilen';

  @override
  String get shareAudio => 'Audio teilen';

  @override
  String get shareTranscript => 'Transkript teilen';

  @override
  String get shareSummary => 'Zusammenfassung teilen';

  @override
  String get shareAudioNotFound => 'Audiodatei nicht gefunden';

  @override
  String get meetingDetailTabSummary => 'Zusammenfassung';

  @override
  String get meetingDetailTabTranscript => 'Transkript';

  @override
  String get meetingDetailTabContent => 'Inhalt';

  @override
  String get meetingDetailTabChat => 'Chat';

  @override
  String get meetingDetailDuration => 'Dauer';

  @override
  String get meetingDetailRecorded => 'Aufgenommen';

  @override
  String get meetingDetailTranscribedBy => 'Transkribiert von';

  @override
  String get meetingDetailNoTranscript =>
      'Noch kein Transkript.\nWechsle zum Transkript-Tab, um zu transkribieren.';

  @override
  String get meetingDetailTranscribing => 'Transkribieren…';

  @override
  String get meetingDetailSummarizing => 'Zusammenfassen…';

  @override
  String get meetingDetailErrorOccurred => 'Ein Fehler ist aufgetreten';

  @override
  String get meetingDetailGenerateSummary => 'Zusammenfassung erstellen';

  @override
  String meetingDetailGenerateConfirm(String language, String style) {
    return 'Eine neue Zusammenfassung in $language mit $style-Stil erstellen?';
  }

  @override
  String get meetingDetailGenerate => 'Erstellen';

  @override
  String get meetingDetailNotRecording =>
      'Dies ist ein Dokument, keine Aufnahme.\nWechsle zum Zusammenfassung-Tab, um es zu verarbeiten.';

  @override
  String get meetingDetailDiarizationRequires =>
      'Diarisierung erfordert OpenRouter';

  @override
  String get meetingDetailDiarizeSpeakers => 'Sprecher diarisieren';

  @override
  String get meetingDetailDocumentContent =>
      'Dies ist der importierte Dokumentinhalt, kein Transkript.';

  @override
  String get meetingDetailDocumentNotReady =>
      'Dokumentinhalt noch nicht verfügbar.\nWechsle zum Zusammenfassung-Tab, um es zu verarbeiten.';

  @override
  String get meetingDetailPdfFileMissing =>
      'Originale PDF-Datei nicht verfügbar.';

  @override
  String get meetingDetailTranscribeFirst =>
      'Transkribiere zuerst das Meeting, um zu chatten.';

  @override
  String get meetingDetailChatHint => 'Frage zu diesem Meeting…';

  @override
  String summarySheetFailedRecording(String error) {
    return 'Aufnahme fehlgeschlagen: $error';
  }

  @override
  String summarySheetFailedVoice(String error) {
    return 'Spracheingabe fehlgeschlagen: $error';
  }

  @override
  String get summarySheetNoApiKey =>
      'Kein API-Schlüssel konfiguriert. Öffne zuerst die Einstellungen.';

  @override
  String get summarySheetCopied => 'In die Zwischenablage kopiert';

  @override
  String get summarySheetFactCheck => 'Faktencheck';

  @override
  String get summarySheetAiSummary => 'KI-Zusammenfassung';

  @override
  String get closeButton => 'Schließen';

  @override
  String get summarySheetCopy => 'Kopieren';

  @override
  String get summarySheetReadAloud => 'Vorlesen';

  @override
  String get summarySheetPause => 'Pause';

  @override
  String get summarySheetResume => 'Fortsetzen';

  @override
  String get summarySheetStop => 'Stopp';

  @override
  String get summarySheetLastFollowUp => 'Letzte Folgefrage...';

  @override
  String get summarySheetFollowUpHint => 'Folgefrage stellen...';

  @override
  String get recordingTitle => 'Meeting aufnehmen';

  @override
  String get stopButton => 'Stopp';

  @override
  String get startButton => 'Start';

  @override
  String get recordingMicPermission =>
      'Mikrofonberechtigung ist zum Aufnehmen erforderlich';

  @override
  String recordingFailedStart(String error) {
    return 'Aufnahme fehlgeschlagen: $error';
  }

  @override
  String get liveTranscriptionTitle => 'Live-Transkription';

  @override
  String get liveTranscriptionPrompt =>
      'Sprache in Echtzeit während der Aufnahme transkribieren?\n\nDies verbraucht mehr Akku, aber du siehst den Text während du sprichst.';

  @override
  String get liveTranscriptionYes => 'Ja';

  @override
  String get liveTranscriptionNo => 'Nein';

  @override
  String liveTranscriptionFailed(String error) {
    return 'Live-Transkription fehlgeschlagen: $error';
  }

  @override
  String get liveIndicator => 'LIVE';

  @override
  String get archiveTitle => 'Archivierte Meetings';

  @override
  String archiveError(String error) {
    return 'Fehler: $error';
  }

  @override
  String get archiveNoMeetings => 'Keine archivierten Meetings';

  @override
  String get archiveRestore => 'Wiederherstellen';

  @override
  String get archiveRestored => 'Meeting in Bibliothek wiederhergestellt';

  @override
  String carouselDocFallback(int index) {
    return 'Dok $index';
  }

  @override
  String get documentFallback => 'Dokument';

  @override
  String get styleConcise => 'Prägnant';

  @override
  String get styleBrief => 'Kurz';

  @override
  String get styleDetailed => 'Detailliert';

  @override
  String get styleStructured => 'Strukturiert';

  @override
  String get langSameAsInput => 'Wie Eingabe';

  @override
  String get langEnglish => 'Englisch';

  @override
  String get langGerman => 'Deutsch';

  @override
  String get langFrench => 'Französisch';

  @override
  String get langSpanish => 'Spanisch';

  @override
  String get langItalian => 'Italienisch';

  @override
  String get langPortuguese => 'Portugiesisch';

  @override
  String get langRussian => 'Russisch';

  @override
  String get langChinese => 'Chinesisch';

  @override
  String get langJapanese => 'Japanisch';

  @override
  String get langKorean => 'Koreanisch';

  @override
  String get langArabic => 'Arabisch';

  @override
  String get langHindi => 'Hindi';

  @override
  String get langDutch => 'Niederländisch';

  @override
  String get langPolish => 'Polnisch';

  @override
  String get langTurkish => 'Türkisch';

  @override
  String get onboardingWelcomeTitle => 'Alles zusammenfassen, überall';

  @override
  String get onboardingWelcomeSubtitle =>
      'KI-gestützte Zusammenfassungen aus Text, Sprache und Dokumenten';

  @override
  String get onboardingGetStarted => 'Loslegen';

  @override
  String get onboardingSkipSetup => 'Einrichtung überspringen';

  @override
  String get onboardingFeaturesTitle => 'Was du tun kannst';

  @override
  String get onboardingOnlineFeatures => 'Online-Funktionen';

  @override
  String get onboardingOnlineFeaturesDesc =>
      'Textzusammenfassung, PDF-Zusammenfassungen, Cloud-Transkription — Erfordert API-Schlüssel';

  @override
  String get onboardingOfflineFeatures => 'Offline-Funktionen';

  @override
  String get onboardingOfflineFeaturesDesc =>
      'Meeting-Aufnahme, On-Device-Transkription — Funktioniert ohne Internet nach Modell-Download';

  @override
  String get onboardingTranscriptionNote =>
      'On-Device-Transkription unterstützt mehrere Sprachen. Live-Transkription funktioniert am besten auf Englisch.';

  @override
  String get onboardingContinue => 'Weiter';

  @override
  String get onboardingApiKeyTitle => 'Deine KI verbinden';

  @override
  String get onboardingApiKeySubtitle =>
      'Füge einen API-Schlüssel hinzu, um KI-Funktionen zu nutzen. Du kannst dies überspringen und später in den Einstellungen hinzufügen.';

  @override
  String get onboardingSkipForNow => 'Jetzt überspringen';

  @override
  String get onboardingQuickStartTitle => 'Bereit!';

  @override
  String get onboardingQuickStartOnline =>
      'Du kannst jetzt Text und PDFs zusammenfassen.';

  @override
  String get onboardingQuickStartOffline =>
      'Du kannst Meetings aufnehmen und On-Device-Transkription nutzen. Füge später einen API-Schlüssel für KI-Funktionen hinzu.';

  @override
  String get onboardingGoToSettings => 'Zu den Einstellungen';

  @override
  String get backupTitle => 'Backup & Wiederherstellung';

  @override
  String get backupExportTitle => 'Backup exportieren';

  @override
  String get backupImportTitle => 'Backup wiederherstellen';

  @override
  String get backupIncludeSettings => 'Einstellungen einbeziehen';

  @override
  String get backupIncludeApiKeys => 'API-Schlüssel einbeziehen';

  @override
  String get backupIncludeApiKeysHint =>
      'Erfordert Einstellungen einzubeziehen';

  @override
  String get backupIncludeMeetings => 'Meeting-Daten einbeziehen';

  @override
  String get backupIncludeAudio => 'Audiodateien einbeziehen';

  @override
  String get backupIncludeAudioHint => 'Erhöht die Dateigröße erheblich';

  @override
  String get backupFilename => 'Dateiname';

  @override
  String get backupExportButton => 'Exportieren';

  @override
  String get backupSelectFile => 'Backupdatei auswählen';

  @override
  String get backupImportHint =>
      'Wähle eine .summsumm Backupdatei, um deine Daten wiederherzustellen. Bestehende Meetings werden übersprungen (nicht überschrieben).';

  @override
  String get backupSetPassword => 'Backup-Passwort festlegen';

  @override
  String get backupEnterPassword => 'Backup-Passwort eingeben';

  @override
  String get backupPasswordLabel => 'Passwort';

  @override
  String get backupPasswordHint => 'Mindestens 8 Zeichen';

  @override
  String get backupPasswordTooShort =>
      'Passwort muss mindestens 8 Zeichen haben';

  @override
  String get backupImportSuccess => 'Import erfolgreich';

  @override
  String backupMeetingsImported(int count) {
    return 'Meetings importiert: $count';
  }

  @override
  String backupMeetingsSkipped(int count) {
    return 'Meetings übersprungen: $count';
  }

  @override
  String backupSettingsRestored(String value) {
    return 'Einstellungen wiederhergestellt: $value';
  }

  @override
  String backupApiKeysRestored(String value) {
    return 'API-Schlüssel wiederhergestellt: $value';
  }

  @override
  String get backupYes => 'Ja';

  @override
  String get backupNo => 'Nein';

  @override
  String backupExportFailed(String error) {
    return 'Export fehlgeschlagen: $error';
  }

  @override
  String backupImportFailed(String error) {
    return 'Import fehlgeschlagen: $error';
  }

  @override
  String backupImportedMeetings(int imported, int skipped) {
    return '$imported Meetings importiert, $skipped Duplikate übersprungen.';
  }

  @override
  String get settingsAiModelsSection => 'KI & Modelle';

  @override
  String get settingsTranscriptionSection => 'Transkription';

  @override
  String get settingsOutputSection => 'Ausgabe';

  @override
  String get settingsAppSection => 'App';

  @override
  String get settingsAiModelsRow => 'KI & Modelle';

  @override
  String get settingsApiConnectionRow => 'API-Verbindung';

  @override
  String get settingsTranscriptionRow => 'Transkription';

  @override
  String get settingsSummaryLanguageRow => 'Zusammenfassung & Sprache';

  @override
  String get settingsTtsRow => 'Text-to-Speech';

  @override
  String get settingsAppLanguageRow => 'App-Sprache';

  @override
  String get settingsBackupRestoreRow => 'Backup & Wiederherstellung';

  @override
  String get settingsConfigured => 'Konfiguriert';

  @override
  String get settingsNotConfigured => 'Nicht konfiguriert';

  @override
  String get settingsOnDevice => 'On-Device';

  @override
  String get settingsCloud => 'Cloud';

  @override
  String get backupSettingsSection => 'Backup & Wiederherstellung';

  @override
  String get backupSettingsSubtitle => 'Daten exportieren oder importieren';

  @override
  String get settingsAboutSection => 'Über';

  @override
  String get settingsAboutRow => 'Über';

  @override
  String get aboutTitle => 'Über';

  @override
  String get aboutVersion => 'Version';

  @override
  String get aboutGitHub => 'GitHub';

  @override
  String get aboutGitHubSubtitle => 'Quellcode anzeigen';

  @override
  String get aboutDonate => 'Entwicklung unterstützen';

  @override
  String get aboutDonateSubtitle => 'Kauf mir einen Kaffee auf Ko-fi';

  @override
  String get aboutSponsor => 'GitHub Sponsors';

  @override
  String get aboutSponsorSubtitle => 'Auf GitHub sponsoren';

  @override
  String get backupShare => 'Backupdatei teilen';

  @override
  String get backupSaveToDevice => 'Auf Gerät speichern';

  @override
  String get backupSavedToDownloads => 'Backup in Downloads gespeichert';

  @override
  String get backupSaveFailed => 'Backup konnte nicht gespeichert werden';

  @override
  String get backupModeLabel => 'Wie möchtest du exportieren?';

  @override
  String get backupModeShare => 'Teilen';

  @override
  String get backupModeSave => 'In Downloads speichern';

  @override
  String get promptEditorTitle => 'Zusammenfassungs-Prompts';

  @override
  String get defaultPromptSection => 'Standard-Prompt';

  @override
  String get customPromptsSection => 'Benutzerdefinierte Prompts';

  @override
  String get summaryStyleLabel => 'Zusammenfassungsstil';

  @override
  String get promptTextLabel => 'Prompt-Text';

  @override
  String get resetToDefault => 'Auf Standard zurücksetzen';

  @override
  String get addPrompt => 'Prompt hinzufügen';

  @override
  String get noCustomPrompts =>
      'Noch keine benutzerdefinierten Prompts. Tippe auf +, um einen zu erstellen.';

  @override
  String get newPromptTitle => 'Neuer benutzerdefinierter Prompt';

  @override
  String get editPromptTitle => 'Benutzerdefinierten Prompt bearbeiten';

  @override
  String get promptNameLabel => 'Name';

  @override
  String get promptNameRequired => 'Bitte gib einen Namen ein';

  @override
  String get promptTextRequired => 'Bitte gib einen Prompt-Text ein';

  @override
  String get create => 'Erstellen';

  @override
  String get save => 'Speichern';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get delete => 'Löschen';

  @override
  String get deletePromptTitle => 'Prompt löschen';

  @override
  String get deletePromptMessage =>
      'Möchtest du diesen benutzerdefinierten Prompt wirklich löschen?';

  @override
  String get settingsSummaryRow => 'Zusammenfassung';

  @override
  String get settingsPromptsRow => 'Prompts';

  @override
  String get askLibraryTitle => 'Bibliothek fragen';

  @override
  String get askLibrarySubtitle =>
      'Durchsuche indexierte Transkripte und Dokumente im Chat';

  @override
  String get localLibraryChatTitle => 'Lokaler Bibliothekschat';

  @override
  String get localLibraryChatSubtitleEnabled =>
      'Indexierung für Bibliothek fragen ist aktiviert';

  @override
  String get localLibraryChatSubtitleDisabled =>
      'Indexierung für Bibliothek fragen ist deaktiviert';

  @override
  String get localAiTitle => 'Lokale KI';

  @override
  String get localAiSubtitleEnabled => 'Lokales Modell Gemma 4 E2B';

  @override
  String get localAiSubtitleDisabled => 'Deaktiviert — Cloud-KI';

  @override
  String get edited => 'bearbeitet';

  @override
  String get custom => 'benutzerdefiniert';

  @override
  String get backupNotificationPermission =>
      'Benachrichtigungsberechtigung für Backup erforderlich';

  @override
  String get backupRunning => 'Backup läuft...';

  @override
  String get backupDismiss => 'Schließen';

  @override
  String get exportSummaryPdf => 'Zusammenfassung als PDF exportieren';

  @override
  String get exportTranscriptPdf => 'Transkript als PDF exportieren';

  @override
  String get notificationPermission =>
      'Benachrichtigungsberechtigung erforderlich';

  @override
  String get meetingDetailAudioMissing => 'Audiodatei fehlt';

  @override
  String get askLibraryStaleBanner =>
      'Bibliothek geändert. Antworten könnten aktuelle Änderungen vermissen.';

  @override
  String askLibraryUnreadable(String titles) {
    return 'Nicht lesbar und daher nicht durchsuchbar: $titles';
  }

  @override
  String get askLibraryStaleBannerError =>
      'Bibliotheksaktualisierung fehlgeschlagen. Antworten könnten aktuelle Änderungen vermissen.';

  @override
  String get askLibraryUpdateIndexButton => 'Index aktualisieren';

  @override
  String get settingsAiSection => 'KI';

  @override
  String get settingsAiProviderRow => 'Anbieter & Modell';

  @override
  String get settingsRecordingSection => 'Aufnahme';

  @override
  String get settingsSummaryGroup => 'Zusammenfassung';

  @override
  String get settingsLibrarySection => 'Bibliothek & Dokumente';

  @override
  String get localAiHint =>
      'Privat und offline nutzbar, sieht aber nur kurze Ausschnitte (4096 Token). Lange Chats oder große Dokumente werden schwächer beantwortet als mit Cloud-KI.';

  @override
  String localAiDownloading(String percent) {
    return 'Modell wird geladen… $percent %';
  }

  @override
  String get localAiDownloadTitle => 'Lokales KI-Modell laden';

  @override
  String get localAiDownloadMessage =>
      'Die lokale KI braucht das Modell Gemma 4 E2B (ca. 2,6 GB). WLAN wird empfohlen.';

  @override
  String get download => 'Herunterladen';

  @override
  String downloadFailed(String error) {
    return 'Download fehlgeschlagen: $error';
  }

  @override
  String get transcriptionModelHeader => 'Modell';

  @override
  String get transcriptionCloudSubtitle =>
      'Braucht Internet und einen API-Schlüssel';

  @override
  String get transcriptionTinyAsrSubtitle =>
      'Auf dem Gerät: schnell, auch live. Ca. 30–40 MB je Sprachpaket';

  @override
  String get transcriptionWhisperSubtitle =>
      'Auf dem Gerät: ein Modell für viele Sprachen';

  @override
  String get liveTranscriptionSetting => 'Live-Transkription';

  @override
  String get liveTranscriptionSettingSubtitle =>
      'Text schon während der Aufnahme anzeigen';

  @override
  String get speakerDiarization => 'Sprechererkennung';

  @override
  String get speakerDiarizationSubtitle =>
      'Verschiedene Sprecher unterscheiden';

  @override
  String get myLanguages => 'Meine Sprachen';

  @override
  String get addLanguage => 'Sprache hinzufügen';

  @override
  String get searchLanguages => 'Sprachen suchen';

  @override
  String get languageAutoHint =>
      'Die Sprache wird automatisch erkannt, eine pro Aufnahme.';

  @override
  String get languageSingleHint =>
      'Eine Sprache pro Aufnahme. Mit weiteren wird sie automatisch erkannt.';

  @override
  String get languageDownloaded => 'Heruntergeladen';

  @override
  String languageNotDownloaded(String size) {
    return 'Nicht heruntergeladen ($size MB)';
  }

  @override
  String get languageNoDownload => 'Bereits heruntergeladen';

  @override
  String languageDownloadSize(String size) {
    return '$size MB';
  }

  @override
  String downloadingPercent(String percent) {
    return 'Wird geladen… $percent %';
  }

  @override
  String get detectionModelMissing =>
      'Spracherkennung ist nicht heruntergeladen';

  @override
  String removeLanguageTitle(String language) {
    return '$language entfernen?';
  }

  @override
  String get removeLanguageMessage =>
      'Dateien, die keine andere Sprache braucht, werden gelöscht.';

  @override
  String get whisperModels => 'Whisper-Modelle';

  @override
  String get whisperModelsHint => 'Lade ein Modell, um Whisper zu nutzen';

  @override
  String get whisperDownloadTitle => 'Modell herunterladen';

  @override
  String whisperDownloadMessage(String size, String model) {
    return 'Modell $model ($size) herunterladen? Das kann viel mobiles Datenvolumen verbrauchen.';
  }

  @override
  String whisperDownloading(String percent, String model) {
    return 'Modell $model wird geladen… $percent %';
  }

  @override
  String whisperExtracting(String model) {
    return 'Modell $model wird entpackt…';
  }

  @override
  String get whisperAllDownloaded => 'Alle Modelle heruntergeladen';

  @override
  String get whisperDownloadingExtra => 'Zusätzliche Modelle werden geladen…';

  @override
  String get whisperDeleteTitle => 'Modell löschen';

  @override
  String whisperDeleteMessage(String model) {
    return 'Modell $model löschen?';
  }

  @override
  String get whisperSelected => 'Ausgewählt';

  @override
  String get whisperLoadError => 'Modellinfo konnte nicht geladen werden';

  @override
  String get liveEnglishOnlyTitle => 'Nur englisches Modell';

  @override
  String get liveEnglishOnlyMessage =>
      'Die Live-Transkription mit Whisper nutzt ein englisches Modell, Deutsch wird daher schlecht erkannt. Nutze für Deutsch TinyASR oder die Cloud.';
}

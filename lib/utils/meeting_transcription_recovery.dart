import 'package:summsumm/models/meeting.dart';

/// With [appRestarted] nothing can be running any more, whatever was saved.
Meeting recoverStaleTranscription(Meeting meeting, {bool appRestarted = false}) {
  if (meeting.status != MeetingStatus.transcribing) return meeting;

  final status = meeting.transcriptionStatus?.trim();
  if (!appRestarted && status != null && status.isNotEmpty) return meeting;

  return meeting.copyWith(
    status: MeetingStatus.failed,
    lastError: 'Transcription was interrupted. Please retry.',
    clearTranscriptionStatus: true,
    clearTranscriptionProgress: true,
  );
}

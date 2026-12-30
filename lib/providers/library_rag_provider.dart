import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/library_rag.dart';
import '../models/meeting.dart';
import '../providers/meeting_library_provider.dart';
import '../providers/settings_provider.dart';
import '../services/library_rag_metadata_store.dart';
import '../services/library_rag_repository.dart';
import '../services/library_rag_service.dart';

final libraryRagServiceProvider = Provider<LibraryRagService>((ref) {
  return LibraryRagService();
});

final libraryRagMetadataStoreProvider = Provider<LibraryRagMetadataStore>((
  ref,
) {
  return LibraryRagMetadataStore();
});

final libraryRagRepositoryProvider = Provider<LibraryRagRepository>((ref) {
  return LibraryRagRepository(
    ragService: ref.watch(libraryRagServiceProvider),
    metadataStore: ref.watch(libraryRagMetadataStoreProvider),
  );
});

class LibraryRagSetupState {
  final LibraryRagReadiness readiness;
  final LibraryIndexEstimate? estimate;
  final LibraryIndexProgress? progress;
  final String? error;

  /// Documents that were skipped because their text could not be extracted.
  final List<String> unreadableTitles;

  const LibraryRagSetupState({
    this.readiness = LibraryRagReadiness.disabled,
    this.estimate,
    this.progress,
    this.error,
    this.unreadableTitles = const [],
  });

  LibraryRagSetupState copyWith({
    LibraryRagReadiness? readiness,
    LibraryIndexEstimate? estimate,
    LibraryIndexProgress? progress,
    String? error,
    List<String>? unreadableTitles,
    bool clearError = false,
  }) {
    return LibraryRagSetupState(
      readiness: readiness ?? this.readiness,
      estimate: estimate ?? this.estimate,
      progress: progress ?? this.progress,
      error: clearError ? null : error ?? this.error,
      unreadableTitles: unreadableTitles ?? this.unreadableTitles,
    );
  }
}

class LibraryRagSetupNotifier extends Notifier<LibraryRagSetupState> {
  @override
  LibraryRagSetupState build() {
    final enabled = ref.watch(settingsProvider).localLibraryChatEnabled;
    if (!enabled) return const LibraryRagSetupState();

    ref.listen(meetingLibraryProvider, (previous, next) {
      if (previous == null || next.isLoading || next.hasError) return;
      unawaited(refreshReadiness());
    });

    return const LibraryRagSetupState(
      readiness: LibraryRagReadiness.enabledNotIndexed,
    );
  }

  Future<void> loadEstimate() async {
    try {
      final library = await _currentLibrary();
      final estimate = await ref
          .read(libraryRagRepositoryProvider)
          .estimate(library);
      state = state.copyWith(
        estimate: estimate,
        unreadableTitles: estimate.unreadableTitles,
        clearError: true,
      );
    } catch (e, st) {
      debugPrint('loadEstimate failed: $e\n$st');
      state = state.copyWith(
        readiness: LibraryRagReadiness.failed,
        error: e.toString(),
      );
    }
  }

  Future<void> enableAndEstimate() async {
    await ref.read(settingsProvider.notifier).setLocalLibraryChatEnabled(true);
    state = state.copyWith(
      readiness: LibraryRagReadiness.enabledNotIndexed,
      clearError: true,
    );
    await loadEstimate();
  }

  Future<void> indexLibrary() async {
    await _performSync(preserveStaleOnError: false);
  }

  Future<void> refreshReadiness() async {
    if (state.readiness == LibraryRagReadiness.indexing) return;

    final enabled = ref.read(settingsProvider).localLibraryChatEnabled;
    if (!enabled) {
      state = const LibraryRagSetupState();
      return;
    }
    try {
      final library = await _currentLibrary();
      final inspection = await ref
          .read(libraryRagRepositoryProvider)
          .inspectIndex(library);
      // A sync started meanwhile determines the readiness itself.
      if (state.readiness == LibraryRagReadiness.indexing) return;
      await _applyInspection(inspection);
    } catch (e, st) {
      debugPrint('refreshReadiness failed: $e\n$st');
      state = state.copyWith(
        readiness: LibraryRagReadiness.failed,
        error: e.toString(),
      );
    }
  }

  Future<void> _applyInspection(LibraryIndexInspection inspection) async {
    state = state.copyWith(
      readiness: switch (inspection.status) {
        LibraryIndexInspectionStatus.notIndexed =>
          LibraryRagReadiness.enabledNotIndexed,
        LibraryIndexInspectionStatus.ready => LibraryRagReadiness.ready,
        LibraryIndexInspectionStatus.stale => LibraryRagReadiness.stale,
      },
      unreadableTitles: inspection.unreadableTitles,
      clearError: true,
    );
    if (inspection.status == LibraryIndexInspectionStatus.notIndexed) {
      await loadEstimate();
    }
  }

  Future<void> updateIndex() async {
    await _performSync(preserveStaleOnError: true);
  }

  Future<void> _performSync({required bool preserveStaleOnError}) async {
    if (state.readiness == LibraryRagReadiness.indexing) return;
    final previousReadiness = state.readiness;
    state = state.copyWith(
      readiness: LibraryRagReadiness.indexing,
      clearError: true,
    );
    try {
      final library = await _currentLibrary();
      final repository = ref.read(libraryRagRepositoryProvider);
      var failedItems = 0;
      await repository.syncLibrary(
        library,
        onProgress: (progress) {
          failedItems = progress.failedItems;
          state = state.copyWith(progress: progress);
        },
      );
      await _applyInspection(
        await repository.inspectIndex(await _currentLibrary()),
      );
      if (failedItems > 0) {
        state = state.copyWith(
          error: '$failedItems items could not be updated. Please try again.',
        );
      }
    } catch (e, st) {
      debugPrint('updateIndex failed: $e\n$st');
      state = state.copyWith(
        readiness:
            preserveStaleOnError &&
                previousReadiness == LibraryRagReadiness.stale
            ? LibraryRagReadiness.stale
            : LibraryRagReadiness.failed,
        error: e.toString(),
      );
    }
  }

  Future<void> disable() async {
    await ref.read(settingsProvider.notifier).setLocalLibraryChatEnabled(false);
    state = const LibraryRagSetupState();
  }

  Future<List<Meeting>> _currentLibrary() async {
    final library = ref.read(meetingLibraryProvider);
    if (library.hasValue) return library.requireValue;
    return ref.read(meetingLibraryProvider.future);
  }
}

final libraryRagSetupProvider =
    NotifierProvider<LibraryRagSetupNotifier, LibraryRagSetupState>(
      LibraryRagSetupNotifier.new,
    );

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
// ignore: implementation_imports
import 'package:mobile_rag_engine/src/rust/api/document_parser.dart'
    as doc_parser;

import '../models/library_rag.dart';
import '../models/meeting.dart';
import 'library_rag_metadata_store.dart';
import 'library_rag_service.dart';

typedef DocumentTextExtractor = Future<String> Function(String path);

Future<String> _defaultDocumentTextExtractor(String path) =>
    doc_parser.extractTextFromFile(filePath: path);

String libraryContentHash(String text) =>
    sha256.convert(utf8.encode(text)).toString();

class LibraryRagRepository {
  final LibraryRagService _ragService;
  final LibraryRagMetadataStore _metadataStore;
  final DocumentTextExtractor _documentTextExtractor;

  LibraryRagRepository({
    required LibraryRagService ragService,
    required LibraryRagMetadataStore metadataStore,
    DocumentTextExtractor? documentTextExtractor,
  })  : _ragService = ragService,
        _metadataStore = metadataStore,
        _documentTextExtractor =
            documentTextExtractor ?? _defaultDocumentTextExtractor;

  Future<LibraryIndexEstimate> estimate(List<Meeting> meetings) async {
    final library = await _readLibrary(meetings);
    var meetingCount = 0;
    var documentCount = 0;
    var totalBytes = 0;

    for (final candidate in library.candidates) {
      totalBytes += utf8.encode(candidate.text).length;
      if (candidate.meeting.type == MeetingType.document) {
        documentCount++;
      } else {
        meetingCount++;
      }
    }

    return LibraryIndexEstimate(
      meetingCount: meetingCount,
      documentCount: documentCount,
      totalTextBytes: totalBytes,
      estimatedChunks: (totalBytes / 500).ceil(),
      unreadableTitles: library.unreadableTitles,
    );
  }

  Future<LibraryRagMetadata> indexAll(
    List<Meeting> meetings, {
    void Function(LibraryIndexProgress progress)? onProgress,
  }) async {
    final eligible = <_IndexCandidate>[];
    for (var i = 0; i < meetings.length; i++) {
      final meeting = meetings[i];
      onProgress?.call(
        LibraryIndexProgress(
          indexedItems: i,
          totalItems: meetings.length,
          failedItems: 0,
          currentTitle: meeting.title,
        ),
      );
      final text = await textFor(meeting);
      if (text.trim().isEmpty) continue;
      eligible.add(_IndexCandidate(meeting: meeting, text: text));
    }

    final indexed = <IndexedLibrarySource>[];
    var failed = 0;
    for (var i = 0; i < eligible.length; i++) {
      final candidate = eligible[i];
      onProgress?.call(
        LibraryIndexProgress(
          indexedItems: i,
          totalItems: eligible.length,
          failedItems: failed,
          currentTitle: candidate.meeting.title,
        ),
      );

      try {
        final ragSourceId = await _ragService.addSource(
          text: candidate.text,
          title: candidate.meeting.title,
          metadataJson: _metadataJson(candidate.meeting),
        );
        indexed.add(
          _createIndexedSource(
            meeting: candidate.meeting,
            text: candidate.text,
            ragSourceId: ragSourceId,
          ),
        );
      } catch (_) {
        failed++;
      }
    }

    final metadata = LibraryRagMetadata(sources: indexed);
    await _metadataStore.save(metadata);
    onProgress?.call(
      LibraryIndexProgress(
        indexedItems: indexed.length,
        totalItems: eligible.length,
        failedItems: failed,
      ),
    );
    return metadata;
  }

  Future<LibraryRagSearchResult> search(String query, {List<int>? sourceIds, int tokenBudget = 3000}) =>
      _ragService.search(query, sourceIds: sourceIds, tokenBudget: tokenBudget);

  Future<LibraryRagMetadata> loadMetadata() => _metadataStore.load();

  Future<LibraryIndexInspection> inspectIndex(List<Meeting> meetings) async {
    final metadata = await _metadataStore.load();
    final library = await _readLibrary(meetings);
    // Metadata alone is not proof: a source can be missing from the engine or
    // incomplete after an interrupted run.
    final engineSources = metadata.sources.isEmpty
        ? const <int, bool>{}
        : await _ragService.listSources();
    final metadataByItem = {
      for (final source in metadata.sources) source.libraryItemId: source,
    };

    var staleItems = 0;
    for (final candidate in library.candidates) {
      final source = metadataByItem[candidate.meeting.id];
      if (source == null ||
          engineSources[source.ragSourceId] != true ||
          source.contentHash != libraryContentHash(candidate.text)) {
        staleItems++;
      }
    }
    for (final source in metadata.sources) {
      if (!library.contains(source.libraryItemId)) staleItems++;
    }

    final status = metadata.sources.isEmpty
        ? LibraryIndexInspectionStatus.notIndexed
        : staleItems == 0
            ? LibraryIndexInspectionStatus.ready
            : LibraryIndexInspectionStatus.stale;

    return LibraryIndexInspection(
      status: status,
      eligibleItems: library.candidates.length,
      indexedItems: metadata.sources.length,
      staleItems: staleItems,
      unreadableTitles: library.unreadableTitles,
    );
  }

  /// Brings the engine in line with [meetings]. Items that fail are counted in
  /// [LibraryIndexProgress.failedItems] and left for the next sync.
  Future<LibraryRagMetadata> syncLibrary(
    List<Meeting> meetings, {
    void Function(LibraryIndexProgress progress)? onProgress,
  }) async {
    final previous = await _metadataStore.load();
    final previousByItem = {
      for (final source in previous.sources) source.libraryItemId: source,
    };
    final library = await _readLibrary(meetings);
    final hashByItem = {
      for (final candidate in library.candidates)
        candidate.meeting.id: libraryContentHash(candidate.text),
    };
    final engineSources = await _ragService.listSources();
    var failed = 0;
    var processed = 0;

    final removed = <int>{};
    final notRemoved = <int>{};
    Future<void> remove(int id) async {
      try {
        await _ragService.removeSource(id);
        removed.add(id);
      } catch (_) {
        failed++;
        notRemoved.add(id);
      }
    }

    // The engine stores identical text once, so several items can share a
    // source. If any of them no longer matches, the source is dropped and the
    // remaining items are added again, which also renews its metadata.
    final obsolete = <int>{
      for (final source in previous.sources)
        if (!library.unreadableIds.contains(source.libraryItemId) &&
            source.contentHash != hashByItem[source.libraryItemId])
          source.ragSourceId,
      // Left behind by a run that was interrupted.
      for (final entry in engineSources.entries)
        if (!entry.value) entry.key,
    };
    // Remove everything before adding, otherwise a new item could be matched
    // to a source that is about to go.
    for (final id in obsolete) {
      if (engineSources.containsKey(id)) await remove(id);
    }

    bool isIntact(IndexedLibrarySource source) =>
        engineSources.containsKey(source.ragSourceId) &&
        !obsolete.contains(source.ragSourceId);

    final nextSources = <IndexedLibrarySource>[
      for (final source in previous.sources)
        if (!hashByItem.containsKey(source.libraryItemId) &&
            (notRemoved.contains(source.ragSourceId) || isIntact(source)))
          source,
    ];

    for (final candidate in library.candidates) {
      onProgress?.call(
        LibraryIndexProgress(
          indexedItems: processed,
          totalItems: library.candidates.length,
          failedItems: failed,
          currentTitle: candidate.meeting.title,
        ),
      );
      processed++;

      final source = previousByItem[candidate.meeting.id];
      if (source != null && notRemoved.contains(source.ragSourceId)) {
        nextSources.add(source);
        continue;
      }
      if (source != null && isIntact(source)) {
        nextSources.add(
          IndexedLibrarySource(
            libraryItemId: source.libraryItemId,
            ragSourceId: source.ragSourceId,
            sourceKind: source.sourceKind,
            contentType: source.contentType,
            title: candidate.meeting.title,
            contentHash: source.contentHash,
            contentLength: candidate.text.length,
            indexedAt: source.indexedAt,
          ),
        );
        continue;
      }

      try {
        final ragSourceId = await _ragService.addSource(
          text: candidate.text,
          title: candidate.meeting.title,
          metadataJson: _metadataJson(candidate.meeting),
        );
        nextSources.add(
          _createIndexedSource(
            meeting: candidate.meeting,
            text: candidate.text,
            ragSourceId: ragSourceId,
          ),
        );
      } catch (_) {
        failed++;
      }
    }

    // Sources nobody refers to would still show up in search results.
    final referenced = {for (final source in nextSources) source.ragSourceId};
    for (final id in engineSources.keys) {
      if (!referenced.contains(id) &&
          !removed.contains(id) &&
          !notRemoved.contains(id)) {
        await remove(id);
      }
    }

    final metadata = LibraryRagMetadata(sources: nextSources);
    await _metadataStore.save(metadata);
    onProgress?.call(
      LibraryIndexProgress(
        indexedItems: processed,
        totalItems: library.candidates.length,
        failedItems: failed,
      ),
    );
    return metadata;
  }

  Future<_LibraryContent> _readLibrary(List<Meeting> meetings) async {
    final candidates = <_IndexCandidate>[];
    final unreadable = <Meeting>[];
    for (final meeting in meetings) {
      // An engine that does not start is a general failure, not a bad file.
      if (_needsExtraction(meeting)) await _ragService.initialize();
      try {
        final text = await textFor(meeting);
        if (text.trim().isEmpty) continue;
        candidates.add(_IndexCandidate(meeting: meeting, text: text));
      } catch (e) {
        debugPrint('Could not read document ${meeting.id}: $e');
        unreadable.add(meeting);
      }
    }
    return _LibraryContent(candidates: candidates, unreadable: unreadable);
  }

  bool _needsExtraction(Meeting meeting) =>
      meeting.type == MeetingType.document &&
      (meeting.transcript ?? '').trim().isEmpty &&
      meeting.audioPath.isNotEmpty;

  /// Plain text of a library item; extracts it on device for documents
  /// without cached text.
  Future<String> textFor(Meeting meeting) async {
    if (_needsExtraction(meeting)) {
      await _ragService.initialize();
      return _documentTextExtractor(meeting.audioPath);
    }
    return meeting.transcript ?? '';
  }

  IndexedLibrarySource _createIndexedSource({
    required Meeting meeting,
    required String text,
    required int ragSourceId,
  }) {
    final sourceKind = meeting.type == MeetingType.document
        ? LibrarySourceKind.document
        : LibrarySourceKind.meeting;
    final contentType = meeting.type == MeetingType.document
        ? LibraryContentType.document
        : LibraryContentType.transcript;
    return IndexedLibrarySource(
      libraryItemId: meeting.id,
      ragSourceId: ragSourceId,
      sourceKind: sourceKind,
      contentType: contentType,
      title: meeting.title,
      contentHash: libraryContentHash(text),
      contentLength: text.length,
      indexedAt: DateTime.now().toUtc(),
    );
  }

  String _metadataJson(Meeting meeting) {
    final sourceKind = meeting.type == MeetingType.document
        ? LibrarySourceKind.document
        : LibrarySourceKind.meeting;
    final contentType = meeting.type == MeetingType.document
        ? LibraryContentType.document
        : LibraryContentType.transcript;
    return jsonEncode({
      'libraryItemId': meeting.id,
      'sourceKind': sourceKind.name,
      'contentType': contentType.name,
      'title': meeting.title,
      'createdAt': meeting.createdAt.toUtc().toIso8601String(),
    });
  }
}

class _IndexCandidate {
  final Meeting meeting;
  final String text;

  const _IndexCandidate({required this.meeting, required this.text});
}

class _LibraryContent {
  final List<_IndexCandidate> candidates;
  final List<Meeting> unreadable;

  const _LibraryContent({required this.candidates, required this.unreadable});

  Set<String> get unreadableIds => {for (final item in unreadable) item.id};

  List<String> get unreadableTitles =>
      [for (final item in unreadable) item.title];

  bool contains(String id) =>
      candidates.any((candidate) => candidate.meeting.id == id) ||
      unreadable.any((item) => item.id == id);
}

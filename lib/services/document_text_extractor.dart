import 'package:flutter/foundation.dart';
// ignore: implementation_imports
import 'package:mobile_rag_engine/src/rust/api/document_parser.dart'
    as doc_parser;
import 'package:pdfrx/pdfrx.dart';

typedef DocumentTextExtractor = Future<String> Function(String path);

/// Extracts the text of the document at [path].
///
/// The parser of the RAG engine panics on some valid PDFs (for example those
/// using DeviceN color spaces), so PDFium takes over when it fails or finds
/// nothing. The RAG engine must be initialized.
Future<String> extractDocumentText(
  String path, {
  DocumentTextExtractor primary = _extractWithRagEngine,
  DocumentTextExtractor fallback = extractTextWithPdfium,
}) async {
  try {
    final text = await primary(path);
    if (text.trim().isNotEmpty) return text;
  } catch (e) {
    debugPrint('RAG engine could not read $path, trying PDFium: $e');
  }
  return fallback(path);
}

Future<String> _extractWithRagEngine(String path) =>
    doc_parser.extractTextFromFile(filePath: path);

/// PDFium does its work in a background isolate.
Future<String> extractTextWithPdfium(String path) async {
  await pdfrxFlutterInitialize();
  final document = await PdfDocument.openFile(path);
  try {
    final pages = <String>[];
    for (final page in document.pages) {
      final text = (await page.loadText())?.fullText.trim() ?? '';
      if (text.isNotEmpty) pages.add(text);
    }
    // Three line breaks mark a paragraph for the import's normalization.
    return pages.join('\n\n\n');
  } finally {
    await document.dispose();
  }
}

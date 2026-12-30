import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart' show Pdfrx;
import 'package:summsumm/services/document_text_extractor.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('uses the RAG engine text when there is some', () async {
    final text = await extractDocumentText(
      'a.pdf',
      primary: (_) async => 'engine',
      fallback: (_) async => fail('fallback must not run'),
    );
    expect(text, 'engine');
  });

  test('falls back when the RAG engine fails or finds nothing', () async {
    expect(
      await extractDocumentText(
        'a.pdf',
        primary: (_) async => throw Exception('DeviceN'),
        fallback: (_) async => 'pdfium',
      ),
      'pdfium',
    );
    expect(
      await extractDocumentText(
        'a.pdf',
        primary: (_) async => ' \n',
        fallback: (_) async => 'pdfium',
      ),
      'pdfium',
    );
  });

  test('PDFium reads the text of all pages', () async {
    final dir = await Directory.systemTemp.createTemp('pdfium-text-test-');
    addTearDown(() => dir.delete(recursive: true));
    Pdfrx.cacheDirectoryPath = dir.path;
    // The test runner has no app bundle to load the library from.
    Pdfrx.pdfiumModulePath =
        File('build/native_assets/linux/libpdfium.so').absolute.path;
    final document = PdfDocument();
    for (final text in ['Erste Seite', 'Zweite Seite']) {
      document.pages.add().graphics.drawString(
            text,
            PdfStandardFont(PdfFontFamily.helvetica, 12),
            bounds: const Rect.fromLTWH(0, 0, 300, 50),
          );
    }
    final file = File(p.join(dir.path, 'a.pdf'));
    await file.writeAsBytes(await document.save());
    document.dispose();

    final text = await extractTextWithPdfium(file.path);

    expect(text, contains('Erste Seite'));
    expect(text, contains('Zweite Seite'));
  }, skip: !Platform.isLinux);
}

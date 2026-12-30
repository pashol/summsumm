import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summsumm/widgets/pdf_scroll_handle.dart';

void main() {
  testWidgets('shows the page only while it is held', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: 36,
            height: 72,
            child: PdfScrollHandle(pageNumber: 73, pageCount: 406),
          ),
        ),
      ),
    );
    double opacity() =>
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

    expect(find.text('73 / 406'), findsOneWidget);
    expect(opacity(), 0);

    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(PdfScrollHandle)));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    final label = tester.getRect(find.text('73 / 406'));
    expect(label.right, lessThan(tester.getRect(find.byType(PdfScrollHandle)).left));
    expect(label.height, lessThan(40), reason: 'one line');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(opacity(), 0);
  });
}

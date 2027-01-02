import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _text = 'Hi Tara! There’s a place for you on the Sunday run.';

void main() {
  Future<void> pump(
    WidgetTester tester,
    CatchMessagePreview preview, {
    double scale = 1,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(width: 350, child: preview),
          ),
        ),
      ),
    ),
  );

  testWidgets('says who and how, then the message in a box of its own, then '
      'its buttons', (tester) async {
    var sent = 0;
    await pump(
      tester,
      CatchMessagePreview(
        title: 'Tara gets this on WhatsApp',
        note: 'You press Send in WhatsApp.',
        text: _text,
        actions: [
          CatchButton(label: 'Open WhatsApp', onPressed: () => sent++),
          CatchButton(label: 'Copy', onPressed: () {}),
        ],
      ),
    );

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(
      top('Tara gets this on WhatsApp'),
      lessThan(top('You press Send in WhatsApp.')),
    );
    expect(top('You press Send in WhatsApp.'), lessThan(top(_text)));
    expect(top(_text), lessThan(top('Open WhatsApp')));
    expect(
      find.ancestor(of: find.text(_text), matching: find.byType(CatchSurface)),
      findsNWidgets(2),
    );
    await tester.tap(find.text('Open WhatsApp'));
    expect(sent, 1);
  });

  testWidgets('says why it failed between the message and its buttons', (
    tester,
  ) async {
    const error = 'WhatsApp did not open. Copy the message instead.';
    await pump(
      tester,
      CatchMessagePreview(
        title: 'Tara gets this on WhatsApp',
        text: _text,
        error: error,
        actions: [CatchButton(label: 'Copy', onPressed: () {})],
      ),
    );

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top(_text), lessThan(top(error)));
    expect(top(error), lessThan(top('Copy')));
    final notice = tester.widget<CatchNotice>(find.byType(CatchNotice));
    expect(notice.notice.tone, CatchNoticeTone.danger);
  });

  testWidgets('shows the whole message at double text size', (tester) async {
    await pump(
      tester,
      const CatchMessagePreview(title: 'Everyone gets this', text: _text),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(find.text(_text)).maxLines, isNull);
    expect(find.byType(CatchButton), findsNothing);
  });
}

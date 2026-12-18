import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_linked_text.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  home: CatchRoot(
    theme: CatchThemeMode.day,
    child: Center(child: child),
  ),
);

List<TextSpan> _spans(WidgetTester tester) {
  final rich = tester.widget<RichText>(
    find.descendant(
      of: find.byType(CatchLinkedText),
      matching: find.byType(RichText),
    ),
  );
  final root = rich.text as TextSpan;
  return (root.children! as List)
      .cast<TextSpan>()
      .single
      .children!
      .cast<TextSpan>();
}

void main() {
  group('CatchTextSegment.fill', () {
    const terms = CatchTextSegment.link('Terms', onTap: null);
    const privacy = CatchTextSegment('Privacy policy');

    test('splits a template around its marks in reading order', () {
      final segments = CatchTextSegment.fill(
        'By continuing you agree to the \u{E000} and \u{E001}.',
        {'\u{E000}': terms, '\u{E001}': privacy},
      );
      expect(segments.map((segment) => segment.text), [
        'By continuing you agree to the ',
        'Terms',
        ' and ',
        'Privacy policy',
        '.',
      ]);
      expect(segments[1], same(terms));
    });

    test('keeps a translation that moves the marks', () {
      final segments = CatchTextSegment.fill('\u{E001} y \u{E000}', {
        '\u{E000}': terms,
        '\u{E001}': privacy,
      });
      expect(segments.map((segment) => segment.text), [
        'Privacy policy',
        ' y ',
        'Terms',
      ]);
    });

    test('returns the template whole when it has no marks', () {
      final segments = CatchTextSegment.fill('No links here', {
        '\u{E000}': terms,
      });
      expect(segments.single.text, 'No links here');
      expect(segments.single.onTap, isNull);
    });
  });

  testWidgets('links read a step darker, underlined, and open on tap', (
    tester,
  ) async {
    final opened = <String>[];
    await tester.pumpWidget(
      _host(
        CatchLinkedText(
          segments: [
            const CatchTextSegment('Read the '),
            CatchTextSegment.link('Terms', onTap: () => opened.add('terms')),
            const CatchTextSegment(' and the '),
            const CatchTextSegment.link('Privacy policy', onTap: null),
          ],
        ),
      ),
    );

    final t = CatchTokens.of(tester.element(find.byType(CatchLinkedText)));
    final spans = _spans(tester);
    expect(spans.map((span) => span.text), [
      'Read the ',
      'Terms',
      ' and the ',
      'Privacy policy',
    ]);
    final link = spans[1];
    expect(link.style!.color, t.ink2);
    expect(link.style!.decoration, TextDecoration.underline);
    expect(link.style!.decorationColor, t.ink3);
    // A link without an address draws as plain text.
    expect(spans[3].style, isNull);
    expect(spans[3].recognizer, isNull);

    (link.recognizer! as TapGestureRecognizer).onTap!();
    expect(opened, ['terms']);
  });

  testWidgets('the line is quiet ink', (tester) async {
    await tester.pumpWidget(
      _host(const CatchLinkedText(segments: [CatchTextSegment('Plain')])),
    );

    final t = CatchTokens.of(tester.element(find.byType(CatchLinkedText)));
    final rich = tester.widget<RichText>(
      find.descendant(
        of: find.byType(CatchLinkedText),
        matching: find.byType(RichText),
      ),
    );
    expect(rich.text.style!.color, t.ink3);
    expect(find.text('Plain', findRichText: true), findsOneWidget);
  });
}

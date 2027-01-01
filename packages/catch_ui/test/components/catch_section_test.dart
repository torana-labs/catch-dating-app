import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/patterns/catch_row_viewport.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The one section shape: it starts where its page or tile puts it and adds
/// no margin of its own, whatever its rows are.
void main() {
  const width = 390.0;
  // The page's margin, then the box's.
  const textEdge = CatchSpacing.screenPx + CatchSpacing.s4;
  Future<void> pump(WidgetTester tester, Widget child, {double scale = 1}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: Scaffold(
            body: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: CatchRowViewport(
                    child: SingleChildScrollView(
                      child: CatchPageBody.screen(pt: 0, pb: 0, child: child),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  CatchField read(String title, {IconData? icon}) =>
      CatchField.read(copy: _copy, title: title, body: 'Value', icon: icon);
  CatchIndexRow row(String title, {VoidCallback? onTap}) =>
      CatchIndexRow(title: title, onTap: onTap, end: const CatchRowEnd.none());
  double left(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dx;

  testWidgets('a notice stands off the line above and has none to its row', (
    tester,
  ) async {
    await pump(
      tester,
      CatchSection(
        children: [
          row('Asha'),
          CatchNotice.inline(body: 'Not sent.', tone: CatchNoticeTone.danger),
          row('Kabir'),
        ],
      ),
    );
    final line = tester.getRect(find.byType(CatchDivider));
    final notice = tester.getRect(find.byType(CatchNotice));
    expect(notice.top - line.bottom, CatchSpacing.s3);
    expect(
      tester.getTopLeft(find.text('Kabir')).dy,
      greaterThan(notice.bottom),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('title, fields and rows all start on one edge in their boxes', (
    tester,
  ) async {
    await pump(
      tester,
      CatchSectionList(
        emptyStateOmitted: true,
        children: [
          CatchSection(title: 'Fields', children: [read('Name'), read('City')]),
          CatchSection(title: 'Rows', children: [row('Asha'), row('Kabir')]),
        ],
      ),
    );
    for (final text in ['Fields', 'Name', 'City', 'Rows', 'Asha', 'Kabir']) {
      expect(left(tester, text), textEdge, reason: text);
    }
    for (final line in find.byType(CatchDivider).evaluate()) {
      final box = line.renderObject! as RenderBox;
      expect(box.localToGlobal(Offset.zero).dx, textEdge);
      expect(box.size.width, width - textEdge * 2);
    }
    expect(find.byType(CatchSurface), findsNWidgets(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a pressed field reaches both sides of its box', (tester) async {
    var taps = 0;
    await pump(
      tester,
      CatchSection(
        children: [
          CatchField.nav(copy: _copy, title: 'Delivery', onTap: () => taps++),
        ],
      ),
    );
    final overlay = find.byKey(CatchField.pressOverlayKey);
    expect(tester.getRect(overlay).left, CatchSpacing.screenPx);
    expect(tester.getRect(overlay).right, width - CatchSpacing.screenPx);
    await tester.tap(find.text('Delivery'));
    expect(taps, 1);
  });

  testWidgets('a line sits between rows, not beside boxes or paragraphs', (
    tester,
  ) async {
    await pump(
      tester,
      CatchSection(
        children: [
          const CatchText('Check your name before saving.'),
          read('Name'),
          read('City'),
          const CatchField.input(copy: _copy, title: 'Guest'),
          const CatchField.input(copy: _copy, title: 'Household'),
        ],
      ),
    );
    expect(find.byType(CatchDivider), findsOneWidget);
    final line = tester.getCenter(find.byType(CatchDivider)).dy;
    expect(line, greaterThan(tester.getCenter(find.text('Name')).dy));
    expect(line, lessThan(tester.getCenter(find.text('City')).dy));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a tile holds one repeated form and its fields fill it', (
    tester,
  ) async {
    await pump(
      tester,
      CatchSurface(
        child: CatchSection(title: 'Guest 1', children: [read('Name')]),
      ),
    );
    final tile = tester.getRect(find.byType(CatchSurface));
    expect(tile.left, CatchSpacing.screenPx);
    expect(tile.right, width - CatchSpacing.screenPx);
    expect(left(tester, 'Name'), left(tester, 'Guest 1'));
    expect(left(tester, 'Name'), greaterThan(tile.left));
  });

  testWidgets('a footer follows the rows on the same edge', (tester) async {
    await pump(
      tester,
      CatchSection(
        footer: const CatchText('Hosts can change these.'),
        children: [read('Ages')],
      ),
    );
    expect(left(tester, 'Hosts can change these.'), textEdge);
    expect(
      tester.getTopLeft(find.text('Hosts can change these.')).dy,
      greaterThan(tester.getBottomLeft(find.text('Value')).dy),
    );
  });

  testWidgets('a long title wraps in full at twice the text size', (
    tester,
  ) async {
    const title = 'Available ways to message this person';
    await pump(
      tester,
      CatchSection(title: title, children: [read('Riya')]),
      scale: 2,
    );
    final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(
      tester.getRect(find.text(title)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(CatchField)).top),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a copy button beside a value is a separate target', (
    tester,
  ) async {
    var copied = 0;
    await pump(
      tester,
      CatchSection(
        children: [
          CatchField.read(
            copy: _copy,
            title: 'Reference',
            body: 'pay_123',
            secondaryAction: CatchFieldSecondaryAction.command(
              label: 'Copy',
              icon: CatchIcons.copy,
              onActivate: () => copied++,
            ),
          ),
        ],
      ),
    );
    await tester.tap(find.text('pay_123'));
    expect(copied, 0);
    await tester.tap(find.byIcon(CatchIcons.copy));
    expect(copied, 1);
  });
}

String _label(String value) => value;

String _nullableLabel(String? value) => value ?? '';
String _length(String label, int length) => '$label $length';
const _copy = CatchFieldCopy(
  label: CatchFieldLabelTextCopy(
    optionalLabel: 'Optional',
    optionalSuffix: ' Optional',
    optionalSemantics: _label,
  ),
  validation: CatchFormValidationCopy(
    requiredMessage: _label,
    minLengthMessage: _length,
    maxLengthMessage: _length,
    patternMessage: _label,
  ),
  cancelLabel: 'Cancel',
  doneLabel: 'Done',
  savingLabel: 'Saving',
  savingSemanticLabel: 'Saving',
  savedSemanticLabel: 'Saved',
  emptyValueText: _label,
  selectPlaceholder: _nullableLabel,
  clearTooltip: _nullableLabel,
);

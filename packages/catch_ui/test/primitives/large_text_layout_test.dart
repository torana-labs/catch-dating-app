import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../goldens/support/catch_test_fonts.dart';
import '../support/pump_helpers.dart';

/// Pumps [child] on a phone whose text is [scale] times its usual size.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double scale = 2,
  double width = 360,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 800),
        textScaler: TextScaler.linear(scale),
      ),
      child: Material(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  ),
);

/// Whether [text] has less room than its longest word.
bool _cutsAWord(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(text), matching: find.byType(RichText)),
  );
  return paragraph.size.width + 0.5 <
      paragraph.getMinIntrinsicWidth(double.infinity);
}

void main() {
  setUpAll(loadCatchTestFonts);

  const words = ['Households', 'Checked in', 'Waitlist'];
  final children = [for (final word in words) CatchText(word)];
  final equalRow = CatchStack(
    direction: CatchStackDirection.row,
    equal: true,
    children: children,
  );

  testWidgets('an equal row is a row, and at large text a column', (
    tester,
  ) async {
    await _pump(tester, equalRow, scale: 1);
    final top = tester.getTopLeft(find.text(words.first)).dy;
    expect(tester.getTopLeft(find.text(words.last)).dy, top);

    await _pump(tester, equalRow);
    expect(tester.getTopLeft(find.text(words.last)).dy, greaterThan(top));
    for (final word in words) {
      expect(_cutsAWord(tester, word), isFalse, reason: word);
    }
  });

  testWidgets('one line of a grid stays a row at large text', (tester) async {
    await _pump(tester, CatchStack.gridLine(children: children));
    expect(
      tester.getTopLeft(find.text(words.first)).dy,
      tester.getTopLeft(find.text(words.last)).dy,
    );
  });

  testWidgets('four figures too narrow for one line become two of two', (
    tester,
  ) async {
    const figures = ['Households', 'Vendors', 'People', 'Trips'];
    final row = CatchStack(
      direction: CatchStackDirection.row,
      equal: true,
      minShare: 96,
      children: [for (final figure in figures) CatchText(figure)],
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;

    await _pump(tester, row, scale: 1);
    expect(top('Households'), top('Vendors'));
    expect(top('People'), top('Trips'));
    expect(top('People'), greaterThan(top('Vendors')));

    await _pump(tester, row, scale: 1, width: 700);
    expect(top('Households'), top('Trips'));
  });

  testWidgets('a badge drops under a name it would cut', (tester) async {
    const name = 'Extraordinarily Longname';
    final person = Builder(
      builder: (context) => const CatchField.read(
        content: CatchPersonLayout(
          name: name,
          badges: [
            CatchRowBadge(label: 'Expired', tone: CatchBadgeTone.warning),
          ],
        ),
      ),
    );
    await _pump(tester, person, scale: 1, width: 260);
    expect(_cutsAWord(tester, name), isFalse);
    expect(
      tester.getTopLeft(find.text('Expired')).dy,
      greaterThan(tester.getTopLeft(find.text(name)).dy + 10),
    );
  });

  testWidgets('a section note that would squeeze its title drops under it', (
    tester,
  ) async {
    final section = CatchSection(
      title: 'Languages',
      note: 'Guests can write in any of these languages',
      children: const [Text('row')],
    );
    double gap() =>
        tester
            .getTopLeft(find.text('Guests can write in any of these languages'))
            .dy -
        tester.getBottomLeft(find.text('Languages')).dy;

    await _pump(tester, section, scale: 1);
    expect(gap(), greaterThanOrEqualTo(0));
    expect(_cutsAWord(tester, 'Languages'), isFalse);

    await _pump(tester, section, scale: 1, width: 700);
    expect(gap(), lessThan(0));
  });

  testWidgets('a button beside a wide one drops under it at large text', (
    tester,
  ) async {
    Widget pair() => CatchStack(
      direction: CatchStackDirection.row,
      railWidth: CatchStackSize.fit,
      children: [
        CatchButton(label: 'Message all 12', fullWidth: true, onPressed: () {}),
        CatchButton(label: 'Download', onPressed: () {}),
      ],
    );
    await _pump(tester, pair(), scale: 1);
    expect(
      tester.getCenter(find.text('Download')).dy,
      tester.getCenter(find.text('Message all 12')).dy,
    );
    await _pump(tester, pair());
    expect(
      tester.getCenter(find.text('Download')).dy,
      greaterThan(tester.getCenter(find.text('Message all 12')).dy),
    );
    expect(_cutsAWord(tester, 'Message all 12'), isFalse);
  });

  testWidgets('text that must fit its column shrinks to its longest word', (
    tester,
  ) async {
    Widget cell({required bool fit}) =>
        CatchText('Reconciled', variant: CatchTextVariant.body, fitWords: fit);
    await _pump(tester, cell(fit: false), width: 110);
    expect(_cutsAWord(tester, 'Reconciled'), isTrue);
    await _pump(tester, cell(fit: true), width: 110);
    expect(_cutsAWord(tester, 'Reconciled'), isFalse);
  });

  testWidgets('a heading never cuts a word, and answers its natural size', (
    tester,
  ) async {
    const title = 'Mehendi';
    await _pump(
      tester,
      const IntrinsicHeight(
        child: CatchText(title, variant: CatchTextVariant.displaySm),
      ),
      width: 90,
    );
    expect(tester.takeException(), isNull);
    expect(_cutsAWord(tester, title), isFalse);
    // One word, one line: the parent gave it exactly that height.
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(title), matching: find.byType(RichText)),
    );
    expect(tester.getSize(find.text(title)).height, paragraph.size.height);
    expect(
      paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: title.length),
      ),
      hasLength(1),
    );

    // It takes its usual size back when the text does.
    await _pump(
      tester,
      const IntrinsicHeight(
        child: CatchText(title, variant: CatchTextVariant.displaySm),
      ),
      width: 90,
      scale: 1,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a square tile grows when large text needs the room', (
    tester,
  ) async {
    Widget tile() => const Align(
      alignment: Alignment.topLeft,
      heightFactor: 1,
      child: CatchSurface(
        key: ValueKey<String>('tile'),
        block: CatchSurfaceBlock.spotlight,
        color: CatchSurfaceColor.dinner,
        aspect: 1,
        child: CatchStack(
          children: [
            CatchText('Sangeet', variant: CatchTextVariant.displaySm),
            CatchText('388 photos by 14 guests'),
          ],
        ),
      ),
    );
    final size = find.byKey(const ValueKey<String>('tile'));
    await _pump(
      tester,
      Column(mainAxisSize: MainAxisSize.min, children: [tile()]),
      width: 170,
      scale: 1,
    );
    expect(tester.getSize(size), const Size(170, 170));
    await _pump(
      tester,
      Column(mainAxisSize: MainAxisSize.min, children: [tile()]),
      width: 120,
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(size).height, greaterThan(120));
  });

  testWidgets('a top bar refuses a badge among its glyphs', (tester) async {
    await _pump(
      tester,
      const CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: 'A wedding in the hills',
        actions: [CatchBadge(label: '45 days to go')],
      ),
    );
    expect(tester.takeException(), isAssertionError);
  });

  testWidgets('a long value drops under its row title at large text', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchIndexRow(
        title: 'Member since',
        onTap: null,
        end: CatchRowEnd.value('December 25, 2025 (300 days)'),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.textContaining('300 days')).dy,
      greaterThan(tester.getTopLeft(find.text('Member since')).dy),
    );
  });

  testWidgets('a long section note drops under the title at large text', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSection(
        title: 'Languages',
        note: 'It answers in the language each guest writes in',
        children: const [CatchText('English')],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(_cutsAWord(tester, 'Languages'), isFalse);
  });

  testWidgets('a wide control drops under its field at large text', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchFieldRow.standard(
        body: CatchText('Participants'),
        trailing: SizedBox(key: ValueKey('control'), width: 200, height: 40),
      ),
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('control'))).dy,
      greaterThan(tester.getTopLeft(find.text('Participants')).dy),
    );
    expect(_cutsAWord(tester, 'Participants'), isFalse);
  });

  testWidgets('a centered field icon stays centered at large text', (
    tester,
  ) async {
    const icon = Key('icon');
    const body = Key('body');
    const row = CatchFieldRow.standard(
      crossAxisAlignment: CrossAxisAlignment.center,
      leading: SizedBox.square(key: icon, dimension: 16),
      body: SizedBox(key: body, height: 96),
      trailing: SizedBox.square(dimension: 24),
    );
    for (final scale in [1.0, 2.0]) {
      await _pump(tester, row, scale: scale);
      expect(
        tester.getCenter(find.byKey(icon)).dy,
        tester.getCenter(find.byKey(body)).dy,
        reason: 'at $scale',
      );
    }
  });

  testWidgets('a share card keeps its size whatever the text size', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchShareCardSheet(
        media: const Text('Card', key: ValueKey('card')),
        captureKey: GlobalKey(),
        buttonLabel: 'Share',
        footnote: 'Anyone with the link can open it.',
        onShare: (_) {},
      ),
    );
    final context = tester.element(find.byKey(const ValueKey('card')));
    expect(MediaQuery.textScalerOf(context), TextScaler.noScaling);
  });

  testWidgets('the date picker opens at large text without overflowing', (
    tester,
  ) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => CatchButton(
          label: 'Pick',
          onPressed: () => showDatePicker(
            context: context,
            initialDate: DateTime(2026, 12, 25),
            firstDate: DateTime(2026),
            lastDate: DateTime(2027, 12, 31),
          ),
        ),
      ),
    );
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.tap(find.text('Pick'));
    await pumpUi(tester);
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bar title its actions crowd out takes its own line', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchTopBar(
        title: 'Questions',
        variant: CatchTopBarVariant.tool,
        back: const CatchTopBarBack(),
        action: CatchTopBarAction(label: 'Preview', onPressed: () {}),
        button: CatchTopBarButton(label: 'Publish', onPressed: () {}),
      ),
      width: 320,
    );
    expect(tester.takeException(), isNull);
    expect(_cutsAWord(tester, 'Questions'), isFalse);
    expect(
      tester.getTopLeft(find.text('Questions')).dy,
      greaterThan(tester.getTopLeft(find.text('Publish')).dy),
    );
  });
}

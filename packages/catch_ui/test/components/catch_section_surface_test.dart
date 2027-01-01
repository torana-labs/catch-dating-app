import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  CatchRegister register = CatchRegister.quiet,
}) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Scaffold(
      body: CatchRoot(
        theme: CatchThemeMode.day,
        register: register,
        child: child,
      ),
    ),
  ),
);

CatchSection _list() => CatchSection(
  title: 'This week',
  children: [
    for (final name in ['Salt Air Social Run', 'Long Table Supper', 'Clay'])
      CatchIndexRow(
        title: name,
        onTap: () {},
        end: const CatchRowEnd.value('8 left'),
      ),
  ],
);

final _boxes = find.byType(CatchSectionSurface);

void main() {
  testWidgets('on iPhone a list is one box, with its heading over the text', (
    tester,
  ) async {
    await _pump(tester, _list());
    expect(_boxes, findsOneWidget);
    expect(
      tester.getTopLeft(find.text('This week')).dx,
      tester.getTopLeft(find.text('Clay')).dx,
    );
    expect(
      tester.getTopLeft(find.text('Clay')).dx - tester.getTopLeft(_boxes).dx,
      CatchSectionSurface.inset,
    );
    expect(find.byIcon(CatchIcons.disclosure), findsNWidgets(3));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a bar among the rows stands clear of the line, as it does of '
      'the box, and the rows stay where they were', (tester) async {
    CatchIndexRow row(String title) =>
        CatchIndexRow(title: title, onTap: null, end: const CatchRowEnd.none());
    Future<double> height(List<Widget> children) async {
      await _pump(
        tester,
        Align(
          alignment: Alignment.topCenter,
          child: CatchSection(children: children),
        ),
      );
      return tester.getSize(_boxes).height;
    }

    const bar = SizedBox(key: ValueKey<String>('bar'), height: 20);
    final rows = await height([row('Visits'), row('Searches')]);
    await height([bar, row('Visits'), row('Searches')]);
    final lines = find.byElementPredicate(
      (element) => element == find.byType(CatchDivider).evaluate().first,
    );
    final barBox = tester.getRect(find.byKey(const ValueKey<String>('bar')));
    expect(barBox.top - tester.getRect(_boxes).top, CatchSpacing.s4);
    expect(tester.getRect(lines).top - barBox.bottom, CatchSpacing.s4);
    // One more line, the bar and its room: nothing else moved.
    final line = tester.getSize(lines).height;
    expect(
      tester.getSize(_boxes).height,
      rows + 20 + CatchSpacing.s4 * 2 + line,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('what pads itself gets no more room beside the line', (
    tester,
  ) async {
    const key = ValueKey<String>('answer');
    await _pump(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: CatchSection(
          children: [
            CatchIndexRow(
              title: 'Visits',
              onTap: null,
              end: const CatchRowEnd.none(),
            ),
            const Padding(
              key: key,
              padding: EdgeInsets.symmetric(vertical: CatchSpacing.s3),
              child: SizedBox(height: 20),
            ),
          ],
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.byKey(key)).dy,
      tester.getBottomLeft(find.byType(CatchDivider)).dy,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('on Android each row is its own piece, 2 apart, with tight '
      'corners between rows and no arrows', (tester) async {
    await _pump(tester, _list());
    expect(_boxes, findsNWidgets(3));
    final boxes = tester.widgetList<CatchSectionSurface>(_boxes).toList();
    Radius top(int at) => boxes[at].corners!.topLeft;
    Radius bottom(int at) => boxes[at].corners!.bottomLeft;
    expect((top(0).x, bottom(2).x), (16, 16));
    expect((bottom(0).x, top(1).x, bottom(1).x, top(2).x), (4, 4, 4, 4));
    Rect piece(String title) =>
        tester.getRect(find.ancestor(of: find.text(title), matching: _boxes));
    expect(
      piece('Long Table Supper').top - piece('Salt Air Social Run').bottom,
      2,
    );
    expect(find.byIcon(CatchIcons.disclosure), findsNothing);
    for (final box in tester.widgetList(_boxes)) {
      final value = find.descendant(
        of: find.byWidget(box),
        matching: find.text('8 left'),
      );
      expect(
        tester.getCenter(value).dy,
        closeTo(tester.getCenter(find.byWidget(box)).dy, 1),
      );
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a switch in a list has the same title as the rows', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSection(
        title: 'Alerts',
        children: [
          CatchIndexRow(
            title: 'Row',
            onTap: () {},
            end: const CatchRowEnd.opens(),
          ),
          CatchField.toggle(
            copy: _copy,
            title: 'Switch',
            value: true,
            onChanged: (_) {},
          ),
        ],
      ),
    );
    TextStyle style(String text) =>
        tester.widget<Text>(find.textContaining(text)).style!;
    expect(style('Switch').fontSize, style('Row').fontSize);
    expect(style('Switch').fontWeight, style('Row').fontWeight);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('a section of tiles keeps their shape and adds no box', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSection(
        title: 'Last 30 days',
        dividers: CatchSectionPlacement.none,
        children: const [CatchSurface(child: SizedBox(height: 40))],
      ),
    );
    expect(_boxes, findsNothing);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('a menu inside a tile draws no second box', (tester) async {
    final menu = CatchSurface(
      child: CatchSection(
        container: CatchSectionVariant.menu,
        children: [
          CatchIndexRow(
            title: 'Payments',
            onTap: () {},
            end: const CatchRowEnd.opens(),
          ),
        ],
      ),
    );
    for (final register in CatchRegister.values) {
      await _pump(tester, menu, register: register);
      expect(_boxes, findsNothing);
    }
  });

  testWidgets('the guest app boxes a list as Host does', (tester) async {
    final counts = <int>{};
    for (final register in CatchRegister.values) {
      await _pump(tester, _list(), register: register);
      counts.add(_boxes.evaluate().length);
    }
    expect(counts.single, greaterThan(0));
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('on Android paragraphs that introduce a list share a piece', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchSection(
        title: 'Stay in touch',
        children: [
          CatchText('Pick anyone you would like to see again.'),
          CatchText('5 people, by your filters'),
          CatchIndexRow(title: 'Asha', onTap: null, end: CatchRowEnd.none()),
        ],
      ),
    );
    expect(_boxes, findsNWidgets(2));
    expect(
      find
          .ancestor(
            of: find.text('5 people, by your filters'),
            matching: _boxes,
          )
          .evaluate(),
      find
          .ancestor(
            of: find.text('Pick anyone you would like to see again.'),
            matching: _boxes,
          )
          .evaluate(),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('in the guest app Android sets a row title lighter than a title '
      'that stands alone', (tester) async {
    await _pump(
      tester,
      const Column(
        children: [
          CatchText('Guest name', variant: CatchTextVariant.titleRow),
          CatchIndexRow(title: 'Row', onTap: null, end: CatchRowEnd.none()),
        ],
      ),
      register: CatchRegister.app,
    );
    FontWeight weight(String text) =>
        tester.widget<Text>(find.text(text)).style!.fontWeight!;
    expect(weight('Guest name'), FontWeight.w600);
    expect(weight('Row'), FontWeight.w400);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a list that may take two columns keeps its lines while it has '
      'one', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      const CatchSection(
        columns: 2,
        children: [
          CatchIndexRow(title: 'Asha', onTap: null, end: CatchRowEnd.none()),
          CatchIndexRow(title: 'Kabir', onTap: null, end: CatchRowEnd.none()),
        ],
      ),
    );
    expect(find.byType(CatchDivider), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a field that opens is as tall on Android as one that does not', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSection(
        children: [
          const CatchField.read(copy: _copy, title: 'Born', body: '1998'),
          CatchField.control(
            copy: _copy,
            title: 'City',
            body: 'Mumbai',
            child: const SizedBox(height: 80),
          ),
        ],
      ),
    );
    final heights = [for (final box in _boxes.evaluate()) box.size!.height];
    expect(heights, hasLength(2));
    expect(heights.last, closeTo(heights.first, 2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}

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

String _label(String value) => value;
String _nullableLabel(String? value) => value == null ? '' : 'Select $value';
String _length(String label, int length) => '$label $length';

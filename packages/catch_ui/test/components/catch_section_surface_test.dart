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
  testWidgets('on iPhone a Host list is one box, with its heading over the '
      'text', (tester) async {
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

  testWidgets('a guest app menu keeps its box inside a tile, and a Host one '
      'draws none', (tester) async {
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
    await _pump(tester, menu, register: CatchRegister.app);
    expect(_boxes, findsOneWidget);
    await _pump(tester, menu);
    expect(_boxes, findsNothing);
  });

  testWidgets('a guest app menu adds no room around a message, and a row '
      'keeps its arrow while it cannot be pressed', (tester) async {
    await _pump(
      tester,
      const CatchSection(
        container: CatchSectionVariant.menu,
        children: [
          SizedBox(height: 40, key: ValueKey('message')),
          CatchIndexRow(
            title: 'Payments',
            onTap: null,
            end: CatchRowEnd.opens(),
          ),
        ],
      ),
      register: CatchRegister.app,
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('message'))).dy,
      tester.getTopLeft(_boxes).dy,
    );
    expect(find.byIcon(CatchIcons.disclosure), findsOneWidget);
  }, variant: TargetPlatformVariant.mobile());

  testWidgets('a guest app list stays on the page', (tester) async {
    await _pump(tester, _list(), register: CatchRegister.app);
    expect(_boxes, findsNothing);
  }, variant: TargetPlatformVariant.mobile());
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

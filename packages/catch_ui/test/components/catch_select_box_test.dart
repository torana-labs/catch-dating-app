import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _boxKey = ValueKey<String>('catch-field-input-box');
const _inputKey = ValueKey<String>('input');
const _selectKey = ValueKey<String>('select');

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';

    testWidgets('a select and a text input draw the same box in $theme', (
      tester,
    ) async {
      for (final states in [
        const <WidgetState>{},
        const {WidgetState.disabled},
      ]) {
        await tester.pumpWidget(
          _wrap(
            dark: dark,
            Column(
              children: [
                _input(states: states),
                _select(states: states, value: 'Bar'),
              ],
            ),
          ),
        );
        await pumpUi(tester);
        _expectSameBox(tester);
      }
    });

    testWidgets('a select in error matches a text input in $theme', (
      tester,
    ) async {
      final form = GlobalKey<FormState>();
      await tester.pumpWidget(
        _wrap(
          dark: dark,
          Form(
            key: form,
            child: Column(
              children: [
                _input(onValidate: (_) => 'Pick one.'),
                _select(onValidate: (_) => 'Pick one.'),
              ],
            ),
          ),
        ),
      );
      expect(form.currentState!.validate(), isFalse);
      await pumpUi(tester);

      _expectSameBox(tester);
      expect(
        _border(tester, _selectKey).color,
        (dark ? CatchTokens.dark : CatchTokens.light).danger,
      );
      final error = find.descendant(
        of: find.byKey(_selectKey),
        matching: find.text('Pick one.'),
      );
      expect(
        tester.getTopLeft(error).dy,
        greaterThan(tester.getRect(_box(_selectKey)).bottom),
      );
    });
  }

  testWidgets('an open select draws its border as a focused input does', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_select()));
    await tester.tap(find.byIcon(CatchIcons.expand));
    await pumpUi(tester);
    expect(_border(tester, _selectKey).color, CatchTokens.light.ink);

    // The menu opens from the box: same edges, a small gap under it.
    final box = tester.getRect(_box(_selectKey));
    final menu = tester.getRect(_menuPanel);
    expect(menu.left, box.left);
    expect(menu.right, box.right);
    expect(menu.top, closeTo(box.bottom + CatchLayout.menuAnchorGap, 0.5));

    await tester.tap(find.text('Park'));
    await pumpUi(tester);
    expect(_menuPanel, findsNothing);
    expect(_border(tester, _selectKey).color, CatchTokens.light.fieldLine);
  });

  testWidgets('a tap on the label opens the menu and a second closes it', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_select()));
    await tester.tap(find.text('Place'));
    await pumpUi(tester);
    expect(_menuPanel, findsOneWidget);
    await tester.tap(find.text('Place'));
    await pumpUi(tester);
    expect(_menuPanel, findsNothing);
  });

  testWidgets('the keyboard reaches, opens and closes a select', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_select(value: 'Bar')));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await pumpUi(tester);
    expect(_border(tester, _selectKey).color, CatchTokens.light.ink);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await pumpUi(tester);
    expect(_menuPanel, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpUi(tester);
    expect(_menuPanel, findsNothing);
  });

  testWidgets('a select is one button with its label and value', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_wrap(_select(value: 'Bar')));
    expect(
      tester.getSemantics(_box(_selectKey)),
      matchesSemantics(
        label: 'Place',
        value: 'Bar',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );

    await tester.pumpWidget(_wrap(_select()));
    await pumpUi(tester);
    expect(
      tester.getSemantics(_box(_selectKey)),
      matchesSemantics(
        label: 'Place',
        hint: 'Select Place',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('the hint is muted and the chosen value is ink', (tester) async {
    await tester.pumpWidget(_wrap(_select()));
    expect(
      tester.widget<Text>(find.text('Select Place')).style?.color,
      CatchTokens.light.ink2,
    );
    await tester.pumpWidget(_wrap(_select(value: 'Bar')));
    await pumpUi(tester);
    expect(
      tester.widget<Text>(find.text('Bar')).style?.color,
      CatchTokens.light.ink,
    );
  });

  testWidgets('at double text a short value keeps the input height and a long '
      'one wraps inside the box', (tester) async {
    await tester.pumpWidget(
      _wrap(
        textScale: 2,
        Column(
          children: [
            _input(),
            _select(value: 'Bar'),
          ],
        ),
      ),
    );
    await pumpUi(tester);
    _expectSameBox(tester);

    const long = 'The long table by the window';
    await tester.pumpWidget(
      _wrap(
        textScale: 2,
        SizedBox(
          width: 280,
          child: _select(value: long, values: const [long]),
        ),
      ),
    );
    await pumpUi(tester);
    expect(tester.takeException(), isNull);
    final value = find.text(long);
    expect(
      tester.renderObject<RenderParagraph>(value).didExceedMaxLines,
      isFalse,
    );
    final box = tester.getRect(_box(_selectKey));
    final text = tester.getRect(value);
    expect(box.height, greaterThan(CatchFieldTokens.boxMinHeight));
    const room =
        CatchFieldTokens.boxMultilineVerticalPadding +
        CatchFieldTokens.boxBorderWidth;
    expect(text.top, box.top + room);
    expect(text.bottom, box.bottom - room);
  });

  testWidgets('two selects side by side line up at 360', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _wrap(
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: [
            _select(value: '7 PM', values: const ['7 PM']),
            _select(key: _inputKey, value: '9 PM', values: const ['9 PM']),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final first = tester.getRect(_box(_selectKey));
    final second = tester.getRect(_box(_inputKey));
    expect(first.top, second.top);
    expect(first.height, CatchFieldTokens.boxMinHeight);
    expect(second.height, first.height);
    expect(first.width, second.width);
    expect(second.right, 360 - CatchSpacing.s5);
  });

  testWidgets('a section gives selects and inputs the same edges and leaves '
      'out the lines around them', (tester) async {
    for (final container in CatchSectionVariant.values) {
      await tester.pumpWidget(
        _wrap(
          CatchSection(
            container: container,
            children: [
              _input(),
              _select(value: 'Bar'),
            ],
          ),
        ),
      );
      await pumpUi(tester);
      _expectSameBox(tester);
      expect(
        find.descendant(
          of: find.byType(CatchSection),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is CatchDivider &&
                widget.variant == CatchDividerVariant.fieldRow,
          ),
        ),
        findsNothing,
      );
    }
  });

  testWidgets('rows that open or read and the floating select keep no box', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            CatchField.nav(copy: _copy, title: 'Venue', onTap: () {}),
            CatchField.read(copy: _copy, title: 'Name', body: 'Trivia'),
            _select(showLabel: false, size: CatchFieldSize.floating),
          ],
        ),
      ),
    );
    expect(find.byKey(_boxKey), findsNothing);
    await tester.tap(find.byIcon(CatchIcons.expand));
    await pumpUi(tester);
    expect(_menuPanel, findsOneWidget);
  });
}

final _menuPanel = find.byWidgetPredicate(
  (widget) => widget is CatchMenu<Object?> && widget.builder == null,
);

Finder _box(Key field) =>
    find.descendant(of: find.byKey(field), matching: find.byKey(_boxKey));

BoxDecoration _decoration(WidgetTester tester, Key field) =>
    tester.widget<AnimatedContainer>(_box(field)).decoration! as BoxDecoration;

BorderSide _border(WidgetTester tester, Key field) =>
    (_decoration(tester, field).border! as Border).top;

void _expectSameBox(WidgetTester tester) {
  final inputBox = tester.getRect(_box(_inputKey));
  final selectBox = tester.getRect(_box(_selectKey));
  expect(selectBox.left, inputBox.left);
  expect(selectBox.right, inputBox.right);
  expect(selectBox.height, inputBox.height);
  expect(_decoration(tester, _selectKey), _decoration(tester, _inputKey));

  final inputLabel = find.descendant(
    of: find.byKey(_inputKey),
    matching: find.text('Name'),
  );
  final selectLabel = find.descendant(
    of: find.byKey(_selectKey),
    matching: find.text('Place'),
  );
  expect(tester.getTopLeft(selectLabel).dx, tester.getTopLeft(inputLabel).dx);
  expect(
    selectBox.top - tester.getTopLeft(selectLabel).dy,
    inputBox.top - tester.getTopLeft(inputLabel).dy,
  );
  expect(
    tester.renderObject<RenderParagraph>(selectLabel).text.style,
    tester.renderObject<RenderParagraph>(inputLabel).text.style,
  );
}

Widget _input({
  Set<WidgetState> states = const {},
  FormFieldValidator<String>? onValidate,
}) => CatchField.input(
  key: _inputKey,
  copy: _copy,
  title: 'Name',
  initialValue: 'Trivia',
  states: states,
  onValidate: onValidate,
);

Widget _select({
  Key key = _selectKey,
  Set<WidgetState> states = const {},
  String? value,
  List<String> values = const ['Bar', 'Park'],
  bool showLabel = true,
  CatchFieldSize size = CatchFieldSize.md,
  FormFieldValidator<String>? onValidate,
}) => CatchField<String>.select(
  key: key,
  copy: _copy,
  title: 'Place',
  values: values,
  showLabel: showLabel,
  size: size,
  itemLabelBuilder: (item) => item,
  value: value,
  states: states,
  onChanged: (_) {},
  onValidate: onValidate,
);

Widget _wrap(Widget child, {bool dark = false, double textScale = 1}) =>
    MaterialApp(
      theme: dark ? CatchTheme.dark : CatchTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(CatchSpacing.s5),
          child: child,
        ),
      ),
    );

String _label(String value) => value;
String _nullableLabel(String? value) => value == null ? '' : 'Select $value';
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

// test-selection-reads: packages/catch_ui/lib/src/
import 'dart:io';

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_content_layout.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/primitives/catch_press_surface.dart';
import 'package:catch_ui/src/primitives/catch_row_press_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _tokens = CatchTokens.dark;
final _pressed = _tokens.ink.withValues(
  alpha: CatchOpacity.controlOverlayPressed,
);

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

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 852);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.dark,
      home: CatchRoot(
        theme: CatchThemeMode.night,
        child: Align(alignment: Alignment.topCenter, child: child),
      ),
    ),
  );
  await tester.pump();
}

Future<TestGesture> _press(WidgetTester tester, Finder target) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await pumpUiFor(tester, const Duration(milliseconds: 150));
  await pumpUiFor(tester, const Duration(milliseconds: 300));
  return gesture;
}

Widget _choice(String label, {bool selected = false}) =>
    CatchMenuRow<String>.sheet(
      item: CatchMenuItem<String>(
        value: label,
        label: label,
        selected: selected,
        variant: CatchMenuItemVariant.choice,
      ),
      onSelected: (_, _) {},
    );

Finder get _lines => find.byType(CatchRowDividerLayout);

/// The line drawn as a line of its own, in the line's colour.
PaintPattern get _ownLine => paints..rect(color: _tokens.line);

/// The line drawn as more of the pressed band, from side to side of the box.
PaintPattern _joined(double left, double right) =>
    paints..rect(rect: Rect.fromLTRB(left, 0, right, 1), color: _pressed);

void main() {
  testWidgets('a pressed choice fills its box and takes in both its lines', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchSection(
        children: [
          _choice('All'),
          _choice('Unread', selected: true),
          _choice('Tonight'),
          _choice('Archived'),
        ],
      ),
    );
    expect(_lines, findsNWidgets(3));
    for (var at = 0; at < 3; at++) {
      expect(tester.renderObject(_lines.at(at)), _ownLine);
    }

    final gesture = await _press(tester, find.text('Unread'));
    final box = tester.getRect(find.byType(CatchSectionSurface));
    final band = tester.getRect(
      find.descendant(
        of: find.widgetWithText(CatchMenuRow<String>, 'Unread'),
        matching: find.byKey(CatchRowPressSurface.overlayKey),
      ),
    );
    expect((band.left, band.right), (box.left, box.right));

    // The band and its two lines are one block.
    expect(tester.getRect(_lines.at(0)).bottom, band.top);
    expect(tester.getRect(_lines.at(1)).top, band.bottom);
    for (final at in [0, 1]) {
      final line = tester.renderObject(_lines.at(at));
      final start = tester.getTopLeft(_lines.at(at)).dx;
      expect(line, isNot(_ownLine));
      expect(line, _joined(box.left - start, box.right - start));
    }
    expect(tester.renderObject(_lines.at(2)), _ownLine);

    await gesture.up();
    await tester.pump();
    for (var at = 0; at < 3; at++) {
      expect(tester.renderObject(_lines.at(at)), _ownLine);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a pressed field takes in its lines too', (tester) async {
    await _pump(
      tester,
      CatchSection(
        children: [
          for (final title in ['Refunds', 'Visibility', 'Waitlist'])
            CatchField.nav(copy: _copy, title: title, body: 'On', onTap: () {}),
        ],
      ),
    );
    final gesture = await _press(tester, find.text('Visibility'));
    expect(tester.renderObject(_lines.at(0)), isNot(_ownLine));
    expect(tester.renderObject(_lines.at(1)), isNot(_ownLine));
    await gesture.up();
    await pumpUi(tester);
    expect(tester.renderObject(_lines.at(0)), _ownLine);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a control shows its press over a filled child, with no ripple', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchPressSurface(
        onTap: () {},
        shape: const CircleBorder(),
        child: const ColoredBox(
          color: Colors.orange,
          child: SizedBox.square(dimension: 60),
        ),
      ),
    );
    ShapeDecoration overlay() =>
        tester
                .widget<DecoratedBox>(find.byKey(CatchPressSurface.overlayKey))
                .decoration
            as ShapeDecoration;
    expect(overlay().color, Colors.transparent);

    final gesture = await _press(tester, find.byType(CatchPressSurface));
    expect(overlay().color, _pressed);
    expect(overlay().shape, const CircleBorder());
    await gesture.up();
    await tester.pump();
    expect(overlay().color, Colors.transparent);
  });

  testWidgets('a control switched off while pressed drops its press', (
    tester,
  ) async {
    Widget at({required bool on}) => CatchPressSurface(
      onTap: on ? () {} : null,
      child: const SizedBox.square(dimension: 60),
    );
    await _pump(tester, at(on: true));
    final gesture = await _press(tester, find.byType(CatchPressSurface));
    await _pump(tester, at(on: false));
    expect(tester.takeException(), isNull);
    expect(
      (tester
                  .widget<DecoratedBox>(
                    find.byKey(CatchPressSurface.overlayKey),
                  )
                  .decoration
              as ShapeDecoration)
          .color,
      Colors.transparent,
    );
    await gesture.up();
  });

  for (final (name, theme, tokens) in [
    ('light', CatchTheme.light, CatchTokens.light),
    ('dark', CatchTheme.dark, CatchTokens.dark),
  ]) {
    test("the $name theme gives the SDK's own controls the same press", () {
      expect(theme.splashFactory, NoSplash.splashFactory);
      expect(
        theme.highlightColor,
        tokens.ink.withValues(alpha: CatchOpacity.controlOverlayPressed),
      );
      expect(
        theme.hoverColor,
        tokens.ink.withValues(alpha: CatchOpacity.controlOverlayHover),
      );
    });
  }

  test('only press owners hold a raw InkWell', () {
    // Each of these draws its own pressed look. Anything else is a row
    // (CatchRowPressSurface) or a control (CatchPressSurface).
    const owners = {
      'components/catch_button.dart',
      'components/catch_chip.dart',
      'components/catch_icon_action.dart',
      'components/catch_navigation_button.dart',
      'primitives/catch_press_surface.dart',
    };
    final root = Directory('lib/src');
    final raw = {
      for (final file in root.listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') &&
            RegExp(r'\bInk(Well|Response)\(').hasMatch(file.readAsStringSync()))
          file.path.substring(root.path.length + 1),
    };
    expect(raw, owners);
  });
}

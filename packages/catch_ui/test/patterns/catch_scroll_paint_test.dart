import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

// Scrolling moves what is already painted, a change in one row paints that row
// alone, and a spinner paints nothing beside it. All are counted here as the
// lines of text Flutter paints.

const _topBar = CatchTopBar(variant: CatchTopBarVariant.tool, title: 'People');

List<Widget> _guests([int count = 20]) => [
  for (var i = 0; i < count; i++)
    CatchIndexRow(
      title: 'Guest $i',
      subtitle: 'Guest since May',
      end: const CatchRowEnd.opens(),
      onTap: () {},
    ),
];

Widget _body() => CatchPageBody.screen(
  children: [CatchSection(title: 'Everyone', children: _guests())],
);

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(theme: CatchThemeMode.day, child: screen),
    ),
  );
  await pumpUi(tester);
}

/// The guests' lines painted while [act] runs.
Future<List<String>> _painted(Future<void> Function() act) async {
  final lines = <String>[];
  debugOnProfilePaint = (object) {
    if (object is! RenderParagraph) return;
    final line = object.text.toPlainText();
    if (line.startsWith('Guest')) lines.add(line);
  };
  try {
    await act();
  } finally {
    debugOnProfilePaint = null;
  }
  return lines;
}

void main() {
  final scrolls = <String, Widget>{
    'a page': CatchScreen(topBar: _topBar, body: _body()),
    'a page laid out as tall as the screen': CatchScreen(
      topBar: _topBar,
      fill: true,
      body: Column(
        children: [
          for (var i = 0; i < 20; i++)
            SizedBox(height: 60, child: Text('Guest $i')),
        ],
      ),
    ),
    'a pane': CatchScreen.fixed(
      topBar: _topBar,
      body: CatchPane(child: _body()),
    ),
    'a view of a page with views': CatchViewScreen<String>(
      topBar: _topBar,
      label: 'Lists',
      selected: 'all',
      onSelected: (_) {},
      views: [
        CatchScreenView(value: 'all', label: 'All', body: _body()),
        CatchScreenView(value: 'new', label: 'New', body: _body()),
      ],
    ),
    'a sheet': Material(
      child: CatchSheet.sections([
        Column(children: _guests()),
      ], title: 'Guests'),
    ),
    'a grid of cards': Material(
      child: CatchPaneLayout(
        pattern: CatchPaneLayoutMode.browse,
        children: _guests(),
      ),
    ),
    'a rail': Material(
      child: CatchRail(
        label: 'Guests',
        itemWidth: 200,
        children: [for (var i = 0; i < 6; i++) Text('Guest $i')],
      ),
    ),
  };

  scrolls.forEach((name, screen) {
    testWidgets('$name scrolls without painting its content again', (
      tester,
    ) async {
      await _pump(tester, screen);
      final axis = name == 'a rail' ? Axis.horizontal : Axis.vertical;
      final position = tester
          .stateList<ScrollableState>(find.byType(Scrollable))
          .map((state) => state.position)
          .firstWhere(
            (position) => position.axis == axis && position.maxScrollExtent > 0,
          );
      final painted = await _painted(() async {
        for (var step = 1; step <= 10; step++) {
          position.jumpTo(step * 8);
          await tester.pump();
        }
      });
      expect(position.pixels, 80);
      expect(painted, isEmpty);
    });
  });

  group('a change in one row paints that row alone', () {
    testWidgets('a switch at the end of a row', (tester) async {
      var on = false;
      late StateSetter set;
      await _pump(
        tester,
        CatchScreen(
          topBar: _topBar,
          body: CatchPageBody.screen(
            children: [
              CatchSection(
                title: 'Alerts',
                children: [
                  StatefulBuilder(
                    builder: (context, setState) {
                      set = setState;
                      return CatchIndexRow(
                        title: 'Guest list closes',
                        end: CatchRowEnd.control(
                          CatchToggleInput(
                            value: on,
                            semanticLabel: 'Guest list closes',
                            onChanged: (_) {},
                          ),
                        ),
                        onTap: null,
                      );
                    },
                  ),
                  ..._guests(),
                ],
              ),
            ],
          ),
        ),
      );
      final painted = await _painted(() async {
        set(() => on = true);
        await pumpUi(tester);
      });
      expect(painted.toSet().difference({'Guest list closes'}), isEmpty);
    });

    testWidgets('a pressed row', (tester) async {
      await _pump(tester, CatchScreen(topBar: _topBar, body: _body()));
      final painted = await _painted(() async {
        final press = await tester.startGesture(
          tester.getCenter(find.text('Guest 2')),
        );
        await pumpUiFor(tester, const Duration(milliseconds: 200));
        await press.up();
        await pumpUi(tester);
      });
      expect(painted.toSet(), {'Guest 2', 'Guest since May'});
    });

    testWidgets('a switch that is a field', (tester) async {
      var on = false;
      late StateSetter set;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return CatchScreen(
              topBar: _topBar,
              body: CatchPageBody.screen(
                children: [
                  CatchSection(
                    title: 'Alerts',
                    children: [
                      for (var i = 0; i < 6; i++)
                        CatchField.toggle(
                          copy: _copy,
                          title: 'Guest alert $i',
                          value: i == 0 && on,
                          onChanged: (_) {},
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      );
      set(() => on = true);
      await tester.pump();
      // The switch is moving now; the page was rebuilt in the frame before.
      final painted = await _painted(() => pumpUi(tester));
      expect(painted.toSet().difference({'Guest alert 0'}), isEmpty);
    });
  });

  group('what moves by itself paints nothing beside it', () {
    final moving = <String, Widget>{
      'a spinner': const CatchLoadingIndicator(),
      'a spinner beside a field': const CatchLoadingIndicator.inline(
        color: CatchTokens.editorialBlack,
      ),
      'a live marker': const CatchMarker(live: true),
      'a loading shimmer': CatchSkeleton.content(
        child: Text(CatchSkeleton.samplePersonName),
      ),
    };

    moving.forEach((name, widget) {
      testWidgets(name, (tester) => _expectPaintsAlone(tester, widget));
    });

    // It starts at half a second and stops before the next figure, whose text
    // lays the page out once.
    testWidgets('a countdown, between two figures', (tester) async {
      await _expectPaintsAlone(
        tester,
        const CatchCountdownIndicator(seconds: 30),
        frames: 4,
      );
      expect(find.text('30'), findsOneWidget);
    });
  });
}

/// [widget] moves for [frames] tenths of a second, and the text under it is
/// never painted again.
Future<void> _expectPaintsAlone(
  WidgetTester tester,
  Widget widget, {
  int frames = 10,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: CatchScreen(
          topBar: _topBar,
          body: Column(children: [widget, const Text('Guest 0')]),
        ),
      ),
    ),
  );
  await pumpUiFor(tester, const Duration(milliseconds: 500));
  final painted = await _painted(() async {
    for (var frame = 0; frame < frames; frame++) {
      await pumpUiFor(tester, const Duration(milliseconds: 100));
    }
  });
  expect(tester.binding.hasScheduledFrame, isTrue, reason: 'It moves.');
  expect(painted, isEmpty);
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

String _length(String label, int length) => '$label $length';

String _nullableLabel(String? value) => value == null ? '' : 'Select $value';

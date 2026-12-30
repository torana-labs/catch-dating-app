import 'dart:io';
import 'dart:ui' as ui;

import 'package:catch_host_app/events/event_guests_body.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/live/formats/formats_courts_body.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_body.dart';
import 'package:catch_host_app/live/formats/formats_mix_controller.dart';
import 'package:catch_host_app/live/formats/formats_pods_body.dart';
import 'package:catch_host_app/live/live_room_body.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';
import '../support/live/formats_captures.dart';
import '../support/live/formats_fixtures.dart';
import '../support/live/live_fixtures.dart';

/// Every row of numbers that sits directly on the page.
final Map<String, (int, Widget Function())> _screens = {
  'event guests': (
    4,
    () => HostEventGuestsBody(
      state: HostEventGuestsState(
        status: HostEventGuestsStatus.ready,
        event: tonightEvent.copyWith(capacityLimit: 40),
        firstTime: 1,
        lists: const {
          HostEventGuestList.booked: [
            HostEventGuest(id: 'a-aanya', name: 'Aanya Sharma'),
            HostEventGuest(id: 'a-nikhil', name: 'Nikhil Rao'),
          ],
          HostEventGuestList.waitlist: [
            HostEventGuest(id: 'a-rhea', name: 'Rhea Kapoor'),
          ],
        },
      ),
      list: HostEventGuestList.booked,
      onList: (_) {},
      onLetIn: (_) {},
      onOffer: (_) {},
      onOfferAll: () {},
      onGuest: (_) {},
      onMessageAll: () {},
      onDownload: () {},
      onRetry: () {},
    ),
  ),
  'courts': (
    3,
    () => HostFormatsCourtsBody(
      state: hostFormatsCourtsState(
        plan: courtsPlan(),
        assignments: courtsAssignments(),
        drafts: const [],
        attendees: formatsAttendees(courtsEvent),
      ),
      now: hostFormatsCourtsNow,
      onRotate: () {},
      onSetUp: () {},
      onRetry: () {},
    ),
  ),
  'team mixing': (
    3,
    () => HostFormatsMixBody(
      state: hostFormatsMixState(
        event: mixEvent,
        plan: mixPlan(),
        shown: mixAssignments(),
        attendees: formatsAttendees(mixEvent, names: mixNames),
      ),
      onShuffle: () {},
      onOpeners: (_) {},
      onRetry: () {},
      onChooseFormat: () {},
    ),
  ),
  'pods': (
    3,
    () => HostFormatsPodsBody(
      state: podsState,
      onPlace: (_, _) {},
      onRules: () {},
      onRetry: () {},
      onAddPods: () {},
    ),
  ),
  'live room': (
    3,
    () => HostLiveRoomBody(
      state: liveState(
        units: const [
          HostLiveUnit(label: 'Table 1', seated: 4, size: 4),
          HostLiveUnit(label: 'Table 2', seated: 3, size: 4),
        ],
      ),
      onRetry: () {},
    ),
  ),
};

/// A folder to also save each screen in, for looking at by eye.
const _imageDirectory = String.fromEnvironment('NUMBER_ROWS_IMAGES');
const _pageImage = ValueKey('number-rows-page');

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  required double width,
  CatchThemeMode theme = CatchThemeMode.day,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _pageImage,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: child!,
        ),
        home: CatchRoot(
          theme: theme,
          child: CatchScreen(body: body),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _save(WidgetTester tester, String name) async {
  if (_imageDirectory.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_pageImage),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_imageDirectory/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadCatchTestFonts);

  for (final MapEntry(key: name, value: (count, build)) in _screens.entries) {
    for (final width in [360.0, 393.0]) {
      testWidgets('$name boxes its numbers at ${width.toInt()} px', (
        tester,
      ) async {
        await _pump(tester, build(), width: width);
        final tiles = find.byType(CatchMetricTile);
        expect(tiles, findsNWidgets(count));
        final page = Offset.zero & tester.view.physicalSize;
        final rects = [
          for (final tile in tiles.evaluate())
            tester.getRect(find.byWidget(tile.widget)),
        ];
        for (final (index, rect) in rects.indexed) {
          // Each number has its own box, inside the page and off the others.
          expect(
            find.descendant(
              of: tiles.at(index),
              matching: find.byType(CatchSurface),
            ),
            findsOneWidget,
          );
          expect(rect.left, greaterThan(page.left));
          expect(rect.right, lessThan(page.right));
          for (final other in rects.skip(index + 1)) {
            expect(rect.overlaps(other), isFalse);
          }
        }
        // Four stand two by two; three share the row, or stack as equals.
        final rows = {for (final rect in rects) rect.top}.length;
        expect(rows, count == 4 ? 2 : anyOf(1, 3));
        expect({for (final rect in rects) rect.width.round()}, hasLength(1));
        expect({for (final rect in rects) rect.height.round()}, hasLength(1));
        expect(tester.takeException(), isNull);
        await _save(tester, '${name.replaceAll(' ', '_')}_${width.toInt()}');
      });
    }

    testWidgets('$name keeps its numbers whole at 2x text', (tester) async {
      await _pump(tester, build(), width: 360, textScale: 2);
      expect(find.byType(CatchMetricTile), findsNWidgets(count));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name draws in the dark', (tester) async {
      await _pump(tester, build(), width: 393, theme: CatchThemeMode.night);
      expect(find.byType(CatchMetricTile), findsNWidgets(count));
      await _save(tester, '${name.replaceAll(' ', '_')}_dark');
    });
  }
}

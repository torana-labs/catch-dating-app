import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_basics_body.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_when_body.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/media/ordered_photo_picker.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _today = DateTime(2026, 10, 27);
final _l10n = AppLocalizationsEn();
const _add = ValueKey<String>('create-add-photo');
const _starts = ValueKey<String>('create-starts');
const _ends = ValueKey<String>('create-ends');

CreateFlowState _state({
  String? start,
  int photos = 0,
  bool uploading = false,
}) => CreateFlowState(
  organizer: buildOrganizer(name: 'Lantern Lane Social'),
  draft: EventDraft(
    id: 'draft-1',
    organizerId: 'club-1',
    savedAt: _today,
    eventLocalDate: '2026-10-27',
    eventLocalStartTime: start,
    durationMinutes: 150,
  ),
  eventId: 'event-1',
  canAddPhotos: true,
  uploadingPhotos: uploading,
  photoUrls: [
    for (var i = 0; i < photos; i++) 'https://example.test/photo-$i.jpg',
  ],
);

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  required double width,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: CatchRoot(
        child: CatchScreen(body: CatchPageBody(child: body)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadCatchTestFonts);

  group('starts and ends', () {
    Widget body(CreateFlowState state, List<String> calls) => CreateWhenBody(
      state: state,
      today: _today,
      onDate: (_) {},
      onPickDate: () {},
      onStart: (time) => calls.add('start ${time.hour}:${time.minute}'),
      onEnd: (time) => calls.add('end ${time.hour}:${time.minute}'),
      onMultiDay: (on) => calls.add('more than one day: $on'),
      onEndDate: () => calls.add('end date'),
      onPlace: () {},
      onDirections: (_) {},
    );

    /// The time in the box is on one line and not cut.
    void expectWhole(WidgetTester tester, Key field, String time) {
      final shown = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.byKey(field), matching: find.text(time)),
      );
      expect(shown.didExceedMaxLines, isFalse);
      expect(shown.size.width, greaterThanOrEqualTo(shown.textSize.width));
    }

    /// Opens the picker of a field and keeps the time it opened on.
    Future<void> pick(WidgetTester tester, Key field) async {
      await tester.tap(find.byKey(field));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('OK'));
      await pumpFeatureUi(tester);
    }

    for (final width in [320.0, 390.0]) {
      testWidgets('two equal boxes side by side at $width', (tester) async {
        final calls = <String>[];
        await _pump(tester, body(_state(start: '19:30'), calls), width: width);

        final starts = tester.getRect(find.byKey(_starts));
        final ends = tester.getRect(find.byKey(_ends));
        expect(ends.top, starts.top);
        expect(ends.width, starts.width);
        expect(ends.left, greaterThan(starts.right));
        expectWhole(tester, _starts, '7:30 PM');
        expectWhole(tester, _ends, '10:00 PM');

        await pick(tester, _starts);
        await pick(tester, _ends);
        expect(calls, ['start 19:30', 'end 22:0']);
      });
    }

    testWidgets('the boxes stack at 320 and double text, each time whole', (
      tester,
    ) async {
      await _pump(
        tester,
        body(_state(start: '19:30'), []),
        width: 320,
        textScale: 2,
      );
      final starts = tester.getRect(find.byKey(_starts));
      final ends = tester.getRect(find.byKey(_ends));
      expect(ends.top, greaterThanOrEqualTo(starts.bottom));
      expect(ends.left, starts.left);
      expectWhole(tester, _starts, '7:30 PM');
      expectWhole(tester, _ends, '10:00 PM');
    });

    testWidgets('unset times show the empty hint, and the end waits', (
      tester,
    ) async {
      final calls = <String>[];
      await _pump(tester, body(_state(), calls), width: 320);
      expect(find.text('Choose a time'), findsNWidgets(2));
      await tester.tap(find.byKey(_ends));
      await pumpFeatureUi(tester);
      expect(find.text('OK'), findsNothing);
      await pick(tester, _starts);
      expect(calls, ['start 19:30']);
    });

    testWidgets('an end after midnight names its day', (tester) async {
      await _pump(tester, body(_state(start: '23:00'), []), width: 390);
      expect(
        find.descendant(
          of: find.byKey(_ends),
          matching: find.textContaining('28 Oct'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a newly picked start replaces both times', (tester) async {
      await _pump(tester, body(_state(start: '19:30'), []), width: 390);
      await _pump(tester, body(_state(start: '18:00'), []), width: 390);
      expect(find.textContaining('6:00'), findsOneWidget);
      expect(find.textContaining('8:30'), findsOneWidget);
    });

    testWidgets('a screen reader can open the picker', (tester) async {
      final semantics = tester.ensureSemantics();
      final calls = <String>[];
      await _pump(tester, body(_state(start: '19:30'), calls), width: 390);
      final node = find.semantics.byPredicate((node) {
        final data = node.getSemanticsData();
        return data.label.contains(_l10n.hostCreateStarts) &&
            '${data.label} ${data.value}'.contains('7:30') &&
            data.hasAction(SemanticsAction.tap);
      });
      tester.semantics.tap(node);
      await pumpFeatureUi(tester);
      expect(find.text('OK'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('photos', () {
    Widget body(CreateFlowState state, {VoidCallback? onAdd, int? max}) =>
        CreateBasicsBody(
          state: state,
          maxPhotos: max,
          onName: (_) {},
          onFormat: (_) {},
          onDescription: (_) {},
          onDistance: (_) {},
          onPace: (_) {},
          onAddPhoto: onAdd ?? () {},
        );

    for (final (count, width, across) in [
      (0, 390.0, 3),
      (1, 390.0, 3),
      (3, 390.0, 3),
      (0, 320.0, 2),
      (1, 320.0, 2),
      (3, 320.0, 2),
    ]) {
      testWidgets('$count photos at $width then one add card', (tester) async {
        var added = 0;
        await _pump(
          tester,
          body(_state(photos: count), onAdd: () => added++),
          width: width,
        );
        expect(find.byType(OrderedPhotoTile), findsNWidgets(count));
        expect(find.text(_l10n.hostCreateAddPhoto), findsOneWidget);

        final add = tester.getRect(find.byKey(_add));
        final content = width - CatchSpacing.s5 * 2;
        final side = (content - CatchSpacing.s2 * (across - 1)) / across;
        expect(add.width, moreOrLessEquals(side, epsilon: 0.01));
        expect(add.height, moreOrLessEquals(side, epsilon: 0.01));
        for (final photo in find.byType(OrderedPhotoTile).evaluate()) {
          final box = photo.renderObject! as RenderBox;
          expect(box.size.width, moreOrLessEquals(side, epsilon: 0.01));
          expect(box.size.height, moreOrLessEquals(side, epsilon: 0.01));
          final at = box.localToGlobal(Offset.zero);
          // Before the add card, reading across and then down.
          expect(at.dy < add.top || at.dx < add.left, isTrue);
        }
        expect(
          find.text(_l10n.coreOrderedPhotoPickerTextCover),
          count == 0 ? findsNothing : findsOneWidget,
        );
        await tester.tap(find.byKey(_add));
        expect(added, 1);
      });
    }

    testWidgets('at the limit the add card goes', (tester) async {
      await _pump(tester, body(_state(photos: 3), max: 3), width: 390);
      expect(find.byType(OrderedPhotoTile), findsNWidgets(3));
      expect(find.byKey(_add), findsNothing);
    });

    testWidgets('the add card waits while photos upload', (tester) async {
      var added = 0;
      await _pump(
        tester,
        body(_state(photos: 1, uploading: true), onAdd: () => added++),
        width: 390,
      );
      await tester.tap(find.byKey(_add));
      expect(added, 0);
    });

    for (final width in [320.0, 390.0]) {
      testWidgets('double text at $width keeps square cards that fit', (
        tester,
      ) async {
        await _pump(
          tester,
          body(_state(photos: 2)),
          width: width,
          textScale: 2,
        );
        final add = tester.getSize(find.byKey(_add));
        expect(add.width, moreOrLessEquals(add.height, epsilon: 0.01));
        expect(tester.takeException(), isNull);
      });
    }
  });
}

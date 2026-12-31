import 'dart:async';

import 'package:catch_host_app/create/event_photos.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/media/ordered_photo_picker.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/create/create_live_screen_support.dart';

final _l10n = AppLocalizationsEn();
const _add = ValueKey<String>('create-add-photo');
const _missing = ValueKey<String>('create-photos-retry');

Finder _photo(String name) => find.byKey(
  ValueKey<String>('ordered_photo_grid_${uploadedPhoto(name).url}'),
);

Finder _option(EventPhotoAction action) =>
    find.byKey(ValueKey<String>('event-photo-${action.name}'));

/// The photos in the order the grid shows them.
List<String> _shown(WidgetTester tester) => [
  for (final tile in tester.widgetList<OrderedPhotoTile>(
    find.byType(OrderedPhotoTile),
  ))
    photoName(tile.photo.imageUrl!),
];

Future<void> _choose(
  WidgetTester tester,
  String photo,
  EventPhotoAction action,
) async {
  await tester.tap(_photo(photo));
  await pumpFeatureUi(tester);
  await tester.tap(_option(action));
  await pumpFeatureUi(tester);
}

Future<void> _retry(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byKey(_missing),
      matching: find.text(_l10n.coreOrderedPhotoPickerActionRetry),
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  setUpAll(loadCatchTestFonts);

  CreateScreenHarness withPhotos(List<String> names) => CreateScreenHarness(
    server: FakeDetailsServer()
      ..photos = [
        for (final (index, name) in names.indexed)
          uploadedPhoto(name, position: index),
      ],
  );

  Future<void> add(
    WidgetTester tester,
    CreateScreenHarness app,
    List<String> names,
  ) async {
    app.images.picks = names;
    await tester.tap(find.byKey(_add));
    await pumpFeatureUi(tester);
  }

  group('photo options', () {
    testWidgets('offer only what the photo can do', (tester) async {
      await withPhotos(['a.jpg', 'b.jpg', 'c.jpg']).pump(tester);
      for (final (photo, offered) in [
        ('a.jpg', {EventPhotoAction.later, EventPhotoAction.remove}),
        ('b.jpg', EventPhotoAction.values.toSet()),
        (
          'c.jpg',
          {
            EventPhotoAction.cover,
            EventPhotoAction.earlier,
            EventPhotoAction.remove,
          },
        ),
      ]) {
        await tester.tap(_photo(photo));
        await pumpFeatureUi(tester);
        for (final action in EventPhotoAction.values) {
          expect(
            _option(action),
            offered.contains(action) ? findsOneWidget : findsNothing,
            reason: '$photo ${action.name}',
          );
        }
        Navigator.of(tester.element(find.byType(CatchSheet))).pop();
        await pumpFeatureUi(tester);
      }
    });

    for (final (action, order) in [
      (EventPhotoAction.cover, ['c.jpg', 'a.jpg', 'b.jpg']),
      (EventPhotoAction.earlier, ['a.jpg', 'c.jpg', 'b.jpg']),
      (EventPhotoAction.remove, ['a.jpg', 'b.jpg']),
    ]) {
      testWidgets('${action.name} saves the new order', (tester) async {
        final app = withPhotos(['a.jpg', 'b.jpg', 'c.jpg']);
        await app.pump(tester);
        await _choose(tester, 'c.jpg', action);
        expect(app.server.names, order);
        expect(
          [for (final photo in app.server.photos) photo.position],
          [for (var i = 0; i < order.length; i++) i],
        );
        expect(_shown(tester), order);
        // The first photo is the cover and says so.
        expect(
          find.descendant(
            of: _photo(order.first),
            matching: find.text(_l10n.coreOrderedPhotoPickerTextCover),
          ),
          findsOneWidget,
        );
        expect(app.images.deletedStoragePaths, isEmpty);
      });
    }

    testWidgets('the last photo can go', (tester) async {
      final app = withPhotos(['a.jpg']);
      await app.pump(tester);
      await _choose(tester, 'a.jpg', EventPhotoAction.remove);
      expect(app.server.sent.single.details.eventPhotos, isEmpty);
      expect(find.byType(OrderedPhotoTile), findsNothing);
      expect(app.images.deletedStoragePaths, isEmpty);
    });

    testWidgets('a refused change leaves the photos as they were', (
      tester,
    ) async {
      final app = withPhotos(['a.jpg', 'b.jpg']);
      await app.pump(tester);
      app.server.next.add(DetailsAnswer.refused);
      await _choose(tester, 'b.jpg', EventPhotoAction.cover);
      expect(_shown(tester), ['a.jpg', 'b.jpg']);
      expect(find.byType(CatchNotice), findsOneWidget);
      expect(find.byKey(_missing), findsNothing);

      // Nothing is stuck: the same change goes through now.
      await _choose(tester, 'b.jpg', EventPhotoAction.cover);
      expect(_shown(tester), ['b.jpg', 'a.jpg']);
    });

    for (final lost in [DetailsAnswer.offline, DetailsAnswer.answerLost]) {
      testWidgets('a change with no answer (${lost.name}) is retried', (
        tester,
      ) async {
        final app = withPhotos(['a.jpg', 'b.jpg']);
        await app.pump(tester);
        app.server.next.add(lost);
        await _choose(tester, 'a.jpg', EventPhotoAction.remove);
        expect(find.byKey(_missing), findsOneWidget);

        await _retry(tester);
        expect(find.byKey(_missing), findsNothing);
        expect(_shown(tester), ['b.jpg']);
        // The very same request, so it cannot apply twice.
        expect({
          for (final request in app.server.sent) request.requestId,
        }, hasLength(1));
      });
    }
  });

  group('adding photos', () {
    testWidgets('puts them after the ones there', (tester) async {
      final app = withPhotos(['a.jpg']);
      await app.pump(tester);
      await add(tester, app, ['b.jpg', 'c.jpg']);
      expect(_shown(tester), ['a.jpg', 'b.jpg', 'c.jpg']);
      expect(find.byKey(_missing), findsNothing);
    });

    testWidgets('keeps the ones that made it and retries only the rest', (
      tester,
    ) async {
      final app = withPhotos([]);
      await app.pump(tester);
      app.images.failing.addAll({'b.jpg', 'c.jpg'});
      await add(tester, app, ['a.jpg', 'b.jpg', 'c.jpg', 'd.jpg']);
      expect(_shown(tester), ['a.jpg', 'd.jpg']);
      expect(find.text('2 photos weren’t added.'), findsOneWidget);

      app.images.failing.remove('b.jpg');
      app.images.uploads.clear();
      await _retry(tester);
      expect(app.images.uploads, ['b.jpg', 'c.jpg']);
      expect(_shown(tester), ['a.jpg', 'd.jpg', 'b.jpg']);
      expect(find.text('1 photo wasn’t added.'), findsOneWidget);

      app.images.failing.clear();
      app.images.uploads.clear();
      await _retry(tester);
      expect(app.images.uploads, ['c.jpg']);
      expect(app.server.names, ['a.jpg', 'd.jpg', 'b.jpg', 'c.jpg']);
      expect(find.byKey(_missing), findsNothing);
      expect(app.images.deletedStoragePaths, isEmpty);
    });

    testWidgets('a refusal keeps the uploads for Retry', (tester) async {
      final app = withPhotos([]);
      await app.pump(tester);
      app.server.next.add(DetailsAnswer.refused);
      await add(tester, app, ['a.jpg', 'b.jpg']);
      expect(find.text('2 photos weren’t added.'), findsOneWidget);
      expect(app.server.names, isEmpty);

      app.images.uploads.clear();
      await _retry(tester);
      expect(app.images.uploads, isEmpty, reason: 'they are uploaded already');
      expect(_shown(tester), ['a.jpg', 'b.jpg']);
      expect(find.byKey(_missing), findsNothing);
    });

    for (final lost in [DetailsAnswer.offline, DetailsAnswer.answerLost]) {
      testWidgets('a lost connection (${lost.name}) adds each photo once', (
        tester,
      ) async {
        final app = withPhotos([]);
        await app.pump(tester);
        app.server.next.add(lost);
        await add(tester, app, ['a.jpg']);
        expect(find.byKey(_missing), findsOneWidget);

        await _retry(tester);
        expect(app.server.names, ['a.jpg']);
        expect(app.images.uploads, ['a.jpg']);
        expect({
          for (final request in app.server.sent) request.requestId,
        }, hasLength(1));
        expect(find.byKey(_missing), findsNothing);
      });
    }

    testWidgets('leaving the page while they upload still adds them', (
      tester,
    ) async {
      final app = withPhotos(['a.jpg']);
      await app.pump(tester);
      final gate = app.images.gate = Completer<void>();
      app.images.picks = ['b.jpg'];
      await tester.tap(find.byKey(_add));
      await tester.pump();
      expect(app.images.uploads, ['b.jpg']);

      await app.show(tester, const SizedBox.shrink());
      expect(app.server.sent, isEmpty);
      gate.complete();
      await pumpFeatureUi(tester);
      expect(app.server.names, ['a.jpg', 'b.jpg']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('photos join the ones the event has by then', (tester) async {
      final app = withPhotos(['a.jpg', 'b.jpg']);
      await app.pump(tester);
      final gate = app.images.gate = Completer<void>();
      app.images.picks = ['c.jpg'];
      await tester.tap(find.byKey(_add));
      await tester.pump();

      // Someone on the team took the first one off meanwhile.
      app.server
        ..photos = [uploadedPhoto('b.jpg')]
        ..revision += 1
        ..onCommit();
      await tester.pump();
      gate.complete();
      await pumpFeatureUi(tester);
      expect(app.server.names, ['b.jpg', 'c.jpg']);
    });

    testWidgets('Next waits for them and then moves on', (tester) async {
      final app = withPhotos([]);
      await app.pump(tester);
      final gate = app.images.gate = Completer<void>();
      app.images.picks = ['a.jpg'];
      await tester.tap(find.byKey(_add));
      await tester.pump();
      await tester.tap(find.text(_l10n.hostCreateNext));
      await tester.pump();
      gate.complete();
      await pumpFeatureUi(tester);
      expect(app.server.names, ['a.jpg']);
      // The step's own save went out after the photos and was not dropped.
      expect(app.server.sent, hasLength(2));
      expect(app.server.sent.last.details.eventFormat, isNotNull);
      expect(
        find.byKey(const ValueKey<String>('create-step-when')),
        findsOneWidget,
      );
    });
  });

  testWidgets('it all fits at 320 with double text', (tester) async {
    final app = withPhotos(['a.jpg', 'b.jpg', 'c.jpg']);
    await app.pump(tester, width: 320, textScale: 2);
    app.images.failing.add('d.jpg');
    await add(tester, app, ['d.jpg']);
    expect(find.byKey(_missing), findsOneWidget);
    // The failure's notice covers the top row until it goes away.
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
    await pumpFeatureUi(tester);
    await tester.tap(_photo('b.jpg'));
    await pumpFeatureUi(tester);
    for (final action in EventPhotoAction.values) {
      expect(_option(action), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a photo is one button that says which it is', (tester) async {
    final semantics = tester.ensureSemantics();
    await withPhotos(['a.jpg', 'b.jpg']).pump(tester);
    expect(find.bySemanticsLabel('Photo 2. Photo options'), findsOneWidget);
    semantics.dispose();
  });
}

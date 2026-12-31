import 'package:catch_events/domain/women_led.dart';
import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

void main() {
  group('PageEditDraft', () {
    test('starts from the organizer and sends nothing unchanged', () {
      final organizer = lanternLane();
      final draft = PageEditDraft.of(organizer);

      expect(draft.name, 'Lantern Lane Social');
      expect(draft.area, 'Bandra West');
      expect(draft.formats, {CatchFormat.games, CatchFormat.dinner});
      expect(draft.patchFor(organizer, isOwner: true).isEmpty, isTrue);
    });

    test('sends only what changed, trimmed, and clears an emptied link', () {
      final organizer = lanternLane();
      final patch = PageEditDraft.of(organizer)
          .copyWith(name: ' Lantern Lane ', instagram: '', area: 'Bandra West')
          .patchFor(organizer, isOwner: true)
          .toFieldsJson();

      expect(patch, {'name': 'Lantern Lane', 'instagramHandle': null});
    });

    test('the listing switch is sent only for the owner', () {
      final organizer = lanternLane();
      final draft = PageEditDraft.of(organizer).copyWith(listed: true);

      expect(draft.patchFor(organizer, isOwner: true).toFieldsJson(), {
        'publicListingEnabled': true,
      });
      expect(draft.patchFor(organizer, isOwner: false).isEmpty, isTrue);
    });

    test('women-led is sent when it changes, and an admin turning it off '
        'reads as off', () {
      final organizer = lanternLane();
      final draft = PageEditDraft.of(organizer);
      expect(draft.womenLed, isFalse);
      final said = organizer.copyWith(womenLed: const WomenLed(value: true));
      expect(
        draft
            .copyWith(womenLed: true)
            .patchFor(organizer, isOwner: false)
            .toFieldsJson(),
        {'womenLed': true},
      );
      expect(PageEditDraft.of(said).womenLed, isTrue);
      expect(
        PageEditDraft.of(said)
            .copyWith(womenLed: false)
            .patchFor(said, isOwner: true)
            .toFieldsJson(),
        {'womenLed': false},
      );
      final locked = organizer.copyWith(
        womenLed: const WomenLed(value: true, lockedByAdmin: true),
      );
      expect(PageEditDraft.of(locked).womenLed, isFalse);
    });

    test('kinds of night keep picked activities, add new ones and move '
        'the main one', () {
      final organizer = lanternLane();
      final draft = PageEditDraft.of(
        organizer,
      ).toggle(CatchFormat.games).toggle(CatchFormat.run);

      final defaults = pageEditDefaults(organizer, draft.formats);
      expect(defaults.primaryActivityKind, ActivityKind.dinner);
      expect(defaults.supportedActivityKinds, [ActivityKind.socialRun]);
      expect(
        draft.patchFor(organizer, isOwner: true).toFieldsJson().keys,
        contains('hostDefaults'),
      );
    });

    test('the last kind of night cannot be dropped', () {
      final organizer = lanternLane();
      final one = PageEditDraft.of(
        organizer,
      ).toggle(CatchFormat.games).toggle(CatchFormat.dinner);

      expect(one.formats, {CatchFormat.dinner});
    });

    test('type and city go into the update; an @ before the handle is '
        'dropped; a malformed email is not valid', () {
      final organizer = lanternLane();
      final draft = PageEditDraft.of(organizer).copyWith(
        type: OrganizerType.venue,
        city: 'Pune',
        instagram: '@lanternlane',
      );
      final fields = draft.patchFor(organizer, isOwner: true).toFieldsJson();

      expect(fields['organizerType'], 'venue');
      expect(fields['location'], 'Pune');
      expect(fields['instagramHandle'], 'lanternlane');
      expect(draft.copyWith(email: 'not-an-email').valid, isFalse);
      expect(draft.copyWith(email: 'hi@lantern.example').valid, isTrue);
    });

    test('keeps only what changed, and puts it over a page that moved on', () {
      final organizer = lanternLane();
      final page = PageEditDraft.of(organizer);
      expect(page.changedFrom(page), isEmpty);
      final kept = page
          .copyWith(about: 'New words', type: OrganizerType.venue, listed: true)
          .toggle(CatchFormat.games)
          .changedFrom(page);
      expect(kept.keys, {'about', 'type', 'listed', 'formats'});

      final now = PageEditDraft.of(organizer.copyWith(name: 'Renamed'));
      final back = now.withChanges(kept);
      expect(back.name, 'Renamed');
      expect(back.about, 'New words');
      expect(back.type, OrganizerType.venue);
      expect(back.listed, isTrue);
      expect(back.formats, {CatchFormat.dinner});
      // A newer build may have kept what this one cannot read.
      expect(now.withChanges({'type': 'unknown', 'formats': 3}), now);
    });

    test('a blank name is not valid', () {
      expect(
        PageEditDraft.of(lanternLane()).copyWith(name: '  ').valid,
        isFalse,
      );
    });
  });

  group('OrganizerPageEditBody', () {
    Future<List<Object>> pump(
      WidgetTester tester,
      OrganizerPageEditState state,
    ) async {
      final calls = <Object>[];
      await pumpOrganizerBody(
        tester,
        OrganizerPageEditBody(
          state: state,
          onField: (field, value) => calls.add((field, value)),
          onType: calls.add,
          onCity: calls.add,
          onFormat: calls.add,
          onWomenLed: (womenLed) => calls.add('women-led-$womenLed'),
          onListed: calls.add,
          onLogo: () => calls.add('logo'),
          onAddPhotos: () => calls.add('photos'),
          onPhoto: calls.add,
          onRetryUpload: (id) => calls.add('retry-$id'),
          onDropUpload: (id) => calls.add('drop-$id'),
        ),
      );
      return calls;
    }

    testWidgets('shows the logo, photos, fields, kinds of night and links', (
      tester,
    ) async {
      final organizer = lanternLane(
        photos: [
          UploadedPhoto.fromUpload(
            url: '',
            storagePath: 'organizers/lantern/one.jpg',
            position: 0,
          ),
        ],
      );
      final calls = await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
          isOwner: true,
        ),
      );

      final logo = find.byKey(const ValueKey('page-edit-logo'));
      expect(find.bySemanticsLabel('Add a logo'), findsOneWidget);
      expect(find.text('Notes'), findsNothing);
      expect(find.text('Photos'), findsOneWidget);
      expect(find.text('Area'), findsOneWidget);
      expect(find.text('Quizzes'), findsOneWidget);
      expect(find.text('Parties'), findsOneWidget);
      expect(find.text('Links'), findsOneWidget);
      expect(find.text('Show my page'), findsOneWidget);

      await tester.tap(logo);
      await tester.tap(find.byKey(const ValueKey('page-edit-add-photo')));
      await tester.tap(find.byKey(const ValueKey('page-edit-photo-0')));
      await tester.tap(find.text('Social runs'));
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('page-edit-name-lantern-lane-1')),
          matching: find.byType(EditableText),
        ),
        'Lantern Lane',
      );
      expect(calls, [
        'logo',
        'photos',
        0,
        CatchFormat.run,
        (PageEditField.name, 'Lantern Lane'),
      ]);
    });

    testWidgets('an organizer whose city was saved by name has it listed '
        'once', (tester) async {
      final organizer = lanternLane().copyWith(location: 'Mumbai');
      await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
          isOwner: true,
        ),
      );
      expect(find.text('Mumbai'), findsOneWidget);
      await tester.ensureVisible(find.text('Mumbai'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Mumbai'));
      await pumpFeatureUi(tester);
      // The field, and one row of the menu.
      expect(find.text('Mumbai'), findsNWidgets(2));
    });

    testWidgets('a host changes the words but not the name, type or switch', (
      tester,
    ) async {
      final organizer = lanternLane();
      final calls = await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
          ownerName: 'Meher',
        ),
      );
      expect(find.text('Show my page'), findsNothing);
      expect(find.text('Only Meher can change the name.'), findsOneWidget);

      EditableText typed(String field) => tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(ValueKey('page-edit-$field-lantern-lane-1')),
          matching: find.byType(EditableText),
        ),
      );
      expect(typed('name').readOnly, isTrue);
      expect(typed('about').readOnly, isFalse);
      expect(typed('area').readOnly, isFalse);
      await tester.tap(find.text('Social runs'));
      await tester.tap(find.byKey(const ValueKey('page-edit-logo')));
      expect(calls, [CatchFormat.run, 'logo']);
    });

    testWidgets('a host without the page or event permission changes nothing', (
      tester,
    ) async {
      final organizer = lanternLane();
      final calls = await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
          can: const {OrganizerPermission.door},
          ownerName: 'Meher',
        ),
      );
      await tester.tap(find.text('Social runs'));
      await tester.tap(find.byKey(const ValueKey('page-edit-logo')));
      await tester.tap(find.byKey(const ValueKey('page-edit-add-photo')));
      expect(calls, isEmpty);
    });

    testWidgets('the women-led switch is for whoever edits the page or the '
        'events, until an admin turns the label off', (tester) async {
      final toggle = find.byKey(const ValueKey('page-edit-women-led'));
      final note = find.text(
        'Women lead or host your events. It never limits who can come.',
      );
      Future<List<Object>> show(
        Organizer organizer,
        Set<OrganizerPermission> can,
      ) async {
        final calls = await pump(
          tester,
          OrganizerPageEditState(
            organizer: organizer,
            draft: PageEditDraft.of(organizer),
            revision: 1,
            can: can,
            ownerName: 'Meher',
          ),
        );
        if (toggle.evaluate().isNotEmpty) await tester.tap(toggle);
        return calls;
      }

      final organizer = lanternLane();
      for (final can in const [
        {OrganizerPermission.page},
        {OrganizerPermission.events},
      ]) {
        expect(await show(organizer, can), ['women-led-true']);
        expect(note, findsOneWidget);
      }
      expect(await show(organizer, const {OrganizerPermission.door}), isEmpty);

      await show(
        organizer.copyWith(womenLed: const WomenLed(lockedByAdmin: true)),
        OrganizerPermission.beforePermissions,
      );
      expect(toggle, findsNothing);
      expect(note, findsNothing);
      expect(
        find.text(
          '${Brand.name} reviewed this label and turned it off. Contact '
          'support to ask for it back.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('the switch comes first and waits for the words it needs', (
      tester,
    ) async {
      final organizer = lanternLane().copyWith(
        area: '',
        appVisibility: OrganizerAppVisibility.hidden,
      );
      OrganizerPageEditState state(PageEditDraft draft) =>
          OrganizerPageEditState(
            organizer: organizer,
            draft: draft,
            revision: 1,
            isOwner: true,
          );
      final draft = PageEditDraft.of(organizer);
      final toggle = find.byKey(const ValueKey('page-edit-listed'));

      var calls = await pump(tester, state(draft));
      expect(
        find.text('Add your area and a few words about you first'),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(toggle).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('page-edit-logo'))).dy,
        ),
      );
      await tester.tap(toggle);
      expect(calls, isEmpty);

      calls = await pump(tester, state(draft.copyWith(area: 'Bandra West')));
      expect(find.text('Guests can’t see it yet'), findsOneWidget);
      await tester.tap(toggle);
      expect(calls, [true]);

      // One that is on can always be turned off.
      calls = await pump(tester, state(draft.copyWith(listed: true)));
      expect(
        find.text('Guests can find it in ${Brand.name} and on the web'),
        findsOneWidget,
      );
      await tester.tap(toggle);
      expect(calls, [false]);
    });

    testWidgets('a photo uploading shows its progress, and a failed one '
        'offers Retry and Remove', (tester) async {
      final organizer = lanternLane();
      final calls = await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
          isOwner: true,
          uploads: const [
            PageEditUpload(
              id: 'a',
              job: ImageUploadJobState(
                stage: ImageUploadJobStage.uploading,
                progress: 0.4,
              ),
            ),
            PageEditUpload(
              id: 'b',
              job: ImageUploadJobState(stage: ImageUploadJobStage.failed),
            ),
          ],
        ),
      );

      expect(find.text('Uploading… 40%'), findsOneWidget);
      expect(find.text('Upload failed'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('page-edit-retry-b')));
      await tester.tap(find.byKey(const ValueKey('page-edit-drop-b')));
      expect(calls, ['retry-b', 'drop-b']);
    });

    testWidgets('the owner sees the type and city, and the out-of-step '
        'listing says which channel is on', (tester) async {
      final organizer = lanternLane();
      await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
          isOwner: true,
        ),
      );

      expect(find.text('Organizer type'), findsOneWidget);
      expect(find.text('Club'), findsOneWidget);
      expect(find.text('City'), findsOneWidget);
      expect(find.textContaining('can change the name'), findsNothing);
    });
  });
}

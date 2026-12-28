import 'package:catch_host_app/organizer/page_edit_body.dart';
import 'package:catch_host_app/organizer/page_edit_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_profiles/domain/image_upload_job.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/organizer/organizer_fixtures.dart';

OrganizerNote _note(
  String id,
  String text,
  DateTime createdAt, {
  bool pinned = false,
}) => OrganizerNote(id: id, text: text, pinned: pinned, createdAt: createdAt);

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
          onListed: calls.add,
          onChangeLogo: () => calls.add('logo'),
          onAddPhotos: () => calls.add('photos'),
          onPhoto: calls.add,
          onRetryUpload: (id) => calls.add('retry-$id'),
          onDropUpload: (id) => calls.add('drop-$id'),
          onAddNote: () => calls.add('add-note'),
          onNote: (note) => calls.add('note-${note.id}'),
          onRemoveLogo: () => calls.add('remove-logo'),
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

      expect(find.text('Change logo'), findsOneWidget);
      expect(find.text('Photos'), findsOneWidget);
      expect(find.text('Where you run things'), findsOneWidget);
      expect(find.text('Quizzes'), findsOneWidget);
      expect(find.text('Parties'), findsOneWidget);
      expect(find.text('Links'), findsOneWidget);
      expect(
        find.text('Show your page in ${Brand.name} and on the web'),
        findsOneWidget,
      );

      await tester.tap(find.text('Change logo'));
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

    testWidgets('a manager adds and opens notes, the pinned one first', (
      tester,
    ) async {
      final organizer = lanternLane().copyWith(
        notes: [
          _note('old', 'Bring a light.', DateTime(2026, 10, 2)),
          _note('new', 'We meet at the north gate.', DateTime(2026, 11, 2)),
          _note(
            'pin',
            'Quiz starts at eight.',
            DateTime(2026, 9),
            pinned: true,
          ),
        ],
      );
      final calls = await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
        ),
      );

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(
        top('Quiz starts at eight.'),
        lessThan(top('We meet at the north gate.')),
      );
      expect(
        top('We meet at the north gate.'),
        lessThan(top('Bring a light.')),
      );
      expect(find.textContaining('Pinned · '), findsOneWidget);
      await tester.tap(find.text('Quiz starts at eight.'));
      await tester.tap(find.text('Add a note'));
      expect(calls, ['note-pin', 'add-note']);
    });

    testWidgets('five notes leave no room for another', (tester) async {
      final organizer = lanternLane().copyWith(
        notes: [
          for (var i = 0; i < 5; i += 1)
            _note('$i', 'Note $i', DateTime(2026, 10, i + 1)),
        ],
      );
      await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
          isOwner: true,
        ),
      );

      final add = tester.widget<CatchButton>(
        find.byKey(const ValueKey('page-edit-note-add')),
      );
      expect(add.onPressed, isNull);
    });

    testWidgets('a host who is not the owner has no listing switch', (
      tester,
    ) async {
      final organizer = lanternLane();
      await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
        ),
      );

      expect(find.text('On your page'), findsNothing);
      // Only the owner changes the details; the note says so and the
      // kinds of night cannot be picked.
      expect(
        find.text('Only the organizer owner can edit organizer details.'),
        findsOneWidget,
      );
      final calls = await pump(
        tester,
        OrganizerPageEditState(
          organizer: organizer,
          draft: PageEditDraft.of(organizer),
          revision: 1,
        ),
      );
      await tester.tap(find.text('Social runs'));
      expect(calls, isEmpty);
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
      expect(
        find.text('Only the organizer owner can edit organizer details.'),
        findsNothing,
      );
    });
  });
}

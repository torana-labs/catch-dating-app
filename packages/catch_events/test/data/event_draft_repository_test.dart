import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('EventDraftRepository', () {
    late EventDraftRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repo = EventDraftRepository(ErrorLogger());
    });

    EventDraft buildDraft({
      String id = 'draft-1',
      String organizerId = 'club-1',
      DateTime? savedAt,
      String? distance,
      String? meetingPoint,
    }) {
      return EventDraft(
        id: id,
        organizerId: organizerId,
        savedAt: savedAt ?? DateTime.now(),
        distance: distance,
        meetingPoint: meetingPoint,
      );
    }

    group('loadDrafts', () {
      test('returns empty list when no drafts exist', () async {
        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts, isEmpty);
      });

      test(
        'drafts left for more than 90 days are filtered out and removed',
        () async {
          final oldDraft = EventDraft(
            id: 'old-1',
            organizerId: 'club-1',
            savedAt: DateTime.now().subtract(const Duration(days: 91)),
            distance: '5',
          );
          await repo.saveDraft(userId: 'user-1', draft: oldDraft);

          final drafts = await repo.loadDrafts(
            organizerId: 'club-1',
            userId: 'user-1',
          );
          expect(drafts, isEmpty);
        },
      );

      test('a draft left for weeks is still there', () async {
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(
            savedAt: DateTime.now().subtract(const Duration(days: 60)),
            distance: '5',
          ),
        );

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts.single.id, 'draft-1');
      });

      test('corrupted JSON returns empty list', () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('event_drafts_club-1_user-1', '{invalid');

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts, isEmpty);
      });
    });

    group('saveDraft / loadDrafts', () {
      test('save then load returns the same draft', () async {
        final draft = buildDraft(distance: '5');
        await repo.saveDraft(userId: 'user-1', draft: draft);

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts.length, 1);
        expect(drafts.first.id, 'draft-1');
        expect(drafts.first.distance, '5');
      });

      test('save with same ID updates instead of duplicating', () async {
        final draft1 = buildDraft(distance: '5');
        await repo.saveDraft(userId: 'user-1', draft: draft1);

        final draft2 = buildDraft(distance: '10', meetingPoint: 'Park');
        await repo.saveDraft(userId: 'user-1', draft: draft2);

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts.length, 1);
        expect(drafts.first.distance, '10');
        expect(drafts.first.meetingPoint, 'Park');
      });

      test('sorted by savedAt descending (newest first)', () async {
        final now = DateTime.now();
        final old = buildDraft(
          id: 'old',
          savedAt: now.subtract(const Duration(days: 2)),
          distance: '5',
        );
        final newer = buildDraft(
          id: 'new',
          savedAt: now.subtract(const Duration(days: 1)),
          distance: '10',
        );
        await repo.saveDraft(userId: 'user-1', draft: old);
        await repo.saveDraft(userId: 'user-1', draft: newer);

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts.length, 2);
        expect(drafts[0].id, 'new');
        expect(drafts[1].id, 'old');
      });

      test('evicts the oldest past 20 drafts', () async {
        final now = DateTime.now();
        for (var i = 0; i < 22; i++) {
          await repo.saveDraft(
            userId: 'user-1',
            draft: buildDraft(
              id: 'draft-$i',
              savedAt: now.subtract(Duration(days: 21 - i)),
              distance: '$i',
            ),
          );
        }

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts.length, 20);
        final ids = drafts.map((d) => d.id).toList();
        expect(ids, contains('draft-21'));
        expect(ids, contains('draft-2'));
        expect(ids, isNot(contains('draft-1')));
        expect(ids, isNot(contains('draft-0')));
      });
    });

    group('deleteDraft', () {
      test('removes the specified draft, leaves others', () async {
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-1'),
        );
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-2'),
        );

        await repo.deleteDraft(
          organizerId: 'club-1',
          userId: 'user-1',
          draftId: 'd-1',
        );

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts.length, 1);
        expect(drafts.first.id, 'd-2');
      });

      test('does nothing when draft not found', () async {
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-1'),
        );
        await repo.deleteDraft(
          organizerId: 'club-1',
          userId: 'user-1',
          draftId: 'nonexistent',
        );

        final drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        expect(drafts.length, 1);
      });
    });

    group('watchDrafts', () {
      test('gives the drafts now and after each save and delete', () async {
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-1', distance: '5'),
        );
        final seen = <List<String>>[];
        final subscription = repo
            .watchDrafts(organizerId: 'club-1', userId: 'user-1')
            .listen((drafts) => seen.add([for (final d in drafts) d.id]));
        await pumpEventQueue();

        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(
            id: 'd-2',
            distance: '6',
            savedAt: DateTime.now().add(const Duration(minutes: 1)),
          ),
        );
        await pumpEventQueue();
        // Another organizer's draft says nothing here.
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-3', organizerId: 'club-2', distance: '7'),
        );
        await pumpEventQueue();
        await repo.deleteDraft(
          organizerId: 'club-1',
          userId: 'user-1',
          draftId: 'd-1',
        );
        await pumpEventQueue();
        await subscription.cancel();

        expect(seen, [
          ['d-1'],
          ['d-2', 'd-1'],
          ['d-2'],
        ]);
      });
    });

    group('isolation', () {
      test('different organizerIds produce isolated lists', () async {
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-1'),
        );
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-2', organizerId: 'club-2'),
        );

        final organizer1Drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        final organizer2Drafts = await repo.loadDrafts(
          organizerId: 'club-2',
          userId: 'user-1',
        );
        expect(organizer1Drafts.length, 1);
        expect(organizer2Drafts.length, 1);
        expect(organizer1Drafts.first.id, 'd-1');
        expect(organizer2Drafts.first.id, 'd-2');
      });

      test('different userIds produce isolated lists', () async {
        await repo.saveDraft(
          userId: 'user-1',
          draft: buildDraft(id: 'd-1'),
        );
        await repo.saveDraft(
          userId: 'user-2',
          draft: buildDraft(id: 'd-2'),
        );

        final user1Drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-1',
        );
        final user2Drafts = await repo.loadDrafts(
          organizerId: 'club-1',
          userId: 'user-2',
        );
        expect(user1Drafts.length, 1);
        expect(user2Drafts.length, 1);
        expect(user1Drafts.first.id, 'd-1');
        expect(user2Drafts.first.id, 'd-2');
      });
    });
  });
}

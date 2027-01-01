import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 5, 21, 9);
  EventDraft draft({String? name, String? price, String? notes}) => EventDraft(
    id: 'edit-event-1',
    organizerId: 'org-1',
    savedAt: now,
    name: name ?? 'Seafront run',
    price: price ?? '100',
    description: notes ?? 'Bring water',
  );
  EventEdit edit({
    String eventId = 'event-1',
    DateTime? savedAt,
    EventDraft? after,
    List<UploadedPhoto>? photosAfter,
  }) => EventEdit(
    eventId: eventId,
    organizerId: 'org-1',
    savedAt: savedAt ?? now,
    before: draft(),
    after: after ?? draft(name: 'Monsoon run'),
    photosAfter: photosAfter,
  );

  group('EventEditRepository', () {
    late EventEditRepository edits;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      edits = EventEditRepository(ErrorLogger(), now: () => now);
    });

    Future<Map<String, EventEdit>> read({String uid = 'host-1'}) =>
        edits.watch(organizerId: 'org-1', userId: uid).first;

    test('keeps an edit for its host only, photos included', () async {
      final photo = UploadedPhoto(
        id: 'photo-1',
        url: 'https://example.com/a.jpg',
        storagePath: 'events/event-1/a.jpg',
        position: 0,
        createdAt: now,
        updatedAt: now,
      );
      await edits.save(
        userId: 'host-1',
        edit: edit(photosAfter: [photo]),
      );
      final kept = (await read())['event-1']!;
      expect(kept.changed, {EventEditField.name, EventEditField.photos});
      expect(kept.photosAfter, [photo]);
      expect(await read(uid: 'host-2'), isEmpty);
    });

    test('a save started before a removal never comes back', () async {
      final saving = edits.save(userId: 'host-1', edit: edit());
      final removing = edits.remove(
        organizerId: 'org-1',
        userId: 'host-1',
        eventId: 'event-1',
      );
      await Future.wait([saving, removing]);
      expect(await read(), isEmpty);
    });

    test('says so when one is saved, and forgets old ones', () async {
      await edits.save(
        userId: 'host-1',
        edit: edit(savedAt: now.subtract(const Duration(days: 91))),
      );
      final seen = edits
          .watch(organizerId: 'org-1', userId: 'host-1')
          .map((edits) => edits.keys.toList());
      final expected = expectLater(
        seen,
        emitsInOrder([
          isEmpty,
          ['event-2'],
        ]),
      );
      await Future<void>.value();
      await edits.save(
        userId: 'host-1',
        edit: edit(eventId: 'event-2'),
      );
      await expected;
    });

    test('one it cannot read never hides the rest', () async {
      await edits.save(userId: 'host-1', edit: edit());
      final prefs = await SharedPreferences.getInstance();
      const key = 'event_edits_org-1_host-1';
      final saved = prefs.getString(key)!;
      await prefs.setString(key, '[{"eventId": 4},${saved.substring(1)}');
      expect((await read()).keys, ['event-1']);
    });
  });

  test('changes go over the event as it is now, and locked ones stay out', () {
    final mine = edit(
      after: draft(name: 'Monsoon run', price: '250'),
    );
    final over = mine.over(
      now: draft(notes: 'Bring a towel'),
      photos: const [],
      locked: (field) => field.locks,
    );
    expect(over.changed, {EventEditField.name});
    expect(over.after.description, 'Bring a towel');
    expect(over.after.price, '100');
  });

  test('an empty field and one never filled in are the same', () {
    expect(
      EventEdit(
        eventId: 'event-1',
        organizerId: 'org-1',
        savedAt: now,
        before: draft(),
        after: draft().copyWith(locationDetails: '  '),
      ).changed,
      isEmpty,
    );
  });
}

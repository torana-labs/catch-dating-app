import 'package:catch_events/data/event_callable_adapters.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/women_led.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('published edits carry the revision from the loaded event', () {
    final event = buildEvent().copyWith(setupRevision: 7);
    expect(
      updateEventCallableRequestFromEvent(event).toJson(),
      containsPair('expectedSetupRevision', 7),
    );
    expect(
      updateEventCallableRequestFromEvent(buildEvent(id: 'legacy')).toJson(),
      isNot(contains('expectedSetupRevision')),
    );
  });

  test('women-led goes out only when the host changed it', () {
    Map<String, Object?> fields(WomenLed? womenLed, {bool changed = true}) =>
        updateEventCallableRequestFromEvent(
              buildEvent().copyWith(womenLed: womenLed),
              includeWomenLed: changed,
            ).toJson()['fields']!
            as Map<String, Object?>;
    expect(
      fields(const WomenLed(value: true)),
      containsPair('womenLed', isTrue),
    );
    // Null follows the organizer again.
    expect(fields(const WomenLed()), containsPair('womenLed', null));
    expect(
      fields(const WomenLed(value: true), changed: false),
      isNot(contains('womenLed')),
    );
  });

  group('photos', () {
    final photo = UploadedPhoto.fromUpload(
      url: 'https://example.test/a.jpg',
      storagePath: 'events/event-1/media/a/original.jpg',
      position: 0,
      now: DateTime(2026),
    );
    Map<String, Object?> fields(Event event) =>
        updateEventCallableRequestFromEvent(event).toJson()['fields']!
            as Map<String, Object?>;

    test('go out with times a Function call can carry', () {
      final sent = fields(
        buildEvent().copyWith(eventPhotos: [photo], photoUrl: photo.url),
      )['eventPhotos']!;
      final json = (sent as List).single as Map;
      expect(json['url'], photo.url);
      expect(json['createdAt'], isNot(isA<Timestamp>()));
      expect(json['createdAt'], contains('_seconds'));
      expect(json['updatedAt'], contains('_seconds'));
    });

    test('taking the last one off sends an empty list', () {
      final sent = fields(
        buildEvent().copyWith(eventPhotos: const [], photoUrl: null),
      );
      expect(sent['eventPhotos'], isEmpty);
      expect(sent, containsPair('photoUrl', null));
    });

    test('a cover without a photo list is left alone', () {
      final sent = fields(
        buildEvent().copyWith(
          eventPhotos: const [],
          photoUrl: 'https://example.test/cover.jpg',
        ),
      );
      expect(sent, isNot(contains('eventPhotos')));
    });
  });
}

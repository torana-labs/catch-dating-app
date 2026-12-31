import 'dart:convert';

import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

/// What a published event's editor can change, by the form fields behind it.
enum EventEditField {
  name(['name'], guestsHear: true),
  photos([]),
  description(['description']),
  when(
    ['eventLocalDate', 'eventLocalStartTime', 'durationMinutes'],
    locks: true,
    guestsHear: true,
  ),
  place([
    'meetingPoint',
    'meetingLocationAddress',
    'meetingLocationPlaceId',
    'startingPointLat',
    'startingPointLng',
  ], guestsHear: true),
  directions(['locationDetails'], guestsHear: true),
  distance(['distance']),
  pace(['paceName']),
  route(['routePlan'], guestsHear: true),
  plan(['itinerary'], guestsHear: true),
  included(['included'], guestsHear: true),
  accessibility(['accessibility'], guestsHear: true),
  womenLed(['womenLed']),
  price([
    'price',
    'fillPricingEnabled',
    'fillPricingStep',
    'fillPricingPlaces',
    'fillPricingMax',
  ], locks: true),
  capacity(['capacity'], locks: true),
  admission([
    'admissionPreset',
    'inviteCode',
    'minAge',
    'maxAge',
    'maxMen',
    'maxWomen',
    'dynamicPricingEnabled',
    'dynamicPricingStep',
    'dynamicPricingMax',
  ], locks: true),
  cancellation(['cancellationPolicy'], locks: true);

  const EventEditField(
    this.keys, {
    this.locks = false,
    this.guestsHear = false,
  });

  /// The [EventDraft] fields it is made of.
  final List<String> keys;

  /// It can no longer change once someone has booked.
  final bool locks;

  /// Publishing it tells everyone booked or waiting, as the server decides in
  /// `eventPlanChangeFields`.
  final bool guestsHear;
}

/// Changes to a published event that are kept on this phone until the host
/// publishes them. Guests see the event as it was.
@immutable
class EventEdit {
  const EventEdit({
    required this.eventId,
    required this.organizerId,
    required this.savedAt,
    required this.before,
    required this.after,
    this.photosBefore = const <UploadedPhoto>[],
    this.photosAfter,
  });

  factory EventEdit.fromJson(Map<String, dynamic> json) {
    List<UploadedPhoto> photos(Object? value) => [
      for (final photo in value as List? ?? const <Object?>[])
        UploadedPhoto.fromJson(Map<String, dynamic>.from(photo! as Map)),
    ];
    return EventEdit(
      eventId: json['eventId'] as String,
      organizerId: json['organizerId'] as String,
      savedAt: DateTime.parse(json['savedAt'] as String),
      before: EventDraft.fromJson(
        Map<String, dynamic>.from(json['before'] as Map),
      ),
      after: EventDraft.fromJson(
        Map<String, dynamic>.from(json['after'] as Map),
      ),
      photosBefore: photos(json['photosBefore']),
      photosAfter: json['photosAfter'] == null
          ? null
          : photos(json['photosAfter']),
    );
  }

  final String eventId;
  final String organizerId;
  final DateTime savedAt;

  /// The event's form as it was when the changes began, and as it is now.
  final EventDraft before;
  final EventDraft after;
  final List<UploadedPhoto> photosBefore;

  /// Null while the photos are as they were.
  final List<UploadedPhoto>? photosAfter;

  /// What has changed, in the order the form shows it.
  Set<EventEditField> get changed {
    final before = _plain(this.before);
    final after = _plain(this.after);
    return {
      for (final field in EventEditField.values)
        if (field == EventEditField.photos
            ? photosAfter != null &&
                  !const ListEquality<String>().equals(
                    [for (final photo in photosBefore) photo.url],
                    [for (final photo in photosAfter!) photo.url],
                  )
            : field.keys.any((key) => !_same(before[key], after[key])))
          field,
    };
  }

  /// These changes over the event as it is now: what a teammate changed
  /// meanwhile stays, and so does everything [locked]. The host's own change
  /// wins where both changed the same thing.
  EventEdit over({
    required EventDraft now,
    required List<UploadedPhoto> photos,
    required bool Function(EventEditField field) locked,
  }) {
    final kept = {
      for (final field in changed)
        if (!locked(field)) field,
    };
    final mine = _plain(after);
    return EventEdit(
      eventId: eventId,
      organizerId: organizerId,
      savedAt: savedAt,
      before: now,
      after: EventDraft.fromJson({
        ..._plain(now),
        for (final field in kept)
          for (final key in field.keys) key: mine[key],
      }),
      photosBefore: photos,
      photosAfter: kept.contains(EventEditField.photos) ? photosAfter : null,
    );
  }

  Map<String, Object?> toJson() {
    List<Object?> photos(List<UploadedPhoto> photos) => [
      for (final photo in photos)
        {
          ...photo.toJson(),
          'createdAt': photo.createdAt.millisecondsSinceEpoch,
          'updatedAt': photo.updatedAt.millisecondsSinceEpoch,
        },
    ];
    return {
      'eventId': eventId,
      'organizerId': organizerId,
      'savedAt': savedAt.toIso8601String(),
      'before': _plain(before),
      'after': _plain(after),
      'photosBefore': photos(photosBefore),
      if (photosAfter case final after?) 'photosAfter': photos(after),
    };
  }

  static Map<String, dynamic> _plain(EventDraft draft) =>
      jsonDecode(jsonEncode(draft.toJson())) as Map<String, dynamic>;

  /// An empty field and one never filled in are the same to a host.
  static bool _same(Object? before, Object? after) {
    Object? plain(Object? value) => value is String && value.trim().isEmpty
        ? null
        : value is String
        ? value.trim()
        : value;
    return const DeepCollectionEquality().equals(plain(before), plain(after));
  }
}

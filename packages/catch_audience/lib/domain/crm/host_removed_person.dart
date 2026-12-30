import 'package:catch_audience/domain/crm/crm_response_fields.dart';

/// Someone a manager removed from People, with what restoring them needs.
class HostRemovedPerson {
  const HostRemovedPerson({
    required this.contactId,
    required this.displayName,
    required this.removedAt,
    required this.revision,
  });

  factory HostRemovedPerson.fromMap(Map<Object?, Object?> map) =>
      HostRemovedPerson(
        contactId: crmRequiredString(map, 'contactId'),
        displayName: crmNullableString(map['displayName']),
        removedAt: crmRequiredDateTimeFromMillis(map, 'removedAtMillis'),
        revision: crmRequiredInt(map, 'revision'),
      );

  final String contactId;

  /// Null when the record has no name.
  final String? displayName;
  final DateTime removedAt;
  final int revision;
}

/// The people removed from an organizer's People, latest first.
class HostRemovedPeople {
  const HostRemovedPeople({required this.people, required this.truncated});

  factory HostRemovedPeople.fromCallableData(Object? data) {
    final map = crmRequiredMap(data, 'removed people');
    return HostRemovedPeople(
      people: List.unmodifiable(
        crmMapList(
          map['people'],
          'removed people',
        ).map(HostRemovedPerson.fromMap),
      ),
      truncated: crmRequiredBool(map, 'truncated'),
    );
  }

  final List<HostRemovedPerson> people;

  /// More people were removed than the list holds.
  final bool truncated;
}

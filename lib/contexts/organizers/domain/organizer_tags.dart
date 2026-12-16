import 'package:catch_platform/cache/cache_tags.dart';

/// Organizer reads a write can make stale.
abstract final class OrganizerTags {
  /// One event's door team: the staff grants that granting or revoking
  /// access changes.
  static CacheTag eventStaff(String eventId) => _EventStaffTag(eventId);
}

final class _EventStaffTag extends CacheTag {
  const _EventStaffTag(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

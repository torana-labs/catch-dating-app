import 'package:catch_platform/cache/cache_tags.dart';

/// Event-day reads a write can make stale. The manager's reads are
/// listeners and need none; a group's staff read through a function.
abstract final class LiveTags {
  /// The signed-in staff member's own groups at one event.
  static CacheTag groupDuties(String eventId) => _GroupDutiesTag(eventId);

  /// Whether one event's big screen link is on, and the link.
  static CacheTag screenLink(String eventId) => _ScreenLinkTag(eventId);
}

final class _ScreenLinkTag extends CacheTag {
  const _ScreenLinkTag(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

final class _GroupDutiesTag extends CacheTag {
  const _GroupDutiesTag(this.eventId);

  final String eventId;

  @override
  List<Object?> get props => [eventId];
}

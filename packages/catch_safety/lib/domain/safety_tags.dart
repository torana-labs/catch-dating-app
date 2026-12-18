import 'package:catch_platform/cache/cache_tags.dart';

/// Safety reads a write can make stale.
abstract final class SafetyTags {
  /// The guests one organizer has stopped from booking, which blocking a
  /// guest or letting them back changes.
  static CacheTag guestBlocks(String organizerId) =>
      _GuestBlocksTag(organizerId);
}

final class _GuestBlocksTag extends CacheTag {
  const _GuestBlocksTag(this.organizerId);

  final String organizerId;

  @override
  List<Object?> get props => [organizerId];
}

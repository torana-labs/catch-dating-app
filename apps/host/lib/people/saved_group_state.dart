import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:flutter/foundation.dart';

/// Where a saved group is: still reading, ready to edit (or new), or unable
/// to read it.
enum HostSavedGroupStatus { loading, ready, error }

/// One person a hand-picked group lists: the chosen contact id and, while
/// the contact is in the directory, its name. No name means the contact was
/// merged into another, removed or hidden.
typedef HostSavedGroupMember = ({String contactId, String? displayName});

/// One filter rule of a group: the segments and the tags it asks for. Any
/// one tag is enough; segments combine as [HostAudienceFilterGroup] says.
typedef HostSavedGroupFilterRule = ({
  Set<HostAudienceSegment> segments,
  Set<String> tagIds,
});

/// A saved group and who it holds now.
@immutable
class HostSavedGroupState {
  const HostSavedGroupState({
    required this.status,
    this.audience,
    this.preview,
    this.previewFailed = false,
    this.eventTitle,
    this.tagLabels,
    this.members,
    this.membersFailed = false,
    this.moreMembers = false,
    this.loadingMore = false,
    this.error,
  });

  const HostSavedGroupState.loading()
    : this(status: HostSavedGroupStatus.loading);

  /// A group that is not saved yet.
  const HostSavedGroupState.creating()
    : this(status: HostSavedGroupStatus.ready);

  final HostSavedGroupStatus status;

  /// The saved group; null while creating one.
  final HostSavedAudience? audience;

  /// Who the group holds at its current revision; null while counting.
  final HostSavedAudiencePreview? preview;

  /// The count could not be read.
  final bool previewFailed;

  /// A hand-picked group's people read so far, in the order chosen; null
  /// while the first page is read, and for a group made of rules.
  final List<HostSavedGroupMember>? members;

  /// A page of the group's people could not be read.
  final bool membersFailed;

  /// The group has people past the pages read.
  final bool moreMembers;

  /// The next page of people is on its way.
  final bool loadingMore;

  /// The event a Went to rule names, when the events read has it.
  final String? eventTitle;

  /// The organizer's tags by id; null until read, or when no rule names one.
  final Map<String, String>? tagLabels;
  final Object? error;

  HostSavedAudienceDefinition? get definition => audience?.definition;

  /// The group is a hand-picked list, not rules.
  bool get handPicked => definition?.isStatic ?? false;

  /// At least N nights, from the attendance rule.
  int? get atLeast {
    for (final rule in definition?.predicates ?? const []) {
      if (rule case HostSavedAudienceAttendanceCount(
        operator: HostSavedAudienceAttendanceOperator.atLeast,
        :final eventCount,
      )) {
        return eventCount;
      }
    }
    return null;
  }

  /// In the last N days, from the last-seen rule.
  int? get withinDays {
    for (final rule in definition?.predicates ?? const []) {
      if (rule case HostSavedAudienceLastSeenWithinDays(:final days)) {
        return days;
      }
    }
    return null;
  }

  /// The event a Went to rule names.
  String? get attendedEventId {
    for (final rule in definition?.predicates ?? const []) {
      if (rule case HostSavedAudienceAttendedEvent(:final eventId)) {
        return eventId;
      }
    }
    return null;
  }

  /// The rules made of filters and tags, as the People list's filters save
  /// them.
  List<HostSavedGroupFilterRule> get filterRules => [
    for (final rule in definition?.predicates ?? const [])
      ...switch (rule) {
        HostSavedAudienceDirectoryFilters(
          :final segments,
          :final manualTagIds,
        ) =>
          [(segments: segments, tagIds: manualTagIds)],
        HostSavedAudienceComputedSegment(:final segment) => [
          (segments: {segment}, tagIds: const <String>{}),
        ],
        HostSavedAudienceManualTag(:final manualTagId) => [
          (segments: const <HostAudienceSegment>{}, tagIds: {manualTagId}),
        ],
        _ => const <HostSavedGroupFilterRule>[],
      },
  ];

  /// Rules this screen shows no row for; Save keeps them as they are.
  int get otherRules => (definition?.predicates ?? const []).where((rule) {
    return switch (rule) {
      HostSavedAudienceAttendanceCount(
        operator: HostSavedAudienceAttendanceOperator.atLeast,
      ) ||
      HostSavedAudienceLastSeenWithinDays() ||
      HostSavedAudienceDirectoryFilters() ||
      HostSavedAudienceComputedSegment() ||
      HostSavedAudienceManualTag() ||
      HostSavedAudienceAttendedEvent() => false,
      _ => true,
    };
  }).length;
}

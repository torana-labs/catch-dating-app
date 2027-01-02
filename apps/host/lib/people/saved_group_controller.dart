import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'saved_group_controller.g.dart';

/// Who a saved group holds now: the existing preview command run on the
/// group's current revision, with the first few people.
@riverpod
Future<HostSavedAudiencePreview> hostSavedGroupPreview(
  Ref ref,
  String organizerId,
  String audienceId,
) async {
  final audience = await ref.watch(
    hostSavedAudienceDetailProvider(organizerId, audienceId).future,
  );
  return ref
      .watch(hostSavedAudienceRepositoryProvider)
      .previewSavedAudience(
        organizerId: organizerId,
        audience: audience,
        sampleLimit: HostSavedGroupCommands.sample,
      );
}

/// The people a group of rules holds past the cursor [after], the one that the
/// few shown with the count, or a page like this one, ended on.
@riverpod
Future<HostSavedAudiencePreview> hostSavedGroupPreviewPage(
  Ref ref,
  String organizerId,
  String audienceId,
  String after,
) async {
  final preview = await ref.watch(
    hostSavedGroupPreviewProvider(organizerId, audienceId).future,
  );
  return ref
      .watch(hostSavedAudienceRepositoryProvider)
      .previewSavedAudience(
        organizerId: organizerId,
        audience: preview.audience,
        sampleLimit: HostSavedGroupCommands.morePeople,
        cursor: after,
      );
}

/// One page of a hand-picked group's people: page [page] of the group's
/// chosen contact ids, [hostSavedGroupMemberPage] at a time, each with its
/// `hostContactSummaries` row, or no name when the contact has none (merged
/// into another contact, removed or hidden).
@riverpod
Stream<List<HostSavedGroupMember>> hostSavedGroupMembers(
  Ref ref,
  String organizerId,
  String audienceId,
  int page,
) async* {
  final audience = await ref.watch(
    hostSavedAudienceDetailProvider(organizerId, audienceId).future,
  );
  final ids = audience.definition.selectedContactIds
      .skip(page * hostSavedGroupMemberPage)
      .take(hostSavedGroupMemberPage)
      .toList(growable: false);
  yield* ref
      .watch(hostContactsRepositoryProvider)
      .watchContactSummaries(organizerId, ids)
      .map(
        (rows) => [
          for (final id in ids)
            (contactId: id, displayName: rows[id]?.contact.displayName),
        ],
      );
}

/// People a hand-picked group lists per page: one by-id read.
const int hostSavedGroupMemberPage = ReadLimitPolicy.multiIdChunk;

/// A saved group, composed from the group read, its preview and the
/// organizer's events (for a Went to rule's event) and tags (for a rule that
/// names some). No [audienceId] means
/// a new group. A hand-picked group also lists its first [memberPages]
/// pages of people.
@riverpod
HostSavedGroupState hostSavedGroupController(
  Ref ref,
  String organizerId,
  String? audienceId, {
  int memberPages = 1,
}) {
  if (audienceId == null) return const HostSavedGroupState.creating();
  final read = catchAsyncStateFromAsyncValue(
    ref.watch(hostSavedAudienceDetailProvider(organizerId, audienceId)),
  );
  final audience = read.value;
  if (audience == null) {
    return read.hasError
        ? HostSavedGroupState(
            status: HostSavedGroupStatus.error,
            error: read.error,
          )
        : const HostSavedGroupState.loading();
  }
  if (audience.definition.isStatic) {
    return _handPicked(ref, organizerId, audience, memberPages);
  }
  final preview = catchAsyncStateFromAsyncValue(
    ref.watch(hostSavedGroupPreviewProvider(organizerId, audienceId)),
  );
  // The first few come with the count; each later page goes on where the one
  // before it ended.
  var last = preview.value;
  final people = [...?last?.sample];
  var loadingMore = false;
  var moreFailed = false;
  for (var page = 1; page < memberPages; page++) {
    final after = last?.nextCursor;
    if (after == null) break;
    final more = catchAsyncStateFromAsyncValue(
      ref.watch(
        hostSavedGroupPreviewPageProvider(organizerId, audienceId, after),
      ),
    );
    final rows = more.value;
    if (rows == null) {
      moreFailed = more.hasError;
      loadingMore = !more.hasError;
      break;
    }
    last = rows;
    people.addAll(rows.sample);
  }
  final state = HostSavedGroupState(
    status: HostSavedGroupStatus.ready,
    audience: audience,
    preview: preview.value?.withPeople(people),
    previewFailed: preview.hasError && preview.value == null,
    membersFailed: moreFailed,
    loadingMore: loadingMore,
    moreMembers: last?.nextCursor != null,
  );
  final eventId = state.attendedEventId;
  final namesTags = state.filterRules.any((rule) => rule.tagIds.isNotEmpty);
  if (eventId == null && !namesTags) return state;
  final events = eventId == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(watchEventsForOrganizerProvider(organizerId)),
        ).value;
  final tags = namesTags
      ? catchAsyncStateFromAsyncValue(
          ref.watch(hostSavedAudienceFilterOptionsStreamProvider(organizerId)),
        ).value?.tags
      : null;
  return HostSavedGroupState(
    status: state.status,
    audience: audience,
    preview: state.preview,
    previewFailed: state.previewFailed,
    membersFailed: state.membersFailed,
    loadingMore: state.loadingMore,
    moreMembers: state.moreMembers,
    eventTitle: events
        ?.where((event) => event.id == eventId)
        .firstOrNull
        ?.title,
    tagLabels: tags == null
        ? null
        : {for (final tag in tags) tag.tagId: tag.label},
  );
}

/// A hand-picked group with its people, page by page. It lists the chosen
/// ids in order and needs no preview: the count is the list's length.
HostSavedGroupState _handPicked(
  Ref ref,
  String organizerId,
  HostSavedAudience audience,
  int memberPages,
) {
  final total = audience.definition.selectedContactIds.length;
  final pages = (total / hostSavedGroupMemberPage).ceil();
  final shown = memberPages.clamp(1, pages < 1 ? 1 : pages);
  final members = <HostSavedGroupMember>[];
  var failed = false;
  var loading = false;
  for (var page = 0; page < shown && page < pages; page++) {
    final value = catchAsyncStateFromAsyncValue(
      ref.watch(
        hostSavedGroupMembersProvider(organizerId, audience.audienceId, page),
      ),
    );
    final rows = value.value;
    if (rows == null) {
      failed = failed || value.hasError;
      loading = !value.hasError;
      break;
    }
    members.addAll(rows);
  }
  return HostSavedGroupState(
    status: HostSavedGroupStatus.ready,
    audience: audience,
    members: members.isEmpty && (loading || failed) ? null : members,
    membersFailed: failed,
    loadingMore: loading && members.isNotEmpty,
    moreMembers: members.length < total,
  );
}

/// The existing saved group commands: save (create or update) and delete
/// (archive), each fenced by the group's revision.
@riverpod
HostSavedGroupCommands hostSavedGroupCommands(Ref ref) =>
    HostSavedGroupCommands(ref.watch(hostSavedAudienceRepositoryProvider));

class HostSavedGroupCommands {
  const HostSavedGroupCommands(this._groups);

  static final saveMutation = Mutation<HostSavedAudience>();
  static final deleteMutation = Mutation<HostSavedAudience>();

  /// Saves the People list's filters as a new group. Apart from
  /// [saveMutation], as the People list stays under an open group's page and
  /// would repeat its errors.
  static final saveFiltersMutation = Mutation<HostSavedAudience>();

  /// Saves who came to an event, asked for on its report.
  static final saveAttendedMutation = Mutation<HostSavedAudience>();

  /// People shown under the match count.
  static const int sample = 4;

  /// The longest name a group can have.
  static const int nameLength = 80;

  /// The people each Show more adds: the most one preview returns.
  static const int morePeople = 25;

  final HostSavedAudienceRepository _groups;

  /// Saves [name] with the attendance rule set to at least [atLeast]
  /// nights; every other rule of [audience] is kept as it is.
  Future<HostSavedAudience> save({
    required String organizerId,
    required String requestId,
    required String name,
    required int atLeast,
    HostSavedAudience? audience,
  }) {
    final kept = [
      for (final rule
          in audience?.definition.predicates ??
              const <HostSavedAudiencePredicate>[])
        if (rule is! HostSavedAudienceAttendanceCount ||
            rule.operator != HostSavedAudienceAttendanceOperator.atLeast)
          rule,
    ];
    return _groups.upsertSavedAudience(
      organizerId: organizerId,
      requestId: requestId,
      name: name,
      audienceId: audience?.audienceId,
      expectedRevision: audience?.revision,
      definition: HostSavedAudienceDefinition(
        join: audience?.definition.join ?? HostSavedAudienceJoin.all,
        predicates: [
          HostSavedAudienceAttendanceCount(
            operator: HostSavedAudienceAttendanceOperator.atLeast,
            eventCount: atLeast,
          ),
          ...kept,
        ],
      ),
    );
  }

  /// Saves the People list's [filters] as a new group called [name]. The
  /// group holds whoever matches them from then on; a search is not part of
  /// it. The server reads the filters by the rule the list uses.
  Future<HostSavedAudience> saveFilters({
    required String organizerId,
    required String requestId,
    required String name,
    required HostAudienceQuery filters,
  }) => _groups.upsertSavedAudience(
    organizerId: organizerId,
    requestId: requestId,
    name: name,
    definition: HostSavedAudienceDefinition(
      join: HostSavedAudienceJoin.all,
      predicates: [
        HostSavedAudienceDirectoryFilters(
          segments: filters.allSegments,
          manualTagIds: filters.allTagIds,
        ),
      ],
    ),
  );

  /// Saves everyone who came to [event] as the group [name]. Asked twice, it
  /// is the same group.
  Future<HostSavedAudience> saveAttended({
    required Event event,
    required String name,
  }) => _groups.upsertSavedAudience(
    organizerId: event.organizerId,
    requestId: 'came-to-${event.id}',
    name: String.fromCharCodes(name.runes.take(nameLength)),
    definition: HostSavedAudienceDefinition(
      join: HostSavedAudienceJoin.all,
      predicates: [HostSavedAudienceAttendedEvent(event.id)],
    ),
  );

  Future<HostSavedAudience> delete({
    required String organizerId,
    required HostSavedAudience audience,
  }) => _groups.archiveSavedAudience(
    organizerId: organizerId,
    audience: audience,
  );
}

/// The commands that start this screen's reads again.
@riverpod
HostSavedGroupReadActions hostSavedGroupReadActions(Ref ref) =>
    HostSavedGroupReadActions(ref);

/// Starts the screen's reads again after a failure.
class HostSavedGroupReadActions {
  HostSavedGroupReadActions(this._ref);

  final Ref _ref;

  /// Reads a saved group again after a failure. A save needs no reread: the
  /// group's listener delivers the new revision, and its preview follows.
  void refreshHostSavedGroup(String organizerId, String audienceId) {
    _ref
      ..invalidate(hostSavedAudienceDetailProvider(organizerId, audienceId))
      ..invalidate(hostSavedGroupPreviewProvider(organizerId, audienceId))
      ..invalidate(hostSavedGroupPreviewPageProvider)
      ..invalidate(hostAllSavedAudienceSummariesProvider(organizerId));
  }
}

/// One id per group being saved, so a retry saves it once.
String newHostSavedGroupRequestId() =>
    '${DateTime.now().microsecondsSinceEpoch}-people-saved-group';

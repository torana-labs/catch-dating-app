import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_live/actions/event_contest_scores.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/live_tags.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'matches_controller.g.dart';

/// The matches or stage turns of one event, composed from listeners only.
@riverpod
HostMatchesState hostMatchesController(Ref ref, Event event) {
  final planRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventSuccessPlanProvider(event.id)),
  );
  final boardRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventContestBoardProvider(event.id)),
  );
  final attendeesRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventAttendeesProvider(event.id)),
  );
  // Scores entered here keep sending whichever view is open.
  final sends = ref.watch(eventContestScoresProvider(event.id));
  final board = boardRead.value;
  final plan = planRead.value;
  final needsTeams =
      board == null &&
      (plan?.entry?.kind ?? EventEntryKind.person) != EventEntryKind.person;
  final teamsRead = needsTeams
      ? catchAsyncStateFromAsyncValue(
          ref.watch(watchEventSuccessAssignmentsProvider(event.id)),
        )
      : null;
  for (final read in <CatchAsyncState<Object?>>[
    planRead,
    boardRead,
    // Before a draw the guest list says whether anyone signed up.
    if (board == null) attendeesRead,
    ?teamsRead,
  ]) {
    if (read.hasError) {
      return HostMatchesState(
        status: HostMatchesStatus.error,
        error: read.error,
      );
    }
  }
  if (plan == null ||
      boardRead.isLoading ||
      (board == null && attendeesRead.isLoading) ||
      (teamsRead?.isLoading ?? false)) {
    return const HostMatchesState.loading();
  }
  // Who plays and the marks fill in the board; without them it still runs.
  final marksRead = board != null && board.isJudged
      ? catchAsyncStateFromAsyncValue(
          ref.watch(watchEventContestMarksProvider(event.id)),
        )
      : null;
  final people = board == null
      ? null
      : catchAsyncStateFromAsyncValue(
          ref.watch(watchEventEntryAttendeesProvider(event.id)),
        ).value;
  return hostMatchesState(
    plan: plan,
    board: board,
    attendees: attendeesRead.value ?? const [],
    marks: marksRead?.value ?? const [],
    marksChecking: marksRead?.isLoading ?? false,
    marksError: marksRead?.error,
    people: people ?? const {},
    sends: sends,
    hasTeams: teamsRead == null || (teamsRead.value?.isNotEmpty ?? false),
  );
}

/// The Host's matches from plain values.
HostMatchesState hostMatchesState({
  required EventSuccessPlan plan,
  EventContestBoard? board,
  List<EventAttendee> attendees = const [],
  List<EventContestMark> marks = const [],
  bool marksChecking = false,
  Object? marksError,
  Map<String, List<String>> people = const {},
  List<EventContestUnsent> sends = const [],
  bool hasTeams = true,
}) {
  final marksByEntry = <String, List<EventContestMark>>{};
  for (final mark in marks) {
    marksByEntry.putIfAbsent(mark.entryId, () => []).add(mark);
  }
  return HostMatchesState(
    status: board != null
        ? HostMatchesStatus.board
        : !attendees.any(_holdsPlace)
        ? HostMatchesStatus.nobody
        : _needsCourts(plan)
        ? HostMatchesStatus.noCourts
        : hasTeams
        ? HostMatchesStatus.ready
        : HostMatchesStatus.noTeams,
    plan: plan,
    board: board,
    marks: marksByEntry,
    marksChecking: marksChecking,
    marksError: marksError,
    sends: sends,
    people: people,
    checkedIn: {
      for (final attendee in attendees)
        if (attendee.isCheckedIn) attendee.id,
    },
  );
}

bool _holdsPlace(EventAttendee attendee) =>
    attendee.status == EventAttendeeStatus.registered || attendee.isCheckedIn;

/// Matches are played on courts; turns are on the one stage.
bool _needsCourts(EventSuccessPlan plan) =>
    (plan.progression?.kind.hasMatches ?? false) &&
    plan.layoutId == null &&
    (plan.structureConfig.resourceCapacity?.concurrentUnits ?? 0) < 1;

/// What the host does to the matches. The board's listener brings back the
/// result of each, so nothing here invalidates a read.
@riverpod
class HostMatchesCommands extends _$HostMatchesCommands {
  static final manageMutation = Mutation<EventContestsSaved>();
  static final screenLinkMutation = Mutation<void>();

  @override
  void build() {}

  Future<EventContestsSaved> manage(
    String eventId,
    EventContestAction action, {
    EventContest? contest,
    String? entryId,
    List<String>? entryIds,
    String? resourceUnitId,
    DateTime? startsAt,
    bool? withoutAllMarks,
  }) {
    requireSignedInUid(ref, action: 'change the matches');
    return ref
        .read(eventContestRepositoryProvider)
        .manage(
          eventId,
          action,
          contest: contest,
          entryId: entryId,
          entryIds: entryIds,
          resourceUnitId: resourceUnitId,
          startsAt: startsAt,
          withoutAllMarks: withoutAllMarks,
        );
  }

  /// Turns the big screen's private link on or off, and reads it again.
  Future<void> setScreenLink(String eventId, {required bool on}) async {
    requireSignedInUid(ref, action: 'change the big screen link');
    await ref
        .read(eventContestRepositoryProvider)
        .screenLink(
          eventId,
          on ? EventScreenLinkAction.turnOn : EventScreenLinkAction.turnOff,
        );
    if (!ref.mounted) return;
    ref.read(cacheTagsProvider).invalidate({LiveTags.screenLink(eventId)});
  }
}

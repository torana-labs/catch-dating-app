import 'package:catch_bookings/data/event_entry_repository.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_consumer_app/companion/matches/companion_matches_state.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_live/actions/event_contest_scores.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'companion_matches_controller.g.dart';

/// Who the guest plays for in one draw. A new [draw] can change it; a result
/// never does.
@riverpod
Future<List<EventEntryPlaying>> companionPlaying(
  Ref ref,
  String eventId,
  String draw,
) async =>
    (await ref.watch(eventEntryRepositoryProvider).view(eventId)).playing;

/// One guest's matches, or their turn when [turns].
@riverpod
CompanionMatchesState companionMatches(
  Ref ref,
  String eventId, {
  required bool turns,
}) {
  final boardRead = catchAsyncStateFromAsyncValue(
    ref.watch(watchShownEventContestBoardProvider(eventId)),
  );
  // A score saved on this phone keeps sending while the companion is open.
  final sends = ref.watch(eventContestScoresProvider(eventId));
  if (boardRead.hasError) {
    return CompanionMatchesState(
      status: CompanionMatchesStatus.error,
      turns: turns,
      error: boardRead.error,
    );
  }
  final board = boardRead.value;
  if (board == null) {
    return CompanionMatchesState(
      status: boardRead.isLoading
          ? CompanionMatchesStatus.loading
          : CompanionMatchesStatus.notYet,
      turns: turns,
    );
  }
  final playingRead = catchAsyncStateFromAsyncValue(
    ref.watch(
      companionPlayingProvider(
        eventId,
        [for (final entry in board.entries) entry.entryId].join(' '),
      ),
    ),
  );
  final playing = playingRead.value;
  // The companion reads the event anyway.
  final event = catchAsyncStateFromAsyncValue(
    ref.watch(watchEventProvider(eventId)),
  ).value;
  return CompanionMatchesState(
    status: playing != null
        ? CompanionMatchesStatus.ready
        : playingRead.hasError
        ? CompanionMatchesStatus.error
        : CompanionMatchesStatus.loading,
    turns: board.hasTurns,
    board: event == null ? board : board.onClock(event.localTime),
    playing: playing ?? const [],
    sends: sends,
    error: playingRead.error,
  );
}

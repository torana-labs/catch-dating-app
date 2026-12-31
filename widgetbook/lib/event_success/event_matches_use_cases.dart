import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_consumer_app/companion/matches/companion_matches_controller.dart';
import 'package:catch_consumer_app/companion/matches/companion_matches_live_section.dart';
import 'package:catch_consumer_app/companion/matches/companion_matches_state.dart';
import 'package:catch_host_app/live/matches/matches_links_sheet.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

// Matches and stage turns: what a guest sees of them, and the links a host
// shares. Every team here is made up.

@widgetbook.UseCase(
  name: 'A match on now',
  type: CompanionMatchesLiveSection,
  path: '[P1 product surfaces]/Event Success companion',
)
Widget companionMatchesOnNowUseCase(BuildContext context) =>
    _GuestMatchesPreview(board: matchBoard(), entryId: 'lob');

@widgetbook.UseCase(
  name: 'A stage turn coming up',
  type: CompanionMatchesLiveSection,
  path: '[P1 product surfaces]/Event Success companion',
)
Widget companionMatchesTurnUseCase(BuildContext context) =>
    _GuestMatchesPreview(board: turnBoard(), entryId: 'harbor');

@widgetbook.UseCase(
  name: 'Judges and big screen',
  type: HostMatchesLinksSheet,
  path: '[P1 product surfaces]/Host/Live',
)
Widget hostMatchesLinksUseCase(BuildContext context) => ProviderScope(
  overrides: [
    eventScreenLinkProvider('event-1').overrideWith((ref) async => 'preview'),
  ],
  child: const HostMatchesLinksSheet(eventId: 'event-1', judged: false),
);

class _GuestMatchesPreview extends StatelessWidget {
  const _GuestMatchesPreview({required this.board, required this.entryId});

  final EventContestBoard board;
  final String entryId;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      companionMatchesProvider(
        'event-1',
        turns: board.hasTurns,
      ).overrideWithValue(
        CompanionMatchesState(
          status: CompanionMatchesStatus.ready,
          turns: board.hasTurns,
          board: board,
          playing: [
            EventEntryPlaying(
              entryId: entryId,
              name: board.entry(entryId)?.name ?? '',
              memberNames: const ['Asha', 'Ravi'],
            ),
          ],
        ),
      ),
    ],
    child: SingleChildScrollView(
      child: CompanionMatchesLiveSection(
        eventId: 'event-1',
        turns: board.hasTurns,
        now: contestFixtureNow,
        color: CatchSurfaceColor.courts,
      ),
    ),
  );
}

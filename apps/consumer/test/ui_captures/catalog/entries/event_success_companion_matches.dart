// Review captures for a guest's matches in the event guide: loading, not
// loaded, not planned yet, one on now, a score to answer, the final place, and
// a score on its way or refused. Synthetic teams only.

import 'dart:async';

import 'package:catch_bookings/data/event_entry_repository.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_live/actions/event_contest_scores.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared/event_success_companion_capture.dart';

final _event = EventSuccessCompanionFixtures.racketEvent.copyWith(
  startTime: contestFixtureStart,
  endTime: contestFixtureAt(180),
);

final eventSuccessCompanionMatchesCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_loading',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(() => const Stream.empty()),
    builder: (context) => _guide(),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(
      () => Stream.error(StateError('board failed')),
    ),
    builder: (context) => _guide(),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_not_yet',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewPhone,
    providerOverrides: _overrides(() => Stream.value(null)),
    builder: (context) => _guide(),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_on_now',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _overrides(() => Stream.value(matchBoard())),
    builder: (context) => _guide(),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_confirm',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _overrides(
      () => Stream.value(matchBoard()),
      entryId: 'ducks',
      team: 'Wobbly Ducks',
    ),
    builder: (context) => _guide(),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_place',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _overrides(
      () => Stream.value(turnBoard(revealed: true)),
      entryId: 'kettle',
      team: 'Loose Kettle',
    ),
    builder: (context) => _guide(),
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_score_pending',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _overrides(
      () => Stream.value(matchBoard()),
      send: () => Completer<void>().future,
    ),
    builder: (context) => _guide(),
    drive: _sendScore,
  ),
  ScreenCaptureEntry(
    id: 'event_success_companion_matches_score_error',
    routeIds: const <String>['eventSuccessCompanionScreen'],
    device: CaptureDevice.reviewTall,
    providerOverrides: _overrides(
      () => Stream.value(matchBoard()),
      send: () async => throw StateError('score refused'),
    ),
    builder: (context) => _guide(),
    drive: _sendScore,
  ),
];

Widget _guide() => eventSuccessCompanionCapture(
  event: _event,
  plan: EventSuccessCompanionFixtures.liveStepContextPlan.copyWith(
    status: EventSuccessPlanStatus.live,
    progression: const EventProgression(
      kind: EventProgressionKind.poolsThenKnockout,
    ),
  ),
  participation: EventSuccessCompanionFixtures.signedUpParticipation(
    event: _event,
  ).copyWith(status: EventParticipationStatus.attended),
  now: contestFixtureNow,
);

Future<void> _sendScore(WidgetTester tester) async {
  for (final (side, score) in [(0, '11'), (1, '6')]) {
    await tester.enterText(
      find.descendant(
        of: find.byKey(ValueKey<String>('event-contest-score-$side')),
        matching: find.byType(EditableText),
      ),
      score,
    );
  }
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.tap(find.byKey(const ValueKey('companion-score-send')));
  await pumpFeatureUiFor(tester, const Duration(milliseconds: 400));
}

List<Object> _overrides(
  Stream<EventContestBoard?> Function() board, {
  String entryId = 'lob',
  String team = 'Lob Goblins',
  Future<void> Function()? send,
}) => <Object>[
  ...eventSuccessCompanionProviderOverrides(),
  isObviouslyOfflineProvider.overrideWithValue(false),
  watchEventProvider(_event.id).overrideWith((ref) => Stream.value(_event)),
  watchShownEventContestBoardProvider(_event.id).overrideWith((ref) => board()),
  eventEntryRepositoryProvider.overrideWithValue(
    _Entries(
      EventEntryPlaying(
        entryId: entryId,
        name: team,
        memberNames: const ['Asha', 'Ravi'],
      ),
    ),
  ),
  eventContestScoresProvider(_event.id).overrideWith(() => _Scores(send)),
];

class _Entries extends Fake implements EventEntryRepository {
  _Entries(this._playing);

  final EventEntryPlaying _playing;

  @override
  Future<EventEntryView> view(String eventId, {String? entryId}) async =>
      EventEntryView(
        kind: EventEntryKind.pair,
        holdsPlace: true,
        open: false,
        playing: [_playing],
      );
}

class _Scores extends EventContestScores {
  _Scores(this._send);

  final Future<void> Function()? _send;

  @override
  List<EventContestUnsent> build(String eventId) => const [];

  @override
  Future<void> send(
    EventContest contest,
    List<int> scores, {
    required bool asHost,
  }) => _send!();
}

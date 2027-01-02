import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/rehearsal_late_join_form.dart';
import 'package:catch_host_app/events/rehearsal_late_join_message_section.dart';
import 'package:catch_host_app/events/rehearsal_late_join_section.dart';
import 'package:catch_host_app/events/rehearsal_late_join_sheet.dart';
import 'package:catch_host_app/events/rehearsal_late_join_state.dart';
import 'package:catch_host_app/events/rehearsal_practice_scores_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_screen.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_room_section.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_assistance_late_join_destination.dart';
import 'package:catch_live/domain/event_assistance_late_join_rules.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_outcome.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_assistance_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../event_rehearsal/rehearsal_settings_use_cases.dart'
    show loadRehearsalSettingsPreviewFixture;

// Rehearsal practice: the rebuilt console, its scores and practice tools on
// the shared rehearsal fixture's made-up guests and virtual clock.

const _path = '[P1 product surfaces]/Host/Rehearsal practice';

@widgetbook.UseCase(
  name: 'A rehearsal on the live console',
  type: HostRehearsalPracticeScreen,
  path: _path,
)
Widget hostRehearsalPracticeScreenUseCase(BuildContext context) =>
    _PracticePreview(
      builder: (session) => HostRehearsalPracticeScreen(
        organizerId: session.organizerId,
        sessionId: session.id,
      ),
    );

@widgetbook.UseCase(
  name: 'A practice round',
  type: HostRehearsalPracticeScoresSection,
  path: _path,
)
Widget hostRehearsalPracticeScoresSectionUseCase(BuildContext context) =>
    _PracticePreview(
      builder: (session) => CatchRoot(
        theme: CatchThemeMode.night,
        child: CatchScreen(
          body: HostRehearsalPracticeScoresSection(
            organizerId: session.organizerId,
            sessionId: session.id,
          ),
        ),
      ),
    );

@widgetbook.UseCase(
  name: 'Practice tools',
  type: HostRehearsalPracticeToolsScreen,
  path: _path,
)
Widget hostRehearsalPracticeToolsScreenUseCase(BuildContext context) =>
    _PracticePreview(
      builder: (session) => HostRehearsalPracticeToolsScreen(
        organizerId: session.organizerId,
        sessionId: session.id,
      ),
    );

@widgetbook.UseCase(
  name: 'Late joiners in practice tools',
  type: HostRehearsalLateJoinSection,
  path: _path,
)
Widget hostRehearsalLateJoinSectionUseCase(BuildContext context) =>
    FutureBuilder<EventRehearsalBootstrap>(
      future: loadRehearsalSettingsPreviewFixture(),
      builder: (context, async) {
        if (async.hasError) return Text('Preview unavailable: ${async.error}');
        if (!async.hasData) return const CatchLoadingIndicator();
        return CatchPageBody.screen(
          child: HostRehearsalLateJoinSection(
            rehearsal: async.requireData,
            onOpen: (_) {},
          ),
        );
      },
    );

@widgetbook.UseCase(
  name: 'Directions for one late joiner',
  type: HostRehearsalLateJoinForm,
  path: _path,
)
Widget hostRehearsalLateJoinFormUseCase(BuildContext context) =>
    CatchPageBody.sections(
      HostRehearsalLateJoinForm(
        view: HostRehearsalLateJoinView(
          status: HostRehearsalLateJoinStatus.automatic,
          remainingOutcomes: 2,
          latestText: 'Join us at the studio.',
          groups: const [(groupId: 'event:whole', label: 'Whole event')],
          groupId: 'event:whole',
          points: [
            (
              alternativeId: 'alternative:${'a' * 64}',
              target: const AssistanceFixedPlace(
                placeId: 'studio',
                lateEntry: AssistanceLateEntry.allowed,
              ),
              label: 'Studio',
              text: 'Join us at the studio.',
            ),
            (
              alternativeId: 'alternative:${'b' * 64}',
              target: const AssistanceFixedPlace(
                placeId: 'park',
                lateEntry: AssistanceLateEntry.allowed,
              ),
              label: 'Park gate',
              text: 'Meet us at the park gate.',
            ),
          ],
          pointId: 'alternative:${'a' * 64}',
          laterPointIds: {'alternative:${'b' * 64}'},
          laterLabels: {'alternative:${'b' * 64}': 'Park'},
          mode: HostRehearsalLateJoinMode.automatic,
          rules: AssistanceLateJoinRules(
            destination: const LateJoinConfirmedProgress(),
            cutoff: const LateJoinEventEnd(),
            maxMessagesPerEpisode: 3,
            minimumMinutesBetweenMessages: 10,
            unanswered: LateJoinUnansweredRule.keepUnknownUntilCutoff,
          ),
          routes: const [AssistanceMessageRoute.catchEventSms],
          outcomes: const [
            RehearsalDeliveryConfirmed(RehearsalConfirmedDelivery.delivered),
          ],
          previewKind: HostRehearsalLateJoinPreviewKind.confirmed,
          previewText: 'Join us at the studio.',
        ),
        onGroup: (_) {},
        onPoint: (_) {},
        onLater: (_) {},
        onLaterLabel: (_, _) {},
        onMode: (_) {},
        onRules: () {},
        onChannels: () {},
        onDeadline: () {},
        onClearDeadline: () {},
        onOutcomes: (_) {},
        onRetry: () {},
        onReload: () {},
        onPublish: () {},
        onSave: () {},
        onPause: () {},
      ).sections(context),
    );

@widgetbook.UseCase(
  name: 'A late joiner sheet before the run moves',
  type: HostRehearsalLateJoinSheet,
  path: _path,
)
Widget hostRehearsalLateJoinSheetUseCase(BuildContext context) =>
    FutureBuilder<EventRehearsalBootstrap>(
      future: loadRehearsalSettingsPreviewFixture(),
      builder: (context, async) {
        if (async.hasError) return Text('Preview unavailable: ${async.error}');
        if (!async.hasData) return const CatchLoadingIndicator();
        final rehearsal = async.requireData;
        return ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('host-1')),
            eventRehearsalRepositoryProvider.overrideWith(
              (ref) => _PreviewRepository(rehearsal),
            ),
          ],
          child: Align(
            alignment: Alignment.bottomCenter,
            child: HostRehearsalLateJoinSheet(
              sessionId: rehearsal.session.id,
              actorId: rehearsal.actors.first.actorId,
            ),
          ),
        );
      },
    );

@widgetbook.UseCase(
  name: 'Sending directions by hand',
  type: HostRehearsalLateJoinMessageSection,
  path: _path,
)
Widget hostRehearsalLateJoinMessageUseCase(BuildContext context) =>
    CatchPageBody.sections([
      HostRehearsalLateJoinMessageSection(
        canSend: true,
        busy: false,
        onSend: (_) {},
      ),
    ]);

@widgetbook.UseCase(
  name: 'What happened to each message',
  type: HostRehearsalLateJoinReportsSection,
  path: _path,
)
Widget hostRehearsalLateJoinReportsUseCase(BuildContext context) {
  final guest = EventRehearsalBootstrap.fromCallableData(
    practiceBootstrap(actors: [practiceActor(withAssistance: true)]),
  ).actors.single;
  return CatchPageBody.sections([
    HostRehearsalLateJoinReportsSection(
      attempts: guest.assistanceDelivery!.attempts,
      busy: false,
      onReport: (_, _) {},
    ),
  ]);
}

@widgetbook.UseCase(
  name: 'Practice moving someone to another table',
  type: EventRehearsalRoomSection,
  path: _path,
)
Widget eventRehearsalRoomSectionUseCase(BuildContext context) {
  final rehearsal = _practiceRoom();
  return ProviderScope(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value('host-1')),
      eventRehearsalRepositoryProvider.overrideWith(
        (ref) => _PreviewRepository(rehearsal),
      ),
    ],
    child: CatchPageBody.screen(
      child: EventRehearsalRoomSection(rehearsal: rehearsal),
    ),
  );
}

/// Six made-up guests, four at the first table and two at the second.
EventRehearsalBootstrap _practiceRoom() {
  const names = ['Maya', 'Dev', 'Rhea', 'Tara', 'Kabir', 'Meher'];
  final wire = practiceBootstrap(
    actors: [
      for (final (index, name) in names.indexed)
        {
          ...practiceActor(),
          'actorId': 'actor-0${index + 1}',
          'displayName': name,
          'status': 'present',
          'layoutUnitId': index < 4 ? 'table-1' : 'table-2',
        },
    ],
  );
  (wire['session']! as Map)['actorCount'] = names.length;
  return EventRehearsalBootstrap.fromCallableData(wire);
}

/// Answers a section's rehearsal read from the fixture.
class _PreviewRepository implements EventRehearsalRepository {
  _PreviewRepository(this.snapshot);
  final EventRehearsalBootstrap snapshot;
  @override
  Future<EventRehearsalBootstrap> fetch(String sessionId) async => snapshot;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Loads the shared rehearsal fixture once and renders one practice screen
/// over it, with the rehearsal read answered from the fixture.
class _PracticePreview extends StatelessWidget {
  const _PracticePreview({required this.builder});

  final Widget Function(EventRehearsalSession session) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<EventRehearsalBootstrap>(
    future: loadRehearsalSettingsPreviewFixture(),
    builder: (context, async) {
      if (async.hasError) return Text('Preview unavailable: ${async.error}');
      if (!async.hasData) return const CatchLoadingIndicator();
      final rehearsal = async.requireData;
      return ProviderScope(
        overrides: [
          eventRehearsalProvider(
            rehearsal.session.id,
          ).overrideWith((ref) => Stream.value(rehearsal)),
        ],
        child: builder(rehearsal.session),
      );
    },
  );
}

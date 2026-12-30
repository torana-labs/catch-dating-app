import 'dart:async';

import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/live/assistance/event_assistance_breaks_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_live_delivery_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_live_groups_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_live_help_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_live_movement_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_live_settings_section.dart';
import 'package:catch_host_app/live/assistance/event_success_conversation_cue_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_pages/live_room/event_success_conversation_cue_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The night's assistance tools the old console carried, each shown when
/// the night uses it.
enum HostLiveTool {
  /// The conversation cues for the step on now: missions or openers.
  cues,

  /// Channels, senders, limits and the late-join setting.
  settings,

  /// Departures and checkpoints, for a night with stops on a route.
  movement,

  /// Pace groups and who runs in each.
  groups,

  /// Who is on a break or gone, on a night that moves or runs in groups.
  breaks,

  /// Every help request, paged.
  help,

  /// Every message delivery, paged.
  deliveries,
}

/// The tools [event] uses, in the order the screen shows them; [cues] when
/// the plan offers conversation cues.
List<HostLiveTool> hostLiveTools(Event event, {bool cues = false}) {
  final route = event.eventFormat.routePlan;
  final paceGroups =
      route?.groupStrategy == RouteGroupStrategy.paceGroups &&
      (route?.paceGroups.isNotEmpty ?? false);
  final moves = event.itinerary.any((stop) => stop.location != null);
  return [
    if (cues) HostLiveTool.cues,
    HostLiveTool.settings,
    if (moves) HostLiveTool.movement,
    if (paceGroups) HostLiveTool.groups,
    if (moves || paceGroups) HostLiveTool.breaks,
    HostLiveTool.help,
    HostLiveTool.deliveries,
  ];
}

/// Night tools, on the night theme: the old console's conversation cues and
/// assistance sections, reused as they are, for the cues, settings,
/// departures and checkpoints, pace groups, breaks and the full help and delivery
/// queues the rebuilt console does not draw. Each section owns its reads and its existing commands.
class HostLiveToolsScreen extends ConsumerWidget {
  const HostLiveToolsScreen({super.key, required this.event});

  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // The cues tool is a detail: it shows once the plan answers. The console
    // that opens this screen shows the plan's failure.
    final plan = catchAsyncStateFromAsyncValue(
      ref.watch(watchEventSuccessPlanProvider(event.id)),
    ).value;
    final runtime = plan == null
        ? null
        : EventSuccessRuntime(plan: plan, event: event, now: event.startTime);
    final tools = hostLiveTools(
      event,
      cues: runtime?.conversationCuesEnabled ?? false,
    );
    final attendees = tools.contains(HostLiveTool.breaks)
        ? ref.watch(watchEventAttendeesProvider(event.id))
        : null;
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: CatchScreen(
        key: const ValueKey<String>('host-live-tools-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostFormatsBackToEvent),
          kicker: event.title,
          title: l10n.hostLiveTools,
        ),
        body: CatchPageBody.screen(
          child: CatchStack(
            gap: CatchStackGap.section,
            children: [
              for (final tool in tools)
                switch (tool) {
                  HostLiveTool.cues => EventSuccessConversationCueCard(
                    title: l10n
                        .eventSuccessEventSuccessHostLiveTitleConversationCues,
                    subtitle: runtime!.socialMissionsEnabled
                        ? l10n.eventSuccessEventSuccessHostLiveSubtitleUseOneWhenThe
                        : l10n.eventSuccessEventSuccessHostLiveSubtitleCloseWithOneSuggested,
                    cues: runtime.socialMissionsEnabled
                        ? EventSuccessConversationCueLibrary.liveCuesFor(
                            event: event,
                            plan: plan!,
                            l10n: l10n,
                            activeStep: runtime.runOfShowSteps.isEmpty
                                ? null
                                : runtime.runOfShowSteps[plan.activeStepIndex
                                      .clamp(
                                        0,
                                        runtime.runOfShowSteps.length - 1,
                                      )],
                          )
                        : EventSuccessConversationCueLibrary.postEventOpenersFor(
                            event,
                            l10n: l10n,
                          ),
                  ),
                  HostLiveTool.settings => EventAssistanceLiveSettingsSection(
                    event: event,
                  ),
                  HostLiveTool.movement => EventAssistanceLiveMovementSection(
                    event: event,
                  ),
                  HostLiveTool.groups => EventAssistanceLiveGroupsSection(
                    event: event,
                    attendees: attendees!,
                  ),
                  HostLiveTool.breaks => EventAssistanceBreaksSection(
                    event: event,
                    attendees: attendees!,
                  ),
                  HostLiveTool.help => EventAssistanceLiveHelpSection(
                    organizerId: event.organizerId,
                    eventId: event.id,
                  ),
                  HostLiveTool.deliveries => EventAssistanceLiveDeliverySection(
                    organizerId: event.organizerId,
                    eventId: event.id,
                  ),
                },
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the event's editor, where its format, stops and pace groups are
/// chosen, for a night that has nothing to run yet.
void openHostLivePlanEditor(BuildContext context, Event event) => unawaited(
  context.pushNamed(
    Routes.hostAppEditEventScreen.name,
    pathParameters: {'organizerId': event.organizerId, 'eventId': event.id},
    extra: event,
  ),
);

/// Opens night tools over the console or board.
void openHostLiveTools(BuildContext context, Event event) => unawaited(
  Navigator.of(context).push(
    // page-route: in-place -- takes the live event and its callbacks;
    // it gets a named route once it loads the event by id.
    MaterialPageRoute<void>(builder: (_) => HostLiveToolsScreen(event: event)),
  ),
);

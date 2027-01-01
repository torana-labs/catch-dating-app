import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/actions/event_booking_controller.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/event_ticket_code_repository.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_consumer_app/companion/companion_moment_surface.dart';
import 'package:catch_consumer_app/companion/companion_people_row.dart';
import 'package:catch_consumer_app/companion/companion_schedule_entry.dart';
import 'package:catch_consumer_app/companion/companion_schedule_row.dart';
import 'package:catch_consumer_app/companion/event_success_companion_loading_page_body.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen_state.dart';
import 'package:catch_consumer_app/companion/event_success_live_effects_controller.dart';
import 'package:catch_consumer_app/companion/event_success_moment_presentation_state.dart';
import 'package:catch_consumer_app/companion/event_success_reveal_cinematic_overlay.dart';
import 'package:catch_consumer_app/companion/matches/companion_matches_live_section.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_attendee_reveal_surface.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/data/event_success_companion_clock.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_arrival_mission.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_conversation_cue.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_preference.dart';
import 'package:catch_live/domain/event_success_presence.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_live/domain/event_success_wingman_request.dart';
import 'package:catch_pages/check_in/event_check_in_qr_viewport.dart';
import 'package:catch_pages/event/photos/event_photos_live_section.dart';
import 'package:catch_pages/live_room/event_success_conversation_cue_copy.dart';
import 'package:catch_pages/live_room/event_success_room_map.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/theme/activity_palette.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

part 'companion_parts/event_success_companion_arrival_card.dart';
part 'companion_parts/event_success_companion_arrival_section.dart';
part 'companion_parts/event_success_companion_check_in_qr_scanner_sheet.dart';
part 'companion_parts/event_success_companion_feedback_form.dart';
part 'companion_parts/event_success_companion_live_card.dart';
part 'companion_parts/event_success_companion_moment_lead.dart';
part 'companion_parts/event_success_companion_motion_viewport.dart';
part 'companion_parts/event_success_companion_paper_section.dart';
part 'companion_parts/event_success_companion_questionnaire_section.dart';
part 'companion_parts/event_success_companion_shared.dart';
part 'companion_parts/event_success_companion_stage_card.dart';
part 'companion_parts/event_success_companion_stage_viewport.dart';
part 'companion_parts/event_success_companion_wingman_section.dart';
part 'event_success_companion_body_screen.dart';

abstract final class EventSuccessCompanionKeys {
  static const scrollView = ValueKey<String>(
    'event_success.companion.scroll_view',
  );
}

bool _companionCanPop(BuildContext context) =>
    Navigator.maybeOf(context)?.canPop() ?? false;

void _popCompanion(BuildContext context) {
  Navigator.maybeOf(context)?.maybePop();
}

/// The companion's frame on every state: a night tool screen whose top bar
/// names the event (or the companion while it loads) and goes back when
/// there is somewhere to go back to. The frame scrolls the body, except on
/// the [fixed] stage, whose motion fills the frame behind a [CatchPane].
/// [EventSuccessCompanionKeys.scrollView] marks the frame, so a test finds
/// the companion's page scroll in it whichever owns it.
class CompanionScaffold extends StatelessWidget {
  const CompanionScaffold({
    super.key,
    required this.body,
    this.title,
    this.place,
    this.dock,
    this.format,
    this.fixed = false,
  });

  final Widget body;

  /// The body fills the frame and scrolls itself in a [CatchPane].
  final bool fixed;

  /// The event's format colour, for the spotlight and meters.
  final CatchFormat? format;

  /// The event's title; null names the companion itself, for a body whose own
  /// heading is the event.
  final String? title;

  /// Where the event is, under its title.
  final String? place;
  final CatchDock? dock;

  @override
  Widget build(BuildContext context) {
    final canPop = _companionCanPop(context);
    final topBar = CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title:
          title ??
          context
              .l10n
              .eventSuccessEventSuccessCompanionScreenTitleEventCompanion,
      status: place,
      back: canPop
          ? CatchTopBarBack(
              label: context
                  .l10n
                  .eventSuccessEventSuccessCompanionSharedMessageBack,
              onPressed: () => _popCompanion(context),
            )
          : null,
    );
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: format,
      child: fixed
          ? CatchScreen.fixed(
              key: EventSuccessCompanionKeys.scrollView,
              topBar: topBar,
              dock: dock,
              body: body,
            )
          : CatchScreen(
              key: EventSuccessCompanionKeys.scrollView,
              topBar: topBar,
              dock: dock,
              body: body,
            ),
    );
  }
}

class CompanionSkeleton extends StatelessWidget {
  const CompanionSkeleton({super.key, this.event});

  /// Names the bar as soon as the event is known.
  final Event? event;

  @override
  Widget build(BuildContext context) {
    return CompanionScaffold(
      title: event?.title,
      place: event?.locationName,
      body: const EventSuccessCompanionLoadingPageBody(),
    );
  }
}

/// The guide did not load.
class CompanionErrorState extends StatelessWidget {
  const CompanionErrorState({
    super.key,
    required this.error,
    required this.onRetry,
    this.errorContext = AppErrorContext.event,
    this.event,
  });

  final Object error;

  /// What failed: the event's guide, or the guest's sign-in.
  final AppErrorContext errorContext;
  final VoidCallback onRetry;
  final Event? event;

  @override
  Widget build(BuildContext context) {
    return CompanionScaffold(
      title: event?.title,
      place: event?.locationName,
      body: CatchPageBody.screen(
        child: CatchLocalizedErrorState(
          error,
          context: errorContext,
          onRetry: onRetry,
          mode: CatchErrorStateMode.inline,
        ),
      ),
    );
  }
}

/// There is no guide to show this guest: why, and the one way on.
class CompanionEmptyState extends StatelessWidget {
  const CompanionEmptyState({
    super.key,
    required this.reason,
    required this.title,
    required this.message,
    this.event,
  });

  final EventSuccessCompanionRouteReason reason;
  final String title;
  final String message;
  final Event? event;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = this.event;
    return CompanionScaffold(
      title: event?.title,
      place: event?.locationName,
      body: CatchPageBody.screen(
        child: CatchEmptyState(
          icon: switch (reason) {
            EventSuccessCompanionRouteReason.eventNotFound => CatchIcons.event,
            EventSuccessCompanionRouteReason.signedOut => CatchIcons.person,
            EventSuccessCompanionRouteReason.noBooking => CatchIcons.ticket,
            EventSuccessCompanionRouteReason.notReady => CatchIcons.time,
          },
          title: title,
          message: message,
          actions: [
            CatchButton(
              label: switch (reason) {
                EventSuccessCompanionRouteReason.eventNotFound =>
                  l10n.companionFindEvents,
                EventSuccessCompanionRouteReason.signedOut =>
                  l10n.coreAppErrorMessageVisiblecopySignIn,
                EventSuccessCompanionRouteReason.noBooking ||
                EventSuccessCompanionRouteReason.notReady =>
                  l10n.companionSeeEvent,
              },
              onPressed: () => _goOn(context),
            ),
          ],
        ),
      ),
    );
  }

  void _goOn(BuildContext context) {
    final event = this.event;
    if (event == null) {
      context.goNamed(Routes.exploreScreen.name);
      return;
    }
    final pathParameters = {
      'organizerId': event.organizerId,
      'eventId': event.id,
    };
    if (reason == EventSuccessCompanionRouteReason.signedOut) {
      context.go(
        Uri(
          path: Routes.authScreen.path,
          queryParameters: {
            'from': context.namedLocation(
              Routes.eventSuccessCompanionScreen.name,
              pathParameters: pathParameters,
            ),
          },
        ).toString(),
      );
      return;
    }
    context.goNamed(
      Routes.eventDetailScreen.name,
      pathParameters: pathParameters,
    );
  }
}

class EventSuccessCompanionRouteScreen extends ConsumerWidget {
  const EventSuccessCompanionRouteScreen({
    super.key,
    required this.eventId,
    this.initialEvent,
  });

  final String eventId;
  final Event? initialEvent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uidAsync = ref.watch(uidProvider);
    final uidState = catchAsyncStateFromAsyncValue(uidAsync);
    final watchedUid = uidState.value;
    final eventAsync = ref.watch(watchEventProvider(eventId));
    final planAsync = ref.watch(watchEventSuccessPlanProvider(eventId));
    final referenceNowAsync = ref.watch(eventSuccessCompanionClockProvider);
    final referenceNow =
        catchAsyncStateFromAsyncValue(referenceNowAsync).value ??
        DateTime.now();

    final profileAsync = watchedUid == null
        ? null
        : ref.watch(watchUserProfileProvider);
    final participationAsync = watchedUid == null
        ? null
        : ref.watch(watchEventParticipationProvider(eventId, watchedUid));
    var routeState = EventSuccessCompanionRouteState.resolveCore(
      l10n: context.l10n,
      eventState: catchAsyncStateFromAsyncValue(eventAsync),
      initialEvent: initialEvent,
      uidState: uidState,
      profileState: profileAsync == null
          ? null
          : catchAsyncStateFromAsyncValue(profileAsync),
      participationState: participationAsync == null
          ? null
          : catchAsyncStateFromAsyncValue(participationAsync),
      planState: catchAsyncStateFromAsyncValue(planAsync),
      referenceNow: referenceNow,
    );

    VoidCallback companionRouteRetryCallback(
      EventSuccessCompanionRouteState state,
    ) {
      return () {
        switch (state.retryIntent) {
          case EventSuccessCompanionRetryIntent.event:
            ref.invalidate(watchEventProvider(eventId));
          case EventSuccessCompanionRetryIntent.uid:
            ref.invalidate(uidProvider);
          case EventSuccessCompanionRetryIntent.profile:
            ref.invalidate(watchUserProfileProvider);
          case EventSuccessCompanionRetryIntent.participation:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(watchEventParticipationProvider(eventId, uid));
            }
          case EventSuccessCompanionRetryIntent.plan:
            ref.invalidate(watchEventSuccessPlanProvider(eventId));
          case EventSuccessCompanionRetryIntent.arrivalMission:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(
                watchUserEventSuccessArrivalMissionProvider(
                  eventId: eventId,
                  uid: uid,
                ),
              );
            }
          case EventSuccessCompanionRetryIntent.compatibility:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(
                watchUserEventSuccessCompatibilityResponseProvider(
                  eventId: eventId,
                  uid: uid,
                ),
              );
            }
          case EventSuccessCompanionRetryIntent.feedback:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(
                watchUserEventSuccessFeedbackProvider(
                  eventId: eventId,
                  uid: uid,
                ),
              );
            }
          case EventSuccessCompanionRetryIntent.assignment:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(
                watchUserEventSuccessAssignmentProvider(
                  eventId: eventId,
                  uid: uid,
                ),
              );
            }
          case EventSuccessCompanionRetryIntent.rotationAssignment:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(
                watchUserEventSuccessRotationAssignmentProvider(
                  eventId: eventId,
                  uid: uid,
                ),
              );
            }
          case EventSuccessCompanionRetryIntent.standings:
            ref.invalidate(watchEventSuccessStandingsProvider(eventId));
          case EventSuccessCompanionRetryIntent.preference:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(
                watchUserEventSuccessPreferenceProvider(
                  eventId: eventId,
                  uid: uid,
                ),
              );
            }
          case EventSuccessCompanionRetryIntent.wingmanRequest:
            final uid = state.uid;
            if (uid != null) {
              ref.invalidate(
                watchUserEventSuccessWingmanRequestProvider(
                  eventId: eventId,
                  uid: uid,
                ),
              );
            }
          case EventSuccessCompanionRetryIntent.wingmanCandidates:
            final profile = state.profile;
            if (profile != null) {
              ref.invalidate(
                wingmanRequestCandidatesProvider(
                  eventId: eventId,
                  currentUser: profile,
                ),
              );
            }
          case null:
            break;
        }
      };
    }

    if (routeState.status != EventSuccessCompanionRouteStatus.ready) {
      return _CompanionRouteGate(
        state: routeState,
        onRetry: companionRouteRetryCallback(routeState),
      );
    }

    final event = routeState.event!;
    final uid = routeState.uid!;
    final profile = routeState.profile!;
    final participation = routeState.participation!;
    final plan = routeState.plan!;
    final attendeeIsPresent =
        participation.status == EventParticipationStatus.attended;
    if (attendeeIsPresent && !routeState.eventEnded) {
      ref.watch(maintainEventSuccessPresenceProvider(eventId));
    }
    final AsyncValue<EventSuccessLateArrivalResolution?>
    lateArrivalResolutionAsync = attendeeIsPresent
        ? ref.watch(
            watchUserEventSuccessLateArrivalResolutionProvider(
              eventId: eventId,
              uid: uid,
            ),
          )
        : const AsyncData<EventSuccessLateArrivalResolution?>(null);
    final lateArrivalResolutionState = catchAsyncStateFromAsyncValue(
      lateArrivalResolutionAsync,
    );
    final AsyncValue<EventSuccessLayout?> spatialLayoutAsync =
        plan.layoutId != null &&
            plan.structureConfig.unitKind != EventSuccessUnitKind.wholeGroup
        ? ref.watch(eventSuccessSpatialLayoutProvider(eventId))
        : const AsyncData<EventSuccessLayout?>(null);
    final spatialLayoutState = catchAsyncStateFromAsyncValue(
      spatialLayoutAsync,
    );
    final AsyncValue<EventSuccessArrivalMission?> arrivalMissionAsync =
        routeState.firstHelloAvailable
        ? ref.watch(
            watchUserEventSuccessArrivalMissionProvider(
              eventId: eventId,
              uid: uid,
            ),
          )
        : const AsyncData<EventSuccessArrivalMission?>(null);

    // Wave 2: arrival mission resolves before the attendee moment so First
    // Hello can preempt questionnaire/check-in when the module is enabled.
    routeState = routeState.withArrivalMission(
      catchAsyncStateFromAsyncValue(arrivalMissionAsync),
    );
    if (routeState.status != EventSuccessCompanionRouteStatus.ready) {
      return _CompanionRouteGate(
        state: routeState,
        onRetry: companionRouteRetryCallback(routeState),
      );
    }

    final AsyncValue<EventSuccessCompatibilityResponse?> compatibilityAsync =
        !routeState.firstHelloAvailable &&
            routeState.runtime!.canUseCompatibilityQuestionnaire(
              participationStatus: participation.status,
              eventEnded: routeState.eventEnded,
            )
        ? ref.watch(
            watchUserEventSuccessCompatibilityResponseProvider(
              eventId: eventId,
              uid: uid,
            ),
          )
        : const AsyncData<EventSuccessCompatibilityResponse?>(null);

    // Wave 2: compatibility response, resolved before the attendee moment.
    routeState = routeState.withCompatibilityResponse(
      catchAsyncStateFromAsyncValue(compatibilityAsync),
    );
    if (routeState.status != EventSuccessCompanionRouteStatus.ready) {
      return _CompanionRouteGate(
        state: routeState,
        onRetry: companionRouteRetryCallback(routeState),
      );
    }

    final attendeeMoment = routeState.attendeeMoment!;
    final AsyncValue<EventSuccessPreference?> preferenceAsync =
        attendeeMoment.showPreCheckInPlanning ||
            routeState.shouldLoadAssignment ||
            routeState.shouldLoadRotations
        ? ref.watch(
            watchUserEventSuccessPreferenceProvider(eventId: eventId, uid: uid),
          )
        : const AsyncData<EventSuccessPreference?>(null);
    final preferenceState = catchAsyncStateFromAsyncValue(preferenceAsync);
    final microPodsOptedOut = preferenceState.value?.microPodsOptedOut ?? false;
    final guidedRotationsOptedOut =
        preferenceState.value?.guidedRotationsOptedOut ?? false;
    final AsyncValue<EventSuccessFeedback?> feedbackAsync =
        routeState.shouldLoadFeedback
        ? ref.watch(
            watchUserEventSuccessFeedbackProvider(eventId: eventId, uid: uid),
          )
        : const AsyncData<EventSuccessFeedback?>(null);
    final AsyncValue<List<PublicProfile>> candidatesAsync =
        routeState.shouldLoadWingmanRequest
        ? ref.watch(
            wingmanRequestCandidatesProvider(
              eventId: eventId,
              currentUser: profile,
            ),
          )
        : const AsyncData(<PublicProfile>[]);
    final AsyncValue<EventSuccessWingmanRequest?> wingmanRequestAsync =
        routeState.shouldLoadWingmanRequest
        ? ref.watch(
            watchUserEventSuccessWingmanRequestProvider(
              eventId: eventId,
              uid: uid,
            ),
          )
        : const AsyncData<EventSuccessWingmanRequest?>(null);
    final AsyncValue<EventSuccessAssignment?> assignmentAsync =
        routeState.shouldLoadAssignment &&
            !preferenceState.isLoading &&
            !microPodsOptedOut
        ? ref.watch(
            watchUserEventSuccessAssignmentProvider(eventId: eventId, uid: uid),
          )
        : const AsyncData<EventSuccessAssignment?>(null);
    final AsyncValue<EventSuccessAssignment?> rotationAsync =
        routeState.shouldLoadRotations &&
            !preferenceState.isLoading &&
            !guidedRotationsOptedOut
        ? ref.watch(
            watchUserEventSuccessRotationAssignmentProvider(
              eventId: eventId,
              uid: uid,
            ),
          )
        : const AsyncData<EventSuccessAssignment?>(null);
    final AsyncValue<EventSuccessStandings?> standingsAsync =
        routeState.shouldLoadStandings
        ? ref.watch(watchEventSuccessStandingsProvider(eventId))
        : const AsyncData<EventSuccessStandings?>(null);
    final feedbackState = catchAsyncStateFromAsyncValue(feedbackAsync);
    final candidatesState = catchAsyncStateFromAsyncValue(candidatesAsync);
    final wingmanRequestState = catchAsyncStateFromAsyncValue(
      wingmanRequestAsync,
    );
    final assignmentState = catchAsyncStateFromAsyncValue(assignmentAsync);
    final rotationState = catchAsyncStateFromAsyncValue(rotationAsync);
    final standingsState = catchAsyncStateFromAsyncValue(standingsAsync);

    // Wave 3: moment-specific feedback, preference, host help, and assignments.
    routeState = routeState.withMomentData(
      feedbackState: feedbackState,
      preferenceState: preferenceState,
      wingmanCandidatesState: candidatesState,
      wingmanRequestState: wingmanRequestState,
      assignmentState: assignmentState,
      rotationState: rotationState,
      standingsState: standingsState,
    );
    if (routeState.status != EventSuccessCompanionRouteStatus.ready) {
      return _CompanionRouteGate(
        state: routeState,
        onRetry: companionRouteRetryCallback(routeState),
      );
    }

    final assignment = routeState.assignment;
    final rotationAssignment = routeState.rotationAssignment;
    final peerUidsKey = assignment == null
        ? ''
        : eventSuccessPeerUidsKey(assignment.allPeerUids);
    final peersAsync = peerUidsKey.isEmpty
        ? const AsyncData(<PublicProfile>[])
        : ref.watch(eventSuccessAssignmentPeerProfilesProvider(peerUidsKey));
    final peersState = catchAsyncStateFromAsyncValue(peersAsync);
    final rotationPeerUidsKey = rotationAssignment == null
        ? ''
        : eventSuccessPeerUidsKey(rotationAssignment.allPeerUids);
    final rotationPeersAsync = rotationPeerUidsKey.isEmpty
        ? const AsyncData(<PublicProfile>[])
        : ref.watch(
            eventSuccessAssignmentPeerProfilesProvider(rotationPeerUidsKey),
          );
    final rotationPeersState = catchAsyncStateFromAsyncValue(
      rotationPeersAsync,
    );
    final compatibilityMutation = ref.watch(
      EventSuccessController.compatibilityResponseMutation,
    );
    final feedbackMutation = ref.watch(EventSuccessController.feedbackMutation);
    final wingmanRequestMutation = ref.watch(
      EventSuccessController.wingmanRequestMutation,
    );
    final firstHelloStartMutation = ref.watch(
      EventSuccessController.firstHelloStartMutation,
    );
    final firstHelloCompleteMutation = ref.watch(
      EventSuccessController.firstHelloCompleteMutation,
    );
    final selfCheckInMutation = ref.watch(
      EventBookingController.selfCheckInMutation,
    );
    final microPodsOptOutMutation = ref.watch(
      EventSuccessController.microPodsOptOutMutation,
    );
    final guidedRotationsOptOutMutation = ref.watch(
      EventSuccessController.guidedRotationsOptOutMutation,
    );

    // Surface companion action failures (feedback, host help, opt-outs, first
    // hello, match clues). These run as fire-and-forget mutations from the
    // cards, so without these listeners a failed write would be silent.
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        EventSuccessController.feedbackMutation,
        EventSuccessController.compatibilityResponseMutation,
        EventSuccessController.wingmanRequestMutation,
        EventSuccessController.firstHelloStartMutation,
        EventSuccessController.firstHelloCompleteMutation,
        EventBookingController.selfCheckInMutation,
        EventSuccessController.microPodsOptOutMutation,
        EventSuccessController.guidedRotationsOptOutMutation,
      ],
    );
    return EventSuccessCompanionScreen(
      event: event,
      plan: plan,
      spatialLayout: spatialLayoutState.value,
      userProfile: profile,
      participation: participation,
      wingmanRequestCandidates: routeState.wingmanRequestCandidates,
      wingmanRequest: routeState.wingmanRequest,
      compatibilityResponse: routeState.compatibilityResponse,
      existingFeedback: routeState.feedback,
      assignment: assignment,
      assignmentPeerProfiles: peersState.value ?? const <PublicProfile>[],
      assignmentPeersLoading: peersState.isLoading,
      microPodsOptedOut: routeState.microPodsOptedOut,
      rotationAssignment: rotationAssignment,
      standings: routeState.standings,
      rotationPeerProfiles: rotationPeersState.value ?? const <PublicProfile>[],
      rotationPeersLoading: rotationPeersState.isLoading,
      guidedRotationsOptedOut: routeState.guidedRotationsOptedOut,
      lateArrivalResolution: lateArrivalResolutionState.value,
      arrivalMission: routeState.activeArrivalMission,
      now: routeState.referenceNow!,
      compatibilityActionState: CompatibilityQuestionnaireActionState(
        isSaving: compatibilityMutation.isPending,
        error: compatibilityMutation.hasError
            ? (compatibilityMutation as MutationError).error
            : null,
      ),
      firstHelloActionState: FirstHelloActionState(
        startPending: firstHelloStartMutation.isPending,
        completePending: firstHelloCompleteMutation.isPending,
        skipPending: selfCheckInMutation.isPending,
      ),
      selfCheckInActionState: SelfCheckInActionState(
        isCheckingIn: selfCheckInMutation.isPending,
      ),
      isSavingMicroPodsOptOut: microPodsOptOutMutation.isPending,
      isSavingGuidedRotationsOptOut: guidedRotationsOptOutMutation.isPending,
      wingmanActionState: WingmanRequestActionState(
        isSaving: wingmanRequestMutation.isPending,
      ),
      feedbackActionState: EventSuccessFeedbackActionState(
        isSaving: feedbackMutation.isPending,
      ),
      onSaveCompatibilityAnswers: (answerIds) async {
        await EventSuccessController.compatibilityResponseMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .saveCompatibilityResponse(
                event: event,
                answerIds: answerIds,
                questionnaireConfig: plan.questionnaireConfig,
              ),
        );
      },
      onStartArrivalMission: () async {
        final venueSessionToken = await showCatchBottomSheet<String>(
          context: context,
          builder: (context) => EventCheckInQrScannerSheet(eventId: event.id),
        );
        if (venueSessionToken == null || !context.mounted) return;
        await EventSuccessController.firstHelloStartMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .startFirstHelloMission(
                event: event,
                venueSessionToken: venueSessionToken,
              ),
        );
      },
      onCompleteArrivalMission: (mission, answerId) async {
        await EventSuccessController.firstHelloCompleteMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .completeFirstHelloMission(
                event: event,
                mission: mission,
                answerId: answerId,
              ),
        );
      },
      onSkipArrivalMission: () async {
        final venueSessionToken = await showCatchBottomSheet<String>(
          context: context,
          builder: (context) => EventCheckInQrScannerSheet(eventId: event.id),
        );
        if (venueSessionToken == null || !context.mounted) return;
        await EventBookingController.selfCheckInMutation.run(
          ref,
          (tx) => tx
              .get(eventBookingControllerProvider.notifier)
              .selfCheckIn(
                eventId: event.id,
                venueSessionToken: venueSessionToken,
              ),
        );
      },
      onSetMicroPodsIncluded: (include) {
        EventSuccessController.microPodsOptOutMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .setMicroPodsOptOut(event: event, optedOut: !include),
        );
      },
      onSetGuidedRotationsIncluded: (include) {
        EventSuccessController.guidedRotationsOptOutMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .setGuidedRotationsOptOut(event: event, optedOut: !include),
        );
      },
      onSaveWingmanRequest: (target, note) async {
        await EventSuccessController.wingmanRequestMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .saveWingmanRequest(event: event, target: target, note: note),
        );
      },
      onWithdrawWingmanRequest: () async {
        await EventSuccessController.wingmanRequestMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .withdrawWingmanRequest(event: event),
        );
      },
      onSubmitFeedback: (feedback) async {
        await EventSuccessController.feedbackMutation.run(
          ref,
          (tx) => tx
              .get(eventSuccessControllerProvider.notifier)
              .submitFeedback(feedback),
        );
      },
      onSelfCheckIn: (venueSessionToken) async {
        unawaited(
          ref
              .read(eventSuccessLiveEffectsControllerProvider)
              .play(EventSuccessLiveEffectKind.liveEntry),
        );
        await EventBookingController.selfCheckInMutation.run(
          ref,
          (tx) => tx
              .get(eventBookingControllerProvider.notifier)
              .selfCheckIn(
                eventId: event.id,
                venueSessionToken: venueSessionToken,
              ),
        );
      },
      onPlayLiveEffect: (kind) =>
          ref.read(eventSuccessLiveEffectsControllerProvider).play(kind),
      onPlayAmbientBed: (bed) => ref
          .read(eventSuccessLiveEffectsControllerProvider)
          .playAmbientBed(bed),
    );
  }
}

class _CompanionRouteGate extends StatelessWidget {
  const _CompanionRouteGate({required this.state, required this.onRetry});

  final EventSuccessCompanionRouteState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => switch (state.status) {
    EventSuccessCompanionRouteStatus.loading => CompanionSkeleton(
      event: state.event,
    ),
    EventSuccessCompanionRouteStatus.message => CompanionEmptyState(
      reason: state.message!.reason,
      title: state.message!.title,
      message: state.message!.message,
      event: state.event,
    ),
    EventSuccessCompanionRouteStatus.error => CompanionErrorState(
      error: state.error!,
      errorContext: state.retryIntent == EventSuccessCompanionRetryIntent.uid
          ? AppErrorContext.auth
          : AppErrorContext.event,
      onRetry: onRetry,
      event: state.event,
    ),
    EventSuccessCompanionRouteStatus.ready => const SizedBox.shrink(),
  };
}

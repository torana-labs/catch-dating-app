import 'dart:async';

import 'package:catch_host_app/events/rehearsal_late_join_section.dart';
import 'package:catch_host_app/events/rehearsal_late_join_sheet.dart';
import 'package:catch_host_app/events/rehearsal_late_join_state.dart';
import 'package:catch_host_app/events/rehearsal_practice_actions.dart';
import 'package:catch_host_app/events/widgets/host_awaited_body.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_delivery_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_groups_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_help_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_practice_role_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_practice_role_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_room_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_settings_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_staff_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_steps_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_sweep_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_guest_link_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_setup_section.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_simulator_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Practice tools, on the night theme: what a rehearsal adds to the
/// rebuilt console, the way Night tools adds to a real night. The
/// rehearsal's run and virtual clock, made-up guests' behaviour and
/// faults, the seats, the help, delivery and sweep queues, settings, late joiner
/// directions and automatic updates, groups and
/// checkpoints, staff and the role to practise as, the guest phone link,
/// setup, the roster and the recap. Each section is the rehearsal's own,
/// reused as it is, and runs only rehearsal commands.
class HostRehearsalPracticeToolsScreen extends ConsumerWidget {
  const HostRehearsalPracticeToolsScreen({
    super.key,
    required this.organizerId,
    required this.sessionId,
  });

  final String organizerId;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final read = ref.watch(eventRehearsalProvider(sessionId));
    final rehearsal = catchAsyncStateFromAsyncValue(read).value;
    final gone = read.error is DocumentNotFoundException;
    final staff = rehearsal?.staffReview;
    final role = staff == null
        ? null
        : ref.watch(
            eventRehearsalPracticeRoleControllerProvider((
              sessionId: sessionId,
              clockId: staff.clockId,
            )),
          );
    final busy = ref.watch(hostRehearsalPracticeBusyProvider(sessionId));
    keepNewestMutationFailure(ref, HostRehearsalPracticeActions.mutations);
    final failures = {
      for (final mutation in HostRehearsalPracticeActions.mutations)
        mutation: failedMutationError(ref.watch(mutation)),
    };
    final actions = HostRehearsalPracticeActions(
      context: context,
      ref: ref,
      organizerId: organizerId,
      sessionId: sessionId,
    );
    return CatchRoot(
      theme: CatchThemeMode.night,
      child: CatchScreen(
        key: const ValueKey<String>('host-rehearsal-practice-tools-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostLiveBack),
          kicker: rehearsal?.session.setup.title,
          title: l10n.hostEventsRehearsalPracticeTools,
        ),
        body: rehearsal == null
            ? HostAwaitedBody(
                error: gone ? null : read.error,
                missing: gone,
                onRetry: () =>
                    ref.invalidate(eventRehearsalProvider(sessionId)),
                failed: l10n.hostEventsRehearsalErrorTitle,
                gone: l10n.hostEventsRehearsalGone,
              )
            : CatchPageBody.sections(
                hostRehearsalPracticeTools(
                  rehearsal,
                  role: role,
                  busy: busy,
                  failures: failures,
                  actions: actions,
                  onLateJoiner: (actorId) => ref
                      .read(hostRehearsalLateJoinActionsProvider)
                      .open(context, sessionId: sessionId, actorId: actorId),
                ),
              ),
      ),
    );
  }
}

/// The practice tools [rehearsal] uses, in the order the screen shows
/// them. [role] is the staff role being practised; null is the host.
/// [failures] says why a command did not go through, and each shows in the
/// section that runs it. [onLateJoiner] opens the late joiner sheet for one made-up guest.
List<Widget> hostRehearsalPracticeTools(
  EventRehearsalBootstrap rehearsal, {
  required String? role,
  required bool busy,
  required Map<Mutation<dynamic>, Object?> failures,
  required HostRehearsalPracticeActions actions,
  ValueChanged<String>? onLateJoiner,
}) {
  final session = rehearsal.session;
  final staff = rehearsal.staffReview;
  return [
    EventRehearsalRunSection(
      session: session,
      isLoading: busy,
      error: failures[EventRehearsalController.controlMutation],
      onControl: (action, minutes) =>
          actions.control(session, action, minutes: minutes),
    ),
    EventRehearsalSimulatorBody(
      rehearsal: rehearsal,
      isLoading: busy,
      error: failures[EventRehearsalController.behaviorMutation],
      onBehavior: (actorId, behavior) =>
          actions.behave(session, actorId, behavior),
      onFault: (fault) => actions.fault(session, fault),
    ),
    // Only a manager moves seats on the night.
    if (role == null && rehearsalHasRoom(rehearsal))
      EventRehearsalRoomSection(rehearsal: rehearsal),
    // Guest list checks, missing details and group changes are the host's.
    if (role == null) EventRehearsalStepsSection(rehearsal: rehearsal),
    EventRehearsalHelpSection(sessionId: session.id, practiceOperatorId: role),
    EventRehearsalDeliverySection(
      sessionId: session.id,
      practiceOperatorId: role,
    ),
    if (session.setup.modules.contains(EventRehearsalModule.accountability))
      EventRehearsalSweepSection(
        rehearsal: rehearsal,
        practiceOperatorId: role,
      ),
    if (rehearsal.settingsReview case final review? when role == null)
      EventRehearsalSettingsSection(sessionId: session.id, review: review),
    // Late joiner directions and automation are the host's alone.
    if (role == null &&
        rehearsal.settingsReview != null &&
        onLateJoiner != null &&
        hostRehearsalLateJoinOpen(rehearsal))
      HostRehearsalLateJoinSection(rehearsal: rehearsal, onOpen: onLateJoiner),
    if ((rehearsal.movementReview?.groups.isNotEmpty ?? false) &&
        (session.setup.movementSimulation?.itinerary.any(
              (stop) => stop.location != null,
            ) ??
            false))
      EventRehearsalMovementSection(
        rehearsal: rehearsal,
        practiceOperatorId: role,
      ),
    if (rehearsal.membershipReviews?.rows.any(
          (row) => row.facts.groups.isNotEmpty,
        ) ??
        false)
      EventRehearsalGroupsSection(
        rehearsal: rehearsal,
        practiceOperatorId: role,
      ),
    if (staff != null) ...[
      EventRehearsalPracticeRoleSection(
        scope: (sessionId: session.id, clockId: staff.clockId),
      ),
      EventRehearsalStaffSection(sessionId: session.id),
    ],
    EventRehearsalGuestLinkSection(
      guestUrl: rehearsal.guestUrl,
      isLoading: busy,
      error:
          failures[EventRehearsalController.shareMutation] ??
          failures[EventRehearsalController.guestLinkMutation],
      onCopy: () => unawaited(actions.copyGuestLink(rehearsal.guestUrl)),
      onShare: () => actions.shareGuestLink(rehearsal.guestUrl),
      onRotate: () => unawaited(actions.rotateGuestLink()),
    ),
    EventRehearsalSetupSection(
      session: session,
      onSave: actions.saveSetup,
      error: failures[EventRehearsalController.setupMutation],
    ),
    EventRehearsalRosterSection(rehearsal: rehearsal),
    EventRehearsalRecapSection(
      rehearsal: rehearsal,
      isLoading: busy,
      error:
          failures[EventRehearsalController.resetMutation] ??
          failures[EventRehearsalController.forkMutation] ??
          failures[EventRehearsalController.exportMutation],
      onReset: () => unawaited(actions.reset()),
      onFork: () => unawaited(actions.fork()),
      onExport: () => unawaited(actions.export()),
    ),
  ];
}

/// Opens practice tools over the practice console.
void openHostRehearsalPracticeTools(
  BuildContext context, {
  required String organizerId,
  required String sessionId,
}) => unawaited(
  context.pushNamed(
    Routes.hostEventRehearsalPracticeToolsScreen.name,
    pathParameters: {'organizerId': organizerId, 'sessionId': sessionId},
  ),
);

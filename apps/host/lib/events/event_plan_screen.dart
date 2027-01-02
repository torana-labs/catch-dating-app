import 'dart:async';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_formats/domain/event_run_settings.dart';
import 'package:catch_formats/domain/event_success_activity_profile.dart';
import 'package:catch_formats/domain/event_success_feature_state.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_host_app/events/event_commands_controller.dart';
import 'package:catch_host_app/events/event_plan_body.dart';
import 'package:catch_host_app/events/event_plan_controller.dart';
import 'package:catch_host_app/events/event_plan_state.dart';
import 'package:catch_host_app/events/event_plan_step_controller.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/widgets/event_guest_options_section.dart';
import 'package:catch_host_app/events/widgets/event_plan_step_sheet.dart';
import 'package:catch_host_app/live/assistance/event_success_readiness_field.dart';
import 'package:catch_host_app/live/assistance/event_success_room_setup_section.dart';
import 'package:catch_host_app/live/assistance/event_success_target_attendees_field.dart';
import 'package:catch_host_app/live/assistance/widgets/event_run_settings_editor.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The plan for the night: the format, its run of show, teams and tables
/// and the night's options, with Save the plan and Undo while the plan is
/// still being set up, and Rehearse in the top bar.
///
/// It watches [hostEventPlanControllerProvider], keeps the options the host
/// has changed but not saved, and saves them through the live guide's
/// existing plan save. Until the night is over a step opens its editor
/// sheet and Add a step opens a new one; each save or remove is one
/// `saveEventPlanStep` command with its own request id.
class HostEventPlanScreen extends ConsumerStatefulWidget {
  const HostEventPlanScreen({super.key, required this.request});

  final HostEventRequest request;

  @override
  ConsumerState<HostEventPlanScreen> createState() =>
      _HostEventPlanScreenState();
}

class _HostEventPlanScreenState extends ConsumerState<HostEventPlanScreen> {
  final Map<HostEventPlanOption, bool> _changed = {};

  /// Guests the plan is set for and its room layout, as changed here and
  /// not yet saved; null keeps the saved value.
  int? _target;
  String? _layoutId;

  /// How the event runs, as changed here and not yet saved.
  EventSuccessHostDraft? _run;

  /// What guests get, as switched here, until the plan's own read holds it.
  _GuestOptions? _guestOptions;

  /// One request id per edit, so a retry cannot apply it twice.
  String? _stepRequestId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final request = widget.request;
    final state = ref.watch(hostEventPlanControllerProvider(request));
    ref.listen(hostEventPlanControllerProvider(request), (_, _) {
      if (_guestOptions?.saved ?? false) setState(() => _guestOptions = null);
    });
    final savePlan = ref.watch(HostEventCommands.savePlanMutation);
    final options = {...state.options, ..._changed};
    final plan = state.plan;
    final profile = state.profile;
    final run = _run ?? plan?.hostDraft;
    final saveGuests = ref.watch(HostEventCommands.guestOptionsMutation);
    final target = _target ?? state.targetAttendees;
    final layoutId = _layoutId ?? state.layoutId;
    final dirty =
        _changed.entries.any(
          (entry) => state.options[entry.key] != entry.value,
        ) ||
        (_target != null && _target != state.targetAttendees) ||
        (_layoutId != null && _layoutId != state.layoutId) ||
        (_run != null && _planToSave(plan, profile) != plan);
    final organizerId = state.organizerId;
    final layouts =
        organizerId == null || state.unitKind == EventSuccessUnitKind.wholeGroup
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(watchOrganizerEventSuccessLayoutsProvider(organizerId)),
          );
    final upsertLayout = ref.watch(EventSuccessController.upsertLayoutMutation);
    // Before the night: what the plan still lacks, how many guests it is
    // set for and, when guests sit at tables or in teams, the room layout,
    // all as the old event screen's setup drew them.
    final setup = <Widget>[
      if (plan != null && profile != null && run != null) ...[
        HostEventGuestOptionsSection(
          offered: eventRunMessagesOffered
              ? plan.hostDraft.messagesFor(profile)
              : const {},
          messages: _guestOptions?.messages ?? plan.messages,
          guestPhotos: _guestOptions?.guestPhotos ?? plan.guestPhotos,
          saveError: failedMutationError(saveGuests),
          onChanged: (messages, {required guestPhotos}) => unawaited(
            _saveGuestOptions(_GuestOptions(messages, guestPhotos)),
          ),
        ),
        if (state.editable || run.hasContests)
          EventRunSettingsEditor(
            draft: run,
            formatOutcome: profile.unitOutcome,
            enabled: state.editable,
            onChanged: (change) => setState(() => _run = change(run)),
          ),
      ],
      if (plan != null &&
          (state.readinessIssues.isNotEmpty ||
              (target != null &&
                  state.capacityMin != null &&
                  state.capacityMax != null)))
        CatchSection(
          key: const ValueKey<String>('host-event-plan-setup'),
          title: l10n.eventSuccessEventSuccessSetupBodyTitleBeforeTheEvent,
          children: [
            if (state.readinessIssues.isNotEmpty)
              EventSuccessReadinessField(issues: state.readinessIssues),
            if (target != null &&
                state.capacityMin != null &&
                state.capacityMax != null)
              EventSuccessTargetAttendeesField(
                value: target,
                recommendedMin: state.capacityMin!,
                recommendedMax: state.capacityMax!,
                enabled: state.editable,
                onChanged: (value) => setState(() => _target = value),
              ),
          ],
        ),
      if (layouts != null)
        EventSuccessRoomSetupSection(
          key: const ValueKey<String>('host-event-plan-room'),
          layoutsState: layouts,
          selectedLayoutId: layoutId,
          usesWholeGroup: false,
          enabled: state.editable,
          isSavingLayout: upsertLayout.isPending,
          saveError: failedMutationError(upsertLayout),
          onSelected: (id) => setState(() => _layoutId = id),
          onSaveLayout: (layout) =>
              EventSuccessController.upsertLayoutMutation.run(
                ref,
                (tx) => tx
                    .get(eventSuccessControllerProvider.notifier)
                    .upsertLayout(organizerId: organizerId!, layout: layout),
              ),
        ),
    ];
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-plan-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          title: l10n.hostEventsLinkPlan,
          kicker: state.eventTitle,
          action: CatchTopBarAction(
            label: l10n.hostEventsPlanRehearse,
            onPressed: () => context.pushNamed(
              Routes.hostEventRehearsalStartScreen.name,
              pathParameters: {'organizerId': request.organizerId},
              queryParameters: {'eventId': request.eventId},
            ),
          ),
        ),
        body: HostEventPlanBody(
          state: state,
          options: options,
          setup: setup,
          onOption: (option, on) => setState(() => _changed[option] = on),
          onRetry: () {
            ref.invalidate(watchEventProvider(request.eventId));
            ref.invalidate(watchEventSuccessPlanProvider(request.eventId));
          },
          onEditStep: (index) => _openStep(state, index),
          onAddStep: () => _openStep(state, null),
          onEditEvent: () => context.pushNamed(
            Routes.hostAppEditEventScreen.name,
            pathParameters: {
              'organizerId': request.organizerId,
              'eventId': request.eventId,
            },
          ),
        ),
        dock: !state.editable || plan == null
            ? null
            : CatchDock(
                header: savePlan is MutationError
                    ? CatchLocalizedErrorBanner.mutation(
                        mutation: savePlan,
                        context: AppErrorContext.event,
                      )
                    : null,
                primary: CatchDockAction(
                  label: l10n.hostEventsPlanSave,
                  loading: savePlan.isPending,
                  onPressed: dirty ? () => unawaited(_save(options)) : null,
                ),
                secondary: CatchDockAction(
                  label: l10n.hostEventsPlanUndo,
                  onPressed: dirty ? _undo : null,
                ),
              ),
      ),
    );
  }

  void _undo() {
    HostEventCommands.savePlanMutation.reset(ref);
    setState(() {
      _changed.clear();
      _target = null;
      _layoutId = null;
      _run = null;
    });
  }

  /// Opens the editor on the step at [index], or on a new last step.
  void _openStep(HostEventPlanState state, int? index) {
    // What went wrong with another step says nothing about this one.
    HostEventPlanCommands.saveStepMutation.reset(ref);
    _stepRequestId = null;
    final steps = state.planSteps;
    final isNew = index == null;
    final step = isNew
        ? EventSuccessPlanStep(
            stepId: 'host-${DateTime.now().microsecondsSinceEpoch}',
            title: '',
            durationMinutes: 10,
          )
        : steps[index];
    unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (sheetContext) => Consumer(
          builder: (_, ref, _) {
            final save = ref.watch(HostEventPlanCommands.saveStepMutation);
            Future<void> run(HostEventPlanStepEdit edit) async {
              if (!await _saveStep(edit) || !sheetContext.mounted) return;
              Navigator.of(sheetContext).pop();
            }

            return HostEventPlanStepSheet(
              step: step,
              isNew: isNew,
              saving: save.isPending,
              saveError: failedMutationError(save),
              onSave: (step) => unawaited(
                run(
                  isNew
                      ? HostEventPlanStepAdd(step, atIndex: steps.length)
                      : HostEventPlanStepChange(step),
                ),
              ),
              onRemove: state.steps.length > 1
                  ? () => unawaited(run(HostEventPlanStepRemove(step.stepId)))
                  : null,
            );
          },
        ),
      ),
    );
  }

  /// Whether the edit went through.
  Future<bool> _saveStep(HostEventPlanStepEdit edit) async {
    final state = ref.read(hostEventPlanControllerProvider(widget.request));
    final plan = state.plan;
    if (plan == null) return false;
    final saved = context.l10n.hostEventsPlanStepSaved;
    final requestId = _stepRequestId ??= hostEventRequestId();
    try {
      await HostEventPlanCommands.saveStepMutation.run(
        ref,
        (tx) => tx
            .get(hostEventPlanCommandsProvider.notifier)
            .saveStep(
              eventId: widget.request.eventId,
              requestId: requestId,
              expectedLiveControlRevision: state.liveControlRevision,
              currentSteps: state.planSteps,
              hasOverrides: plan.stepOverrides?.isNotEmpty ?? false,
              edit: edit,
            ),
      );
    } on Object {
      // The mutation's error shows beside what saves it.
      return false;
    }
    _stepRequestId = null;
    if (mounted) showCatchNotice(context, saved);
    return true;
  }

  /// The saved plan run the way the host has it now.
  EventSuccessPlan? _planToSave(
    EventSuccessPlan? plan,
    EventSuccessActivityProfile? profile,
  ) {
    final run = _run;
    return run == null || profile == null
        ? plan
        : plan?.runningAs(run, profile);
  }

  /// Each change holds the ones before it, so the last one is what stays.
  Future<void> _saveGuestOptions(_GuestOptions options) async {
    setState(() => _guestOptions = options);
    var saved = false;
    try {
      await HostEventCommands.guestOptionsMutation.run(
        ref,
        (tx) => tx
            .get(hostEventCommandsProvider.notifier)
            .saveGuestOptions(
              eventId: widget.request.eventId,
              messages: options.messages,
              guestPhotos: options.guestPhotos,
            ),
      );
      saved = true;
    } on Object {
      // The mutation's error shows beside what saves it.
    }
    if (!mounted || !identical(_guestOptions, options)) return;
    final plan = ref.read(hostEventPlanControllerProvider(widget.request)).plan;
    setState(
      () => _guestOptions = saved && !options.isIn(plan)
          ? (options..saved = true)
          : null,
    );
  }

  Future<void> _save(Map<HostEventPlanOption, bool> options) async {
    final state = ref.read(hostEventPlanControllerProvider(widget.request));
    final plan = _planToSave(state.plan, state.profile);
    if (plan == null) return;
    final saved = context.l10n.hostEventsPlanSaved;
    try {
      await HostEventCommands.savePlanMutation.run(
        ref,
        (tx) => tx
            .get(hostEventCommandsProvider.notifier)
            .savePlan(
              plan.copyWith(
                targetAttendeeCount: _target ?? plan.targetAttendeeCount,
                layoutId: _layoutId ?? plan.layoutId,
              ),
              options,
            ),
      );
    } on Object {
      // The mutation's error shows beside what saves it.
      return;
    }
    if (!mounted) return;
    setState(() {
      _changed.clear();
      _target = null;
      _layoutId = null;
      _run = null;
    });
    showCatchNotice(context, saved);
  }
}

/// What guests get from the event, as switched here.
class _GuestOptions {
  _GuestOptions(this.messages, this.guestPhotos);

  final Set<EventRunMessage> messages;
  final bool guestPhotos;

  /// It is saved, and only the plan's own read is still behind it.
  bool saved = false;

  bool isIn(EventSuccessPlan? plan) =>
      plan != null &&
      plan.guestPhotos == guestPhotos &&
      setEquals(plan.messages, messages);
}

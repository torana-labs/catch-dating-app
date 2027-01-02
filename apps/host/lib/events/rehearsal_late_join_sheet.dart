import 'dart:async';

import 'package:catch_host_app/events/rehearsal_late_join_form.dart';
import 'package:catch_host_app/events/rehearsal_late_join_message_section.dart';
import 'package:catch_host_app/events/rehearsal_late_join_state.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_limits_section.dart'
    show chooseRuntimeTime;
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_editor.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_settings_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_settings_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_view.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_live/domain/event_rehearsal_publication.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'rehearsal_late_join_sheet.g.dart';

/// Opens the late joiner sheet for one made-up guest, over practice tools.
///
/// The sheet reads the host's rehearsal assistance review
/// ([eventRehearsalAssistanceProvider]) and the chosen group's movement
/// review ([eventRehearsalMovementProvider]). It writes through the
/// assistance editor ([EventRehearsalAssistanceEditor]), which sends
/// `controlEventRehearsal` assistance commands: `publish` (Publish
/// directions), `configureAutomation` (Save update settings),
/// `pauseAutomation`, `resumeAutomation`, `dispatch` (Send in practice)
/// and `receipt` (a later report for one attempt). The editor keeps one
/// unresolved command per rehearsal and retries it unchanged.
@riverpod
HostRehearsalLateJoinActions hostRehearsalLateJoinActions(Ref ref) =>
    HostRehearsalLateJoinActions(ref);

/// Opens the late joiner sheet; see [HostRehearsalLateJoinActions.open].
class HostRehearsalLateJoinActions {
  HostRehearsalLateJoinActions(this._ref);

  final Ref _ref;

  /// Refreshes the assistance review, unless a command is still
  /// unresolved, and opens the sheet for [actorId].
  void open(
    BuildContext context, {
    required String sessionId,
    required String actorId,
  }) {
    final editor = _ref.read(eventRehearsalAssistanceEditorProvider(sessionId));
    final query = eventRehearsalAssistanceProvider(sessionId);
    // A fresh review, unless a command is still unresolved.
    if ((editor is! RehearsalAssistanceForm || editor.canReload) &&
        _ref.read(query.exists)) {
      _ref.read(query.notifier).reload();
    }
    unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) =>
            HostRehearsalLateJoinSheet(sessionId: sessionId, actorId: actorId),
      ),
    );
  }
}

/// The late joiner sheet for one made-up guest; see
/// [HostRehearsalLateJoinActions.open] for what it reads and writes.
class HostRehearsalLateJoinSheet extends ConsumerStatefulWidget {
  const HostRehearsalLateJoinSheet({
    super.key,
    required this.sessionId,
    required this.actorId,
  });

  final String sessionId;
  final String actorId;

  @override
  ConsumerState<HostRehearsalLateJoinSheet> createState() =>
      _HostRehearsalLateJoinSheetState();
}

class _HostRehearsalLateJoinSheetState
    extends ConsumerState<HostRehearsalLateJoinSheet> {
  HostRehearsalLateJoinChoices? _choices;

  /// Why the last command could not start.
  Object? _startError;

  /// Commands pressed while another was on its way or the run was read again,
  /// oldest first. A run takes one at a time.
  final _waiting = <_LateJoinCommand>[];

  /// What the next command starts from; null while it has to wait.
  _LateJoinReady? _ready;

  EventRehearsalAssistanceEditorProvider get _editor =>
      eventRehearsalAssistanceEditorProvider(widget.sessionId);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pageState = catchAsyncStateFromAsyncValue(
      ref.watch(eventRehearsalAssistanceProvider(widget.sessionId)),
    );
    final editorState = ref.watch(_editor);
    // What just went through is said over the sheet, wherever it is scrolled.
    ref.listen(_editor, (before, now) {
      if (now is RehearsalAssistanceForm &&
          now.phase == RehearsalAssistancePhase.applied &&
          (before is! RehearsalAssistanceForm ||
              before.phase != RehearsalAssistancePhase.applied) &&
          !_held(now)) {
        showCatchNotice(context, l10n.hostEventRehearsalUpdatesSaved);
      }
    });
    final form = editorState is RehearsalAssistanceForm ? editorState : null;
    final fresh = pageState.value;
    final review = form?.review ?? fresh;
    final snapshot = _latest(fresh?.snapshot, form?.result ?? review?.snapshot);
    final actor = snapshot?.actors
        .where((a) => a.actorId == widget.actorId)
        .firstOrNull;
    // The host's fresh read carries the settings and movement reviews a
    // command result may omit; the guest's own state is the latest read.
    final reviewed = fresh?.snapshot ?? snapshot;
    final open =
        reviewed != null &&
        reviewed.settingsReview != null &&
        hostRehearsalLateJoinOpen(reviewed);
    final choices = open && actor != null
        ? _choices ??= HostRehearsalLateJoinChoices.initial(reviewed, actor)
        : null;
    final selection = choices == null
        ? null
        : RehearsalMovementSelection(
            scope: rehearsalMovementScope(reviewed!.session, choices.groupId),
          );
    final movementState = selection == null
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(eventRehearsalMovementProvider(selection)),
          );
    final plan = choices == null
        ? null
        : _plan(
            snapshot: snapshot!,
            reviewed: reviewed!,
            actor: actor!,
            choices: choices,
            fresh: fresh,
            form: form,
            movement: movementState?.value,
            movementError: movementState?.error,
          );
    // A change without a clear answer comes first; the directions say so.
    final unanswered =
        form?.phase == RehearsalAssistancePhase.retryRequired ||
        form?.phase == RehearsalAssistancePhase.refreshRequired;
    _ready =
        fresh == null ||
            choices == null ||
            unanswered ||
            form?.phase == RehearsalAssistancePhase.submitting ||
            _reading(pageState) ||
            _reading(movementState)
        ? null
        : (
            review: fresh,
            draft: plan?.draft,
            movement: movementState?.value,
            outcomes: choices.outcomes,
          );
    if (unanswered) _waiting.clear();
    if (_ready != null && _waiting.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runNext();
      });
    }
    HostRehearsalLateJoinForm? directions;
    final List<Widget> sections;
    if (snapshot == null || actor == null) {
      final error = pageState.error;
      sections = [
        if (error == null)
          CatchSection(
            more: CatchSectionMore(
              label: l10n.hostEventsStillLoading,
              status: CatchButtonStatus.loading,
              onPressed: () {},
            ),
            children: const [],
          )
        else
          CatchLocalizedErrorBanner(error, onRetry: _reloadReview),
      ];
    } else if (plan == null || choices == null || selection == null) {
      sections = [
        CatchNotice.inline(
          body: l10n.hostEventRehearsalStaffReadOnly,
          tone: CatchNoticeTone.neutral,
        ),
      ];
    } else {
      final movement = movementState?.value;
      final draft = plan.draft;
      final settings = reviewed!.settingsReview!;
      void choose(HostRehearsalLateJoinChoices next) =>
          setState(() => _choices = next);
      final message = actor.assistanceMessage;
      directions = HostRehearsalLateJoinForm(
        view: plan.view,
        onGroup: (id) => choose(choices.copyWith(groupId: id)),
        onPoint: (id) => choose(choices.copyWith(joiningPointId: id)),
        onLater: (id) => choose(
          choices.copyWith(
            laterPointIds: choices.laterPointIds.contains(id)
                ? ({...choices.laterPointIds}..remove(id))
                : {...choices.laterPointIds, id},
          ),
        ),
        onLaterLabel: (id, label) => choose(
          choices.copyWith(laterLabels: {...choices.laterLabels, id: label}),
        ),
        onMode: (mode) => choose(choices.copyWith(mode: mode)),
        onRules: () => _openSettings(choices.groupId),
        onChannels: () => _openSettings(null),
        onDeadline: () => unawaited(
          _chooseDeadline(
            serverTime: settings.serverTime,
            eventEnd: settings.eventEnd,
          ),
        ),
        onClearDeadline: () => choose(choices.withDeadline(null)),
        onOutcomes: (outcomes) => choose(choices.copyWith(outcomes: outcomes)),
        onRetry: _retry,
        onReload: () => _reload(selection),
        onPublish: plan.canPublish && movement != null && draft != null
            ? () => _command(
                (editor, ready) => switch ((ready.draft, ready.movement)) {
                  (final draft?, final movement?) => editor.selectPublication(
                    draft,
                    movement,
                  ),
                  _ => null,
                },
              )
            : null,
        onSave: plan.canSave && movement != null && draft != null
            ? () => _command(
                (editor, ready) => switch ((ready.draft, ready.movement)) {
                  (final draft?, final movement?) => editor.selectAutomation(
                    draft,
                    ready.outcomes,
                    movement,
                  ),
                  _ => null,
                },
              )
            : null,
        onPause: fresh == null
            ? null
            : () => _command(
                (editor, _) => editor.select(
                  RehearsalPauseAutomation(actorId: actor.actorId),
                ),
              ),
        onResume: fresh == null
            ? null
            : () => _command(
                (editor, _) => editor.select(
                  RehearsalResumeAutomation(actorId: actor.actorId),
                ),
              ),
      );
      sections = [
        ...directions.sections(context),
        if (message != null) ...[
          HostRehearsalLateJoinMessageSection(
            canSend: message.lifecycle == RehearsalMessageLifecycle.active,
            busy: plan.view.running == HostRehearsalLateJoinCommand.send,
            onSend: fresh != null && !unanswered
                ? (outcome) => _command(
                    (editor, _) => editor.select(
                      RehearsalDispatchMessage(
                        actorId: actor.actorId,
                        messageId: message.messageId,
                        outcome: outcome,
                      ),
                    ),
                  )
                : null,
          ),
          if (_held(form))
            CatchNotice.inline(
              key: const ValueKey<String>('host-rehearsal-late-join-held'),
              tone: CatchNoticeTone.warning,
              body: l10n.hostPracticeMessageHeld,
            ),
          if (actor.assistanceDelivery?.conflictingEvidence ?? false)
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              body: l10n
                  .eventAssistanceDeliveryReviewReasonConflictingDeliveryEvidence,
            ),
          if (actor.assistanceDelivery?.attempts case final attempts?
              when attempts.isNotEmpty)
            HostRehearsalLateJoinReportsSection(
              attempts: attempts,
              onReport: fresh != null && !unanswered
                  ? (attemptId, outcome) => _command(
                      (editor, _) => editor.select(
                        RehearsalRecordReceipt(
                          actorId: actor.actorId,
                          messageId: message.messageId,
                          attemptId: attemptId,
                          outcome: outcome,
                        ),
                      ),
                    )
                  : null,
            ),
        ],
        if (directions.notice(l10n) case final notice?)
          CatchNotice.inline(tone: CatchNoticeTone.warning, body: notice),
      ];
    }
    final error = _startError ?? plan?.view.error;
    final canClose = editorState.canDismiss && _waiting.isEmpty;
    return PopScope(
      canPop: canClose,
      child: CatchSheet.sections(
        sections,
        title: actor?.displayName ?? l10n.hostRehearsalLateJoinTitle,
        subtitle: actor == null ? null : l10n.hostRehearsalLateJoinTitle,
        error: error == null ? null : appErrorMessage(error, l10n: l10n),
        action: directions?.save(context),
        primary: directions?.primary(context),
        secondary: CatchDockAction(
          key: const ValueKey<String>('host-rehearsal-late-join-done'),
          label: l10n.sharedActionDone,
          onPressed: canClose ? () => Navigator.of(context).pop() : null,
        ),
      ),
    );
  }

  /// The publication draft for [choices], what it would tell the guest,
  /// whether it can publish or save, and the form's view.
  ({
    RehearsalPublicationDraft? draft,
    bool canPublish,
    bool canSave,
    HostRehearsalLateJoinView view,
  })
  _plan({
    required EventRehearsalBootstrap snapshot,
    required EventRehearsalBootstrap reviewed,
    required EventRehearsalActor actor,
    required HostRehearsalLateJoinChoices choices,
    required RehearsalAssistanceReview? fresh,
    required RehearsalAssistanceForm? form,
    required RehearsalMovementPage? movement,
    required Object? movementError,
  }) {
    RehearsalPublicationDraft? draft;
    HostRehearsalLateJoinPreviewKind? kind;
    String? previewText;
    Object? previewError;
    var canPublish = false;
    var canSave = false;
    if (movement != null && fresh != null) {
      try {
        draft = choices.draft(fresh.snapshot, movement.snapshot, actor.actorId);
        switch (draft?.preview(fresh.snapshot)) {
          case RehearsalJoiningAwaitingDeparture():
            kind = HostRehearsalLateJoinPreviewKind.awaitingDeparture;
          case RehearsalJoiningOutsidePolicy(:final currentDestination):
            kind = HostRehearsalLateJoinPreviewKind.outsidePolicy;
            previewText = currentDestination.label;
          case RehearsalJoiningConfirmed(
            :final guidance,
            :final entryPermitted,
          ):
            kind = entryPermitted
                ? HostRehearsalLateJoinPreviewKind.confirmed
                : HostRehearsalLateJoinPreviewKind.entryClosed;
            previewText = guidance.text;
          case null:
            break;
        }
      } on Object catch (error) {
        previewError = error;
      }
      if (draft case final ready?) {
        canPublish = _succeeds(() => ready.prepare(fresh.snapshot));
        canSave = _succeeds(
          () => ready.configure(fresh.snapshot, choices.outcomes),
        );
      }
    }
    final message = actor.assistanceMessage;
    return (
      draft: draft,
      canPublish: canPublish,
      canSave: canSave,
      view: HostRehearsalLateJoinView(
        status: hostRehearsalLateJoinStatus(actor),
        remainingOutcomes: actor.assistanceAutomation?.remainingOutcomes,
        latestText: message?.text,
        latestReply: message?.responseLabel,
        groups: reviewed.movementReview?.groups ?? const [],
        groupId: choices.groupId,
        points: movement?.snapshot.destinations,
        pointId: movement == null
            ? null
            : choices
                  .joiningPoint(movement.snapshot)
                  ?.destination
                  .alternativeId,
        laterPointIds: choices.laterPointIds,
        laterLabels: choices.laterLabels,
        mode: choices.mode,
        rules: choices.rules(reviewed),
        routes: draft?.routes ?? const <AssistanceMessageRoute>[],
        responseDeadline: choices.responseDeadline,
        outcomes: choices.outcomes,
        previewKind: kind,
        previewText: previewText,
        phase: switch (form?.phase) {
          null || RehearsalAssistancePhase.choosing =>
            HostRehearsalLateJoinPhase.editing,
          RehearsalAssistancePhase.submitting =>
            HostRehearsalLateJoinPhase.submitting,
          RehearsalAssistancePhase.retryRequired =>
            HostRehearsalLateJoinPhase.retry,
          RehearsalAssistancePhase.refreshRequired =>
            HostRehearsalLateJoinPhase.refresh,
          RehearsalAssistancePhase.applied =>
            HostRehearsalLateJoinPhase.applied,
        },
        running: form?.phase != RehearsalAssistancePhase.submitting
            ? null
            : switch (form?.change?.command) {
                RehearsalPublishInstruction() =>
                  HostRehearsalLateJoinCommand.publish,
                RehearsalConfigureAutomation() =>
                  HostRehearsalLateJoinCommand.save,
                RehearsalDispatchMessage() => HostRehearsalLateJoinCommand.send,
                RehearsalRecordReceipt() => HostRehearsalLateJoinCommand.report,
                _ => HostRehearsalLateJoinCommand.automation,
              },
        error: form?.error ?? previewError,
        pointsError: movementError,
      ),
    );
  }

  /// Runs [command] now, or as soon as the run can take it.
  void _command(_LateJoinCommand command) {
    _waiting.add(command);
    _runNext();
    // What still waits keeps the sheet open.
    if (_waiting.isNotEmpty) setState(() {});
  }

  /// Opens the run in the assistance editor, selects the oldest command and
  /// sends it. A selection the editor refuses shows as the form's error.
  void _runNext() {
    final ready = _ready;
    if (ready == null || _waiting.isEmpty) return;
    final command = _waiting.removeAt(0);
    final editor = ref.read(_editor.notifier);
    try {
      editor.open(ready.review);
    } on Object catch (error) {
      _waiting.clear();
      setState(() => _startError = error);
      return;
    }
    if (_startError != null) setState(() => _startError = null);
    command(editor, ready);
    final state = ref.read(_editor);
    if (state is RehearsalAssistanceForm && state.change != null) {
      _ready = null;
      unawaited(editor.submit().then<void>((_) {}, onError: (Object _) {}));
    }
  }

  void _retry() => unawaited(
    ref.read(_editor.notifier).submit().then<void>((_) {}, onError: (_) {}),
  );

  void _reload(RehearsalMovementSelection selection) {
    final state = ref.read(_editor);
    if (state is RehearsalAssistanceForm && state.canReload) {
      ref.read(_editor.notifier).reload();
    } else {
      _reloadReview();
    }
    final movement = eventRehearsalMovementProvider(selection);
    if (ref.read(movement.exists)) ref.read(movement.notifier).reload();
  }

  void _reloadReview() => ref
      .read(eventRehearsalAssistanceProvider(widget.sessionId).notifier)
      .reload();

  Future<void> _chooseDeadline({
    required int serverTime,
    required int eventEnd,
  }) async {
    final before = _choices;
    if (before == null) return;
    final at = await chooseRuntimeTime(
      context,
      serverTime: serverTime,
      eventEnd: eventEnd,
      initial: before.responseDeadline ?? eventEnd,
    );
    if (!mounted || at == null || !identical(before, _choices)) return;
    setState(() => _choices = before.withDeadline(at));
  }

  /// Opens the rehearsal settings sheet: the late arrival rule for
  /// [groupId], or the practice channels and retries when null.
  void _openSettings(String? groupId) {
    final settings = eventRehearsalSettingsControllerProvider(widget.sessionId);
    final state = ref.read(settings);
    final pending =
        state is RehearsalSettingsForm &&
        {
          EventAssistancePhase.submitting,
          EventAssistancePhase.retryRequired,
        }.contains(state.phase);
    if (!pending) {
      ref.read(settings.notifier).close();
      _reloadReview();
    }
    unawaited(
      showCatchBottomSheet<void>(
        context: context,
        builder: (_) => EventRehearsalSettingsSheet(
          sessionId: widget.sessionId,
          groupId: groupId,
        ),
      ),
    );
  }
}

/// What a command is made from: the run as it was last read.
typedef _LateJoinReady = ({
  RehearsalAssistanceReview review,
  RehearsalPublicationDraft? draft,
  RehearsalMovementPage? movement,
  List<RehearsalDeliveryOutcome> outcomes,
});

/// Selects one command in the editor.
typedef _LateJoinCommand =
    void Function(EventRehearsalAssistanceEditor editor, _LateJoinReady ready);

bool _reading(CatchAsyncState<Object?>? state) =>
    state != null && !state.isSettledData && state.error == null;

/// Whether the send just applied added no attempt: the delivery rules held
/// it back.
bool _held(RehearsalAssistanceForm? form) {
  final result = form?.result;
  final command = form?.change?.command;
  if (result == null || command is! RehearsalDispatchMessage) return false;
  int attempts(EventRehearsalBootstrap rehearsal) =>
      rehearsal.actors
          .where((a) => a.actorId == command.actorId)
          .firstOrNull
          ?.assistanceDelivery
          ?.attempts
          .length ??
      0;
  return attempts(result) <= attempts(form!.review.snapshot);
}

/// The newer of two rehearsal reads, by runtime revision.
EventRehearsalBootstrap? _latest(
  EventRehearsalBootstrap? a,
  EventRehearsalBootstrap? b,
) {
  if (a == null) return b;
  if (b == null) return a;
  return a.session.runtimeRevision >= b.session.runtimeRevision ? a : b;
}

bool _succeeds(Object? Function() check) {
  try {
    check();
    return true;
  } on Object {
    return false;
  }
}

import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_view_model.dart';
import 'package:catch_host_app/live/rehearsal/rehearsal_decision.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_publication.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_assistance_editor.g.dart';

typedef RehearsalAssistanceEditorState =
    LiveDecisionState<
      RehearsalAssistanceReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;
typedef RehearsalAssistanceForm =
    LiveDecisionForm<
      RehearsalAssistanceReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;

/// One unresolved command per rehearsal. Saved means its receipt was verified;
/// it never promotes an accepted send or reported intention into delivery/arrival.
@riverpod
class EventRehearsalAssistanceEditor extends _$EventRehearsalAssistanceEditor
    with LiveDecisions, RehearsalDecisions, RehearsalCommands {
  @override
  RehearsalAssistanceEditorState build(String sessionId) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Choose the reviewed rehearsal.',
    stale: 'Reload this rehearsal before continuing.',
    nothingChosen: 'Choose a practice action before continuing.',
    nothingToRetry: 'There is no practice action to retry.',
  );

  /// The movement review a selected publication was prepared from.
  RehearsalMovementPage? _movementPage;

  @override
  bool belongs(RehearsalAssistanceReview review) =>
      review.snapshot.session.id == sessionId;

  @override
  Object get staleError => rehearsalReviewExpired;

  @override
  bool get endsWhenStale => true;

  @override
  Object get expired => rehearsalReviewExpired;

  @override
  void refreshReview(RehearsalAssistanceReview review) {
    if (_movementPage case final movement?) {
      ref.invalidate(
        eventRehearsalMovementForAccountProvider(
          movement.snapshot.selection,
          account: movement.account,
        ),
      );
    }
    super.refreshReview(review);
  }

  void open(RehearsalAssistanceReview review) {
    openReview(review);
    if (!isBusy) _movementPage = null;
  }

  void select(RehearsalAssistanceCommand? command) => _select((_) => command);

  void selectPublication(
    RehearsalPublicationDraft draft,
    RehearsalMovementPage movement,
  ) => _select((review) {
    _requireMovement(draft, movement);
    return draft.prepare(review.snapshot);
  }, movement: movement);

  void selectAutomation(
    RehearsalPublicationDraft draft,
    List<RehearsalDeliveryOutcome> outcomes,
    RehearsalMovementPage movement,
  ) => _select((review) {
    _requireMovement(draft, movement);
    return draft.configure(review.snapshot, outcomes);
  }, movement: movement);

  void _requireMovement(
    RehearsalPublicationDraft draft,
    RehearsalMovementPage movement,
  ) {
    if (!identical(draft.movement, movement.snapshot)) {
      throw rehearsalReviewExpired;
    }
    _requireMovementPage(movement);
  }

  void _requireMovementPage(RehearsalMovementPage movement) {
    requireLiveAccount(ref, movement.account, rehearsalReviewSessionChanged);
    final current = ref.read(
      eventRehearsalMovementProvider(movement.snapshot.selection),
    );
    if (!identical(movement.account, openForm?.review.account) ||
        !movement.isCurrent ||
        current.isLoading ||
        current.hasError ||
        !identical(current.asData?.value, movement)) {
      throw rehearsalReviewExpired;
    }
  }

  void _select(
    RehearsalAssistanceCommand? Function(RehearsalAssistanceReview review)
    resolve, {
    RehearsalMovementPage? movement,
  }) => stage((review) {
    _movementPage = null;
    final command = resolve(review);
    if (command is RehearsalTakeDelivery) {
      throw const ValidationException(
        'Use the delivery review to take over this message.',
      );
    }
    if (command is RehearsalTransferGroup) {
      throw const ValidationException(
        'Use the membership review to change this group.',
      );
    }
    if (command is RehearsalResolveAccountability) {
      throw const ValidationException(
        'Use the visit review to record this decision.',
      );
    }
    if (command == null) return null;
    _movementPage = movement;
    return RehearsalAssistanceChange(
      snapshot: review.snapshot,
      command: command,
      clientActionId: newLiveWriteId('practice_'),
    );
  });

  @override
  void requireChoice(
    RehearsalAssistanceReview review,
    RehearsalAssistanceChange change,
  ) {
    if (_movementPage case final movement?) _requireMovementPage(movement);
  }

  /// Sends the selected command, or the same one again when its answer never came.
  @override
  Future<EventRehearsalBootstrap> submit() =>
      openForm?.canRetry ?? false ? retry() : super.submit();
}

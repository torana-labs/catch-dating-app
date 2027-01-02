import 'dart:convert';

import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_view_model.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_live/domain/event_rehearsal_movement_command.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_movement_controller.g.dart';

typedef RehearsalMovementEditorState =
    LiveDecisionState<
      RehearsalMovementPage,
      RehearsalMovementChange,
      EventRehearsalBootstrap
    >;

/// A group owns one pending departure, report or checkpoint decision across
/// refresh and sheet closure. It is never keyed to an arbitrary guest.
@riverpod
class EventRehearsalMovementController
    extends _$EventRehearsalMovementController
    with LiveDecisions {
  @override
  RehearsalMovementEditorState build(RehearsalMovementScope scope) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Choose the reviewed rehearsal group.',
    stale: 'Reload the current rehearsal movement review.',
    nothingChosen: 'Resolve the pending movement decision first.',
    nothingToRetry: 'There is no movement decision to retry.',
  );

  @override
  bool belongs(RehearsalMovementPage review) => review.snapshot.scope == scope;

  @override
  ProviderBase<AsyncValue<Object?>> readOf(RehearsalMovementPage review) =>
      eventRehearsalMovementProvider(review.snapshot.selection);

  @override
  Future<EventRehearsalBootstrap> send(RehearsalMovementChange change) =>
      ref.read(eventRehearsalRepositoryProvider).applyMovement(change);

  @override
  void checkResult(
    RehearsalMovementPage review,
    RehearsalMovementChange change,
    EventRehearsalBootstrap result,
  ) => change.requireResult(result);

  @override
  void refreshReview(RehearsalMovementPage review) {
    ref.invalidate(
      eventRehearsalMovementForAccountProvider(
        review.snapshot.selection,
        account: review.account,
      ),
    );
    ref.invalidate(eventRehearsalAssistanceForAccountProvider);
  }

  @override
  void afterSave(
    RehearsalMovementPage review,
    RehearsalMovementChange change,
  ) => refreshReview(review);

  @override
  void afterRefusal(
    RehearsalMovementPage review,
    RehearsalMovementChange change,
  ) => refreshReview(review);

  void open(RehearsalMovementPage review) => openReview(review);

  Future<EventRehearsalBootstrap> record(RehearsalMovementCommand command) {
    final form = openForm;
    if (form?.result != null &&
        !(identical(command.snapshot, form!.review.snapshot) &&
            jsonEncode(form.change!.command.toJson()) ==
                jsonEncode(command.toJson()))) {
      return Future.error(
        const ValidationException(
          'Review current movement before another decision.',
        ),
      );
    }
    return decide((review) {
      if (!identical(command.snapshot, review.snapshot)) {
        throw const ValidationException(
          'Use the current group and departure review.',
        );
      }
      return RehearsalMovementChange(
        command: command,
        clientActionId: newLiveWriteId('movement_'),
      );
    });
  }
}

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// A reviewed run with what one decision is about.
abstract class RehearsalRunReview extends LiveReview implements RehearsalRun {
  const RehearsalRunReview(this.session);
  @override
  final RehearsalAssistanceReview session;
  EventRehearsalBootstrap get snapshot => session.snapshot;
  @override
  AuthenticatedSession get account => session.account;
  @override
  bool get isCurrent => session.isCurrent;
  @override
  bool get isInRun => true;
}

/// A live decision made in practice. Its review is one fetch of the run, which
/// every saved or refused decision makes old.
mixin RehearsalDecisions<R extends RehearsalRun, C extends Object>
    on LiveDecisions<R, C, EventRehearsalBootstrap> {
  @override
  ProviderBase<AsyncValue<Object?>> readOf(R review) {
    final run = review.session.snapshot;
    return eventRehearsalAssistanceProvider(
      run.session.id,
      practiceOperatorId: run.staffReview?.practiceOperatorId,
    );
  }

  @override
  bool isNewest(R review, Object? shown) =>
      identical(shown, review.session) && review.isInRun;

  @override
  void refreshReview(R review) =>
      ref.invalidate(eventRehearsalAssistanceForAccountProvider);

  @override
  void afterSave(R review, C change) => refreshReview(review);

  @override
  void afterRefusal(R review, C change) => refreshReview(review);
}

/// Practice decisions sent as one [RehearsalAssistanceCommand].
mixin RehearsalCommands<R extends RehearsalRun>
    on RehearsalDecisions<R, RehearsalAssistanceChange> {
  @override
  Future<EventRehearsalBootstrap> send(RehearsalAssistanceChange change) =>
      ref.read(eventRehearsalAssistanceCommandsProvider).apply(change);

  @override
  void checkResult(
    R review,
    RehearsalAssistanceChange change,
    EventRehearsalBootstrap result,
  ) => change.requireResult(result);
}

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_assistance_view_model.g.dart';

/// What a practice decision looks at: a reviewed run, or one row of it.
abstract interface class RehearsalRun implements LiveReview {
  RehearsalAssistanceReview get session;

  /// Whether the run shows what this is about.
  bool get isInRun;
}

final class RehearsalAssistanceReview
    extends LiveViewReview<EventRehearsalBootstrap>
    implements RehearsalRun {
  RehearsalAssistanceReview._(super.account, super.view);
  EventRehearsalBootstrap get snapshot => view;
  @override
  RehearsalAssistanceReview get session => this;
  @override
  bool get isInRun => true;
}

const rehearsalReviewSessionChanged = BackendOperationException(
  code: 'session-changed',
  message: 'Your sign-in changed. Reload this rehearsal before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review rehearsal assistance',
    resource: 'eventRehearsals',
  ),
);
const rehearsalReviewExpired = BackendOperationException(
  code: 'review-changed',
  message:
      'Reload this rehearsal and review the current run before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review rehearsal assistance',
    resource: 'eventRehearsals',
  ),
);

/// A deliberate review fetch, separate from the constantly polling runtime.
@riverpod
class EventRehearsalAssistance extends _$EventRehearsalAssistance
    with LiveAccountRead {
  @override
  AsyncValue<RehearsalAssistanceReview> build(
    String sessionId, {
    String? practiceOperatorId,
  }) => start();

  @override
  ProviderBase<AsyncValue<RehearsalAssistanceReview>> readFor(
    AuthenticatedSession account,
  ) => eventRehearsalAssistanceForAccountProvider(
    sessionId,
    account: account,
    practiceOperatorId: practiceOperatorId,
  );

  @override
  bool get isListener => false;
}

@riverpod
Future<RehearsalAssistanceReview> eventRehearsalAssistanceForAccount(
  Ref ref,
  String sessionId, {
  required AuthenticatedSession account,
  String? practiceOperatorId,
}) async {
  ref.watch(authenticatedSessionProvider);
  requireLiveAccount(ref, account, rehearsalReviewSessionChanged);
  final repository = ref.watch(eventRehearsalRepositoryProvider);
  final snapshot = practiceOperatorId == null
      ? await repository.fetch(sessionId)
      : await repository.fetchPracticeRole(
          sessionId: sessionId,
          practiceOperatorId: practiceOperatorId,
          hostUid: account.uid,
        );
  requireLiveAccount(ref, account, rehearsalReviewSessionChanged);
  if (snapshot.session.id != sessionId ||
      snapshot.staffReview?.practiceOperatorId != practiceOperatorId ||
      snapshot.staffReview != null &&
          snapshot.staffReview!.hostUid != account.uid) {
    throw const FormatException(
      'Rehearsal review returned a different session.',
    );
  }
  if (snapshot.helpRequests?.managerOptions case final choices?) {
    if (choices.actorUid != account.uid) {
      throw const FormatException(
        'Practice help choices belong to another Host.',
      );
    }
  }
  final review = RehearsalAssistanceReview._(account, snapshot);
  ref.onDispose(() => review.retire());
  return review;
}

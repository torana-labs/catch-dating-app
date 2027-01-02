import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_movement_view_model.g.dart';

final class RehearsalMovementPage
    extends LiveViewReview<RehearsalMovementReview> {
  RehearsalMovementPage._(super.account, this.session, super.view);
  final EventRehearsalBootstrap session;
  RehearsalMovementReview get snapshot => view;
  @override
  bool get reloadsAfterSave => true;
}

@riverpod
class EventRehearsalMovement extends _$EventRehearsalMovement
    with LiveAccountRead {
  @override
  AsyncValue<RehearsalMovementPage> build(
    RehearsalMovementSelection selection,
  ) => start();

  @override
  ProviderBase<AsyncValue<RehearsalMovementPage>> readFor(
    AuthenticatedSession account,
  ) => eventRehearsalMovementForAccountProvider(selection, account: account);

  @override
  bool get isListener => false;
}

/// These deliberate reads must describe one runtime revision. Polling can never
/// replace one half of a pending Host review or silently cross a reset.
@riverpod
Future<RehearsalMovementPage> eventRehearsalMovementForAccount(
  Ref ref,
  RehearsalMovementSelection selection, {
  required AuthenticatedSession account,
}) async {
  ref.watch(authenticatedSessionProvider);
  requireLiveAccount(ref, account, rehearsalReviewSessionChanged);
  final repository = ref.watch(eventRehearsalRepositoryProvider);
  final session = await repository.fetch(selection.scope.sessionId);
  requireLiveAccount(ref, account, rehearsalReviewSessionChanged);
  if (rehearsalMovementScope(session.session, selection.scope.groupId) !=
      selection.scope) {
    throw rehearsalReviewExpired;
  }
  final snapshot = await repository.fetchMovement(
    snapshot: session,
    selection: selection,
    actorUid: account.uid,
  );
  requireLiveAccount(ref, account, rehearsalReviewSessionChanged);
  if (snapshot.selection != selection ||
      snapshot.hostUid != account.uid ||
      !identical(snapshot.session, session.session)) {
    throw rehearsalReviewExpired;
  }
  final page = RehearsalMovementPage._(account, session, snapshot);
  ref.onDispose(() => page.retire());
  return page;
}

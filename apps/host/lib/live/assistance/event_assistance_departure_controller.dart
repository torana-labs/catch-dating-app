import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_duty_reads.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_departure_repository.dart';
import 'package:catch_live/domain/event_assistance_departure.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_live/domain/event_assistance_route_change.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_departure_controller.g.dart';

final class EventDeparturePendingAction {
  const EventDeparturePendingAction._(this.session, this.change);
  final EventDepartureSession session;
  final EventAssistanceDepartureChange change;
}

@riverpod
class EventAssistanceDepartureController
    extends _$EventAssistanceDepartureController {
  /// The event lead's route change, keyed by group like a departure.
  static final routeMutation = Mutation<EventAssistanceGroupProgressResult>();

  @override
  void build() {
    // Retain the account provider while a standalone mutation owns this controller.
    ref.listen(authenticatedSessionProvider, (_, _) {});
  }

  Future<EventAssistanceDepartureRosterReview> reviewRoster(
    EventDepartureSession session,
    EventAssistanceDepartureRosterSelection selection,
  ) async {
    requireLiveAccount(ref, session.account, departureSessionChanged);
    final result = await ref
        .read(eventAssistanceDepartureRepositoryProvider)
        .reviewRoster(session.view, selection);
    requireLiveAccount(ref, session.account, departureSessionChanged);
    if (!identical(result.snapshot, session.view)) {
      throw const FormatException(
        'Departure roster review belongs to another snapshot.',
      );
    }
    return result;
  }

  EventDeparturePendingAction prepare({
    required EventDepartureSession session,
    required AssistanceJoiningTarget destination,
    EventAssistanceDepartureRosterReview? roster,
    AssistanceDepartureCheckpointRequest? checkpoint,
  }) {
    requireLiveAccount(ref, session.account, departureSessionChanged);
    return EventDeparturePendingAction._(
      session,
      EventAssistanceDepartureChange.prepare(
        snapshot: session.view,
        operationId: newLiveWriteId('departure:'),
        destination: destination,
        roster: roster,
        checkpoint: checkpoint,
      ),
    );
  }

  Future<EventAssistanceGroupProgressResult> confirm(
    EventDeparturePendingAction action,
  ) async {
    requireLiveAccount(ref, action.session.account, departureSessionChanged);
    final result = await ref
        .read(eventAssistanceDepartureRepositoryProvider)
        .confirm(action.change);
    requireLiveAccount(ref, action.session.account, departureSessionChanged);
    action.change.requireResult(result);
    refreshGroupDuty(ref, action.session.view.scope);
    // The group's view is a listener; the trigger delivers this departure.
    return result;
  }

  /// Freezes the event lead's route decision against this session's view.
  EventAssistanceRouteChange prepareRouteChange({
    required EventDepartureSession session,
    required String alternativeId,
  }) {
    requireLiveAccount(ref, session.account, departureSessionChanged);
    final id = newLiveWriteId('');
    return EventAssistanceRouteChange.prepare(
      snapshot: session.view,
      operationId: 'route:$id',
      decisionId: 'route-decision:$id',
      alternativeId: alternativeId,
    );
  }

  Future<EventAssistanceGroupProgressResult> changeRoute(
    EventDepartureSession session,
    EventAssistanceRouteChange change,
  ) async {
    requireLiveAccount(ref, session.account, departureSessionChanged);
    if (!identical(change.snapshot, session.view)) {
      throw const FormatException('Route change belongs to another review.');
    }
    final result = await ref
        .read(eventAssistanceDepartureRepositoryProvider)
        .changeRoute(change);
    requireLiveAccount(ref, session.account, departureSessionChanged);
    // The group's view is a listener; the trigger delivers the new route.
    return result;
  }
}

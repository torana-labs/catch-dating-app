import 'dart:math';

import 'package:catch_account/data/require_signed_in_uid.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_platform/persistence/writes_in_turn.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_event_booking_controller.g.dart';

typedef HostEventParticipantMutationKey = ({String eventId, String userId});
typedef HostEventBulkMutationKey = ({
  String eventId,
  HostEventBulkMutationScope scope,
});

enum HostEventBulkMutationScope { waitlistOffer }

@riverpod
class HostEventBookingController extends _$HostEventBookingController {
  static final createWaitlistOfferMutation = Mutation<void>();
  static final approveJoinRequestMutation = Mutation<void>();
  static final declineJoinRequestMutation = Mutation<void>();
  static final hostCancelEventMutation = Mutation<void>();
  static final deleteEventMutation = Mutation<void>();
  static final updateHostedEventMutation = Mutation<void>();
  static final publicRegistrationMutation = Mutation<void>();

  /// One line of writes for each event.
  final _eventUpdates = <String, WritesInTurn<void>>{};
  final _registrations = <String, WritesInTurn<void>>{};

  /// The registration revision each event had after the last change made here,
  /// for a change that was asked for before the event's own read caught up.
  final _registrationRevisions = <String, int>{};
  final _registrationRequests =
      <(String, String, int, EventPublicRegistrationMode), String>{};

  static HostEventParticipantMutationKey waitlistOfferMutationKey({
    required String eventId,
    required String userId,
  }) => (eventId: eventId, userId: userId);

  static HostEventBulkMutationKey bulkWaitlistOfferMutationKey({
    required String eventId,
  }) => (eventId: eventId, scope: HostEventBulkMutationScope.waitlistOffer);

  static HostEventParticipantMutationKey approveJoinRequestMutationKey({
    required String eventId,
    required String userId,
  }) => (eventId: eventId, userId: userId);

  static HostEventParticipantMutationKey declineJoinRequestMutationKey({
    required String eventId,
    required String userId,
  }) => (eventId: eventId, userId: userId);

  @override
  void build() {}

  /// Cancels an event hosted by the signed-in user.
  ///
  /// The Cloud Function enforces host ownership and keeps audit/history
  /// records intact.
  Future<void> cancelHostedEvent({required Event event, String? reason}) async {
    _requireSignedIn(action: 'cancel a hosted event');
    await ref
        .read(eventRepositoryProvider)
        .cancelEvent(eventId: event.id, reason: reason);
  }

  /// Permanently deletes an unused hosted event.
  ///
  /// The Cloud Function rejects events with bookings, payments, reviews, or
  /// other activity. Those events should be cancelled instead.
  Future<void> deleteHostedEvent({required Event event}) async {
    _requireSignedIn(action: 'delete a hosted event');
    await ref.read(eventRepositoryProvider).deleteEvent(eventId: event.id);
  }

  /// Updates host-editable event details via the server-owned callable.
  ///
  /// The backend enforces host ownership, rejects cancelled events, and blocks
  /// schedule changes once participants or waitlisted users exist.
  Future<void> updateHostedEvent({
    required Event event,
    bool includePolicy = false,
    String? inviteCode,
  }) {
    return _eventUpdates
        .putIfAbsent(event.id, WritesInTurn<void>.new)
        .run(
          () => _updateHostedEvent(
            event: event,
            includePolicy: includePolicy,
            inviteCode: inviteCode,
          ),
          action: (event, includePolicy, inviteCode),
        );
  }

  Future<void> _updateHostedEvent({
    required Event event,
    required bool includePolicy,
    required String? inviteCode,
  }) async {
    _requireSignedIn(action: 'edit a hosted event');
    await ref
        .read(eventRepositoryProvider)
        .updateEventDetails(
          event: event,
          includePolicy: includePolicy,
          inviteCode: inviteCode,
        );
  }

  /// Opens or closes booking. A change of mind while the first is on its way
  /// waits for it, so the last one is what stays.
  Future<void> setPublicRegistration({
    required Event event,
    required bool enabled,
  }) => _registrations.putIfAbsent(event.id, WritesInTurn<void>.new).run(() {
    final known = _registrationRevisions[event.id] ?? 0;
    return _setPublicRegistration(
      event: known > event.publicRegistrationRevision
          ? event.copyWith(publicRegistrationRevision: known)
          : event,
      enabled: enabled,
    );
  }, action: enabled);

  Future<void> _setPublicRegistration({
    required Event event,
    required bool enabled,
  }) async {
    final uid = _requireSignedIn(action: 'change website registration');
    final mode = !enabled
        ? EventPublicRegistrationMode.closed
        : event.priceInPaise == 0
        ? EventPublicRegistrationMode.free
        : EventPublicRegistrationMode.paid;
    final key = (uid, event.id, event.publicRegistrationRevision, mode);
    final requestId = _registrationRequests.putIfAbsent(key, () {
      final random = Random.secure();
      return List.generate(
        24,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    });
    await ref
        .read(eventRepositoryProvider)
        .configurePublicRegistration(
          event: event,
          mode: mode,
          requestId: requestId,
        );
    _registrationRevisions[event.id] = event.publicRegistrationRevision + 1;
  }

  /// Offers one waitlisted person an expiring spot.
  Future<void> createWaitlistOffer({
    required String eventId,
    required String userId,
  }) => createWaitlistOffers(eventId: eventId, userIds: [userId]);

  /// Offers multiple waitlisted people expiring spots in roster order.
  Future<void> createWaitlistOffers({
    required String eventId,
    required List<String> userIds,
  }) async {
    _requireSignedIn(action: 'offer a waitlist spot');
    if (userIds.isEmpty) return;
    await ref
        .read(eventRepositoryProvider)
        .createWaitlistOffers(eventId: eventId, userIds: userIds);
  }

  /// Approves a request-to-join participation. Free approved requests are
  /// booked by the backend; paid approved requests can complete payment.
  Future<void> approveJoinRequest({
    required String eventId,
    required String userId,
  }) async {
    _requireSignedIn(action: 'approve a join request');
    await ref
        .read(eventRepositoryProvider)
        .decideJoinRequest(
          eventId: eventId,
          userId: userId,
          decision: 'approve',
        );
  }

  /// Declines a request-to-join participation.
  Future<void> declineJoinRequest({
    required String eventId,
    required String userId,
  }) async {
    _requireSignedIn(action: 'decline a join request');
    await ref
        .read(eventRepositoryProvider)
        .decideJoinRequest(
          eventId: eventId,
          userId: userId,
          decision: 'decline',
        );
  }

  String _requireSignedIn({required String action}) {
    return requireSignedInUid(ref, action: action);
  }
}

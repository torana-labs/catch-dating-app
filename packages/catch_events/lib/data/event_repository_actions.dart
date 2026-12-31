part of 'event_repository.dart';

mixin EventRepositoryActions {
  FirebaseFunctions get _functions;

  // ── Write ─────────────────────────────────────────────────────────────────

  Future<void> updateEventDetails({
    required Event event,
    bool includePolicy = false,
    String? inviteCode,
    bool includeWomenLed = false,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('updateEvent')
        .call(
          updateEventCallableRequestFromEvent(
            event,
            includePolicy: includePolicy,
            inviteCode: inviteCode,
            includeWomenLed: includeWomenLed,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'update event',
      resource: _collectionPath,
    ),
  );

  Future<void> configurePublicRegistration({
    required Event event,
    required EventPublicRegistrationMode mode,
    required String requestId,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('configureEventRegistration')
          .call({
            'organizerId': event.organizerId,
            'eventId': event.id,
            'requestId': requestId,
            'expectedRegistrationRevision': event.publicRegistrationRevision,
            'mode': mode.name,
          });
      final data = result.data;
      if (data is! Map ||
          data['eventId'] != event.id ||
          data['mode'] != mode.name ||
          data['registrationRevision'] !=
              event.publicRegistrationRevision + 1 ||
          data['replayed'] is! bool) {
        throw const FormatException(
          'Invalid registration configuration response',
        );
      }
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'configure public event registration',
      resource: _collectionPath,
    ),
  );

  /// Cancels a hosted event via the [cancelEvent] Cloud Function.
  ///
  /// The backend verifies the signed-in user hosts the club, marks the event
  /// cancelled, releases schedule projections, and notifies participants.
  Future<void> cancelEvent({required String eventId, String? reason}) =>
      withBackendErrorContext(
        () => _functions
            .httpsCallable('cancelEvent')
            .call(
              CancelEventCallableRequest(
                eventId: eventId,
                reason: reason,
              ).toJson(),
            ),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'cancel event',
          resource: _collectionPath,
        ),
      );

  /// Deletes an unused hosted event via the [deleteEvent] Cloud Function.
  ///
  /// Events with bookings, payments, reviews, or other activity must be
  /// cancelled instead so history remains auditable.
  Future<void> deleteEvent({required String eventId}) =>
      withBackendErrorContext(
        () => _functions
            .httpsCallable('deleteEvent')
            .call(EventIdCallableRequest(eventId: eventId).toJson()),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'delete event',
          resource: _collectionPath,
        ),
      );

  /// Cancels the current user's sign-up via the [cancelEventSignUp] Cloud
  /// Function, which atomically updates their participation edge and aggregate
  /// booking projections.
  Future<void> cancelSignUpViaFunction({required String eventId}) =>
      withBackendErrorContext(
        () => _functions
            .httpsCallable('cancelEventSignUp')
            .call(EventIdCallableRequest(eventId: eventId).toJson()),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'cancel sign-up',
          resource: _collectionPath,
        ),
      );

  Future<void> joinWaitlistViaFunction({
    required String eventId,
    String? inviteCode,
    String? inviteLinkId,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('joinEventWaitlist')
        .call(
          EventIdCallableRequest(
            eventId: eventId,
            inviteCode: inviteCode,
            inviteLinkId: inviteLinkId,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'join waitlist',
      resource: _collectionPath,
    ),
  );

  Future<CreateEventInviteLinkCallableResponse> createInviteLink({
    required String eventId,
    required String label,
    String? source,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('createEventInviteLink')
          .call(
            CreateEventInviteLinkCallableRequest(
              eventId: eventId,
              label: label,
              source: source,
            ).toJson(),
          );
      return CreateEventInviteLinkCallableResponse.fromCallableData(
        result.data,
      );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'create invite link',
      resource: 'eventInviteLinks',
    ),
  );

  Future<CreateEventInviteLinkCallableResponse> createAttendeeInviteLink({
    required String eventId,
    required String label,
    required String destinationKind,
    String? source,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('createAttendeeInviteLink')
          .call(
            CreateEventInviteLinkCallableRequest(
              eventId: eventId,
              label: label,
              source: source,
              linkKind: 'attendeeReferrer',
              destinationKind: destinationKind,
            ).toJson(),
          );
      return CreateEventInviteLinkCallableResponse.fromCallableData(
        result.data,
      );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'create attendee invite link',
      resource: 'eventInviteLinks',
    ),
  );

  Future<void> recordShareIntent({
    required String eventId,
    required String inviteLinkId,
    required String surface,
    String? creativeId,
    String? channelHint,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('recordEventShareIntent')
        .call(
          RecordEventShareIntentCallableRequest(
            eventId: eventId,
            inviteLinkId: inviteLinkId,
            surface: surface,
            creativeId: creativeId,
            channelHint: channelHint,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'record event share intent',
      resource: 'eventShareIntents',
    ),
  );

  Future<void> disableInviteLink({
    required String eventId,
    required String inviteLinkId,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('disableEventInviteLink')
        .call(
          DisableEventInviteLinkCallableRequest(
            eventId: eventId,
            inviteLinkId: inviteLinkId,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'disable invite link',
      resource: 'eventInviteLinks',
    ),
  );

  Future<String> getInviteLinkToken({
    required String eventId,
    required String inviteLinkId,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('getEventInviteLinkToken')
          .call(
            GetEventInviteLinkTokenCallableRequest(
              eventId: eventId,
              inviteLinkId: inviteLinkId,
            ).toJson(),
          );
      if (result.data case {'inviteToken': final String token}) return token;
      throw StateError('getEventInviteLinkToken response was missing token.');
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'get invite link token',
      resource: 'eventInviteLinkSecrets',
    ),
  );

  Future<RecordEventInviteLinkOpenCallableResponse> recordInviteLinkOpen({
    required String eventId,
    required String inviteLinkId,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('recordEventInviteLinkOpen')
          .call(
            RecordEventInviteLinkOpenCallableRequest(
              eventId: eventId,
              inviteLinkId: inviteLinkId,
            ).toJson(),
          );
      return RecordEventInviteLinkOpenCallableResponse.fromCallableData(
        result.data,
      );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'record invite link open',
      resource: 'eventInviteLinks',
    ),
  );

  Future<void> leaveWaitlist({required String eventId}) =>
      withBackendErrorContext(
        () => _functions
            .httpsCallable('leaveEventWaitlist')
            .call(EventIdCallableRequest(eventId: eventId).toJson()),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'leave waitlist',
          resource: _collectionPath,
        ),
      );

  Future<CreateWaitlistOffersCallableResponse> createWaitlistOffers({
    required String eventId,
    required List<String> userIds,
    int? expiresInMinutes,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('createEventWaitlistOffers')
          .call(
            CreateEventWaitlistOffersCallableRequest(
              eventId: eventId,
              userIds: userIds,
              expiresInMinutes: expiresInMinutes,
            ).toJson(),
          );
      return CreateWaitlistOffersCallableResponse.fromCallableData(result.data);
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'create waitlist offers',
      resource: _collectionPath,
    ),
  );

  Future<WaitlistOfferAcceptanceCallableResponse> acceptWaitlistOffer({
    required String eventId,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('acceptEventWaitlistOffer')
          .call(EventIdCallableRequest(eventId: eventId).toJson());
      return WaitlistOfferAcceptanceCallableResponse.fromCallableData(
        result.data,
      );
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'accept waitlist offer',
      resource: _collectionPath,
    ),
  );

  Future<void> declineWaitlistOffer({required String eventId}) =>
      withBackendErrorContext(
        () => _functions
            .httpsCallable('declineEventWaitlistOffer')
            .call(EventIdCallableRequest(eventId: eventId).toJson()),
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'decline waitlist offer',
          resource: _collectionPath,
        ),
      );

  /// Approves or declines a request-to-join participation via the
  /// [decideEventJoinRequest] Cloud Function.
  ///
  /// The backend verifies host ownership and applies the final policy checks.
  Future<void> decideJoinRequest({
    required String eventId,
    required String userId,
    required String decision,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('decideEventJoinRequest')
        .call(
          EventJoinRequestDecisionCallableRequest(
            eventId: eventId,
            userId: userId,
            decision: decision,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'review join request',
      resource: _collectionPath,
    ),
  );

  /// Moves people who asked to join between the team's piles, null for back
  /// to sort. Nobody is told. Answers what became of each, by account.
  Future<Map<String, EventRequestSortOutcome>> sortRequests({
    required String eventId,
    required Map<String, EventRequestPile?> piles,
  }) => _requestPiles(
    'sortEventRequests',
    eventId: eventId,
    piles: piles,
    limit: _sortLimit,
    outcomes: EventRequestSortOutcome.values,
    action: 'sort join requests',
  );

  /// How many people one [sortRequests] call takes.
  static const _sortLimit = 100;

  /// How many people one [answerRequests] call takes.
  static const answerLimit = 25;

  /// Lets the In pile in and declines the Not now pile, up to [answerLimit]
  /// people. Each hears now. Answers what became of each, by account.
  Future<Map<String, EventRequestAnswerOutcome>> answerRequests({
    required String eventId,
    required Map<String, EventRequestPile> piles,
  }) => _requestPiles(
    'answerEventRequests',
    eventId: eventId,
    piles: piles,
    limit: answerLimit,
    outcomes: EventRequestAnswerOutcome.values,
    action: 'answer join requests',
  );

  Future<Map<String, O>> _requestPiles<O extends Enum>(
    String callable, {
    required String eventId,
    required Map<String, EventRequestPile?> piles,
    required int limit,
    required List<O> outcomes,
    required String action,
  }) => withBackendErrorContext(
    () async {
      final answered = <String, O>{};
      for (var start = 0; start < piles.length; start += limit) {
        final result = await _functions.httpsCallable(callable).call({
          'eventId': eventId,
          'guests': [
            for (final MapEntry(:key, :value)
                in piles.entries.skip(start).take(limit))
              {'userId': key, 'pile': value?.name},
          ],
        });
        if (result.data case {'guests': final List<Object?> guests}) {
          for (final guest in guests) {
            if (guest case {
              'userId': final String userId,
              'outcome': final String outcome,
            }) {
              answered[userId] = outcomes.byName(outcome);
            }
          }
        } else {
          throw const FormatException('Invalid join request response.');
        }
      }
      return answered;
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: _collectionPath,
    ),
  );

  /// Self-check-in for a signed-up participant via the
  /// [selfCheckInAttendance] Cloud Function.
  ///
  /// Passes the current signed Host venue-session token. Printable event links
  /// and location claims carry no attendance authority.
  Future<void> selfCheckInAttendance({
    required String eventId,
    required String venueSessionToken,
  }) => withBackendErrorContext(
    () => _functions
        .httpsCallable('selfCheckInAttendance')
        .call(
          SelfCheckInAttendanceCallableRequest(
            eventId: eventId,
            venueSessionToken: venueSessionToken,
          ).toJson(),
        ),
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'self check-in',
      resource: _collectionPath,
    ),
  );

  Future<EventVenueSession> createVenueSession({required String eventId}) =>
      withBackendErrorContext(
        () async {
          final result = await _functions
              .httpsCallable('createEventVenueSession')
              .call<Object?>(
                CreateEventVenueSessionCallableRequest(
                  eventId: eventId,
                ).toJson(),
              );
          return EventVenueSession.fromCallableData(result.data);
        },
        context: const BackendErrorContext(
          service: BackendService.functions,
          action: 'refresh live venue QR',
          resource: 'eventVenueSessions',
        ),
      );

  /// Works out who an update would reach and shows its exact words. Nothing
  /// is sent.
  Future<EventUpdateReview> previewEventUpdate({
    required String requestId,
    required String eventId,
    required EventBroadcastAudience audience,
    required String body,
  }) => _eventUpdate(
    mode: 'preview',
    requestId: requestId,
    eventId: eventId,
    audience: audience,
    body: body,
  );

  /// Sends the update the host just read. The server refuses if who gets it
  /// or what it says changed since [previewHash].
  Future<EventUpdateReview> sendReviewedEventUpdate({
    required String requestId,
    required String eventId,
    required EventBroadcastAudience audience,
    required String body,
    required String previewHash,
  }) => _eventUpdate(
    mode: 'apply',
    requestId: requestId,
    eventId: eventId,
    audience: audience,
    body: body,
    previewHash: previewHash,
  );

  Future<EventUpdateReview> _eventUpdate({
    required String mode,
    required String requestId,
    required String eventId,
    required EventBroadcastAudience audience,
    required String body,
    String? previewHash,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('prepareEventUpdate')
          .call<Object?>(
            PrepareEventUpdateCallableRequest(
              mode: mode,
              idempotencyKey: requestId,
              surface: 'catch_host',
              confirm: previewHash == null
                  ? null
                  : {
                      'commandId': 'message.event-update',
                      'previewHash': previewHash,
                    },
              input: {
                'eventId': eventId,
                'audience': audience.name,
                'body': body,
              },
            ).toJson(),
          );
      return EventUpdateReview.fromCallableData(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: '$mode event update',
      resource: 'eventBroadcasts',
    ),
  );

  Future<SendEventBroadcastCallableResponse> sendEventBroadcast({
    required String requestId,
    required String eventId,
    required EventBroadcastAudience audience,
    required String body,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable('sendEventBroadcast')
          .call<Object?>(
            SendEventBroadcastCallableRequest(
              requestId: requestId,
              eventId: eventId,
              audience: audience.name,
              body: body,
            ).toJson(),
          );
      return SendEventBroadcastCallableResponse.fromCallableData(result.data);
    },
    context: const BackendErrorContext(
      service: BackendService.functions,
      action: 'send event broadcast',
      resource: 'eventBroadcasts',
    ),
  );
}

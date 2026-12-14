export 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart'
    show
        CreateStripeCheckoutSessionCallableRequest,
        CreateStripeHostOnboardingLinkCallableRequest;

// EventBookingCallableRequest is hand-written because it normalizes inviteCode
// via .trim() before serialization.
final class EventBookingCallableRequest {
  const EventBookingCallableRequest({
    required this.eventId,
    this.inviteCode,
    this.inviteLinkId,
  });

  final String eventId;
  final String? inviteCode;
  final String? inviteLinkId;

  Map<String, Object?> toJson() => {
    'eventId': eventId,
    'inviteCode': ?inviteCode?.trim(),
    'inviteLinkId': ?inviteLinkId?.trim(),
  };
}

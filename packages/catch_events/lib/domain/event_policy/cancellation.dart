// GENERATED CODE - DO NOT EDIT.
// Source: copy/structured_domain_copy_en.json and tool/copy/templates/structured_domain_copy/eventPolicyCancellation.dart.template

part of '../event_policy.dart';

enum EventCancellationPolicyId { notApplicable, flexible, standard, strict }

extension EventCancellationPolicyIdX on EventCancellationPolicyId {
  bool get isApplicable => this != EventCancellationPolicyId.notApplicable;
}

enum EventCancellationActor { attendee, host, platform }

enum EventCancellationRemedy {
  fullRefund,
  noRefund,
  waitlistRelease,
  platformMakesAttendeeComplete,
}

enum EventHostPayoutTiming { afterEventCompletion }

class EventCancellationPolicy {
  const EventCancellationPolicy({
    required this.id,
    required this.title,
    required this.attendeeSummary,
    required this.hostCancellationSummary,
    required this.fullRefundUntilBeforeStart,
  });

  const EventCancellationPolicy.notApplicable()
    : this(
        id: EventCancellationPolicyId.notApplicable,
        title: 'No cancellation policy',
        attendeeSummary:
            'No payment was collected, so attendees can leave without a refund policy.',
        hostCancellationSummary:
            'If the host cancels, attendees are notified and no refund is required.',
        fullRefundUntilBeforeStart: Duration.zero,
      );

  const EventCancellationPolicy.flexible()
    : this(
        id: EventCancellationPolicyId.flexible,
        title: 'Flexible',
        attendeeSummary:
            'Full refund up to 6 hours before the start. No refund after that.',
        hostCancellationSummary:
            'If the host cancels, attendees are fully refunded and the host is not paid.',
        fullRefundUntilBeforeStart: const Duration(hours: 6),
      );

  const EventCancellationPolicy.standard()
    : this(
        id: EventCancellationPolicyId.standard,
        title: 'Standard',
        attendeeSummary:
            'Full refund up to 24 hours before the start. No refund after that.',
        hostCancellationSummary:
            'If the host cancels, attendees are fully refunded and the host is not paid.',
        fullRefundUntilBeforeStart: const Duration(hours: 24),
      );

  const EventCancellationPolicy.strict()
    : this(
        id: EventCancellationPolicyId.strict,
        title: 'Strict',
        attendeeSummary:
            'Full refund up to 72 hours before the start. No refund after that.',
        hostCancellationSummary:
            'If the host cancels, attendees are fully refunded and the host is not paid.',
        fullRefundUntilBeforeStart: const Duration(hours: 72),
      );

  final EventCancellationPolicyId id;
  final String title;
  final String attendeeSummary;
  final String hostCancellationSummary;
  final Duration fullRefundUntilBeforeStart;

  factory EventCancellationPolicy.fromJson(Map<String, dynamic> json) {
    final id = _enumFromName(
      EventCancellationPolicyId.values,
      json['policyId'] ?? json['id'],
      EventCancellationPolicyId.standard,
    );
    return switch (id) {
      EventCancellationPolicyId.notApplicable =>
        const EventCancellationPolicy.notApplicable(),
      EventCancellationPolicyId.flexible =>
        const EventCancellationPolicy.flexible(),
      EventCancellationPolicyId.standard =>
        const EventCancellationPolicy.standard(),
      EventCancellationPolicyId.strict =>
        const EventCancellationPolicy.strict(),
    };
  }

  Map<String, Object?> toJson() => {'policyId': id.name};

  bool get isApplicable => id != EventCancellationPolicyId.notApplicable;

  EventCancellationQuote quoteFor(EventCancellationRequest request) {
    if (request.isWaitlisted) {
      return EventCancellationQuote(
        policyId: id,
        actor: request.actor,
        remedy: EventCancellationRemedy.waitlistRelease,
        refundAmount: const MoneyAmount.inPaise(0),
        userLabel: 'Free waitlist removal',
        explanation: 'Waitlisted attendees have not paid and can leave freely.',
      );
    }

    if (request.actor == EventCancellationActor.host ||
        request.actor == EventCancellationActor.platform) {
      return EventCancellationQuote(
        policyId: id,
        actor: request.actor,
        remedy: EventCancellationRemedy.platformMakesAttendeeComplete,
        refundAmount: request.paidAmount,
        userLabel: 'Made complete',
        explanation:
            'Host or platform cancellation overrides host policy; the attendee gets a full refund before any host payout.',
      );
    }

    if (request.paidAmount.isFree) {
      return EventCancellationQuote(
        policyId: id,
        actor: request.actor,
        remedy: EventCancellationRemedy.fullRefund,
        refundAmount: request.paidAmount,
        userLabel: 'Free cancellation',
        explanation: 'No payment was collected for this event.',
      );
    }

    if (request.beforeStart >= fullRefundUntilBeforeStart) {
      return EventCancellationQuote(
        policyId: id,
        actor: request.actor,
        remedy: EventCancellationRemedy.fullRefund,
        refundAmount: request.paidAmount,
        userLabel: 'Full refund',
        explanation:
            'The attendee cancelled before the full-refund cutoff for this policy.',
      );
    }

    return EventCancellationQuote(
      policyId: id,
      actor: request.actor,
      remedy: EventCancellationRemedy.noRefund,
      refundAmount: const MoneyAmount.inPaise(0),
      userLabel: 'No refund',
      explanation:
          'The attendee cancelled after the full-refund cutoff for this policy.',
    );
  }
}

class EventCancellationRequest {
  const EventCancellationRequest({
    required this.actor,
    required this.paidAmount,
    required this.beforeStart,
    this.isWaitlisted = false,
  });

  final EventCancellationActor actor;
  final MoneyAmount paidAmount;
  final Duration beforeStart;
  final bool isWaitlisted;
}

class EventCancellationQuote {
  const EventCancellationQuote({
    required this.policyId,
    required this.actor,
    required this.remedy,
    required this.refundAmount,
    required this.userLabel,
    required this.explanation,
  });

  final EventCancellationPolicyId policyId;
  final EventCancellationActor actor;
  final EventCancellationRemedy remedy;
  final MoneyAmount refundAmount;
  final String userLabel;
  final String explanation;
}

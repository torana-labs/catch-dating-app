// GENERATED CODE - DO NOT EDIT.
// Source: copy/structured_domain_copy_en.json and tool/copy/templates/structured_domain_copy/eventPolicyCancellation.dart.template

part of '../event_policy.dart';

enum EventCancellationPolicyId { notApplicable, flexible, standard, strict }

extension EventCancellationPolicyIdX on EventCancellationPolicyId {
  bool get isApplicable => this != EventCancellationPolicyId.notApplicable;
}

enum EventHostPayoutTiming { afterEventCompletion }

class EventCancellationPolicy {
  const EventCancellationPolicy({
    required this.id,
    required this.title,
    required this.attendeeSummary,
    required this.fullRefundUntilBeforeStart,
  });

  const EventCancellationPolicy.notApplicable()
    : this(
        id: EventCancellationPolicyId.notApplicable,
        title: 'No cancellation policy',
        attendeeSummary:
            'No payment was collected, so attendees can leave without a refund policy.',
        fullRefundUntilBeforeStart: Duration.zero,
      );

  const EventCancellationPolicy.flexible()
    : this(
        id: EventCancellationPolicyId.flexible,
        title: 'Flexible',
        attendeeSummary:
            'Full refund up to 6 hours before the start. No refund after that.',
        fullRefundUntilBeforeStart: const Duration(hours: 6),
      );

  const EventCancellationPolicy.standard()
    : this(
        id: EventCancellationPolicyId.standard,
        title: 'Standard',
        attendeeSummary:
            'Full refund up to 24 hours before the start. No refund after that.',
        fullRefundUntilBeforeStart: const Duration(hours: 24),
      );

  const EventCancellationPolicy.strict()
    : this(
        id: EventCancellationPolicyId.strict,
        title: 'Strict',
        attendeeSummary:
            'Full refund up to 72 hours before the start. No refund after that.',
        fullRefundUntilBeforeStart: const Duration(hours: 72),
      );

  final EventCancellationPolicyId id;
  final String title;
  final String attendeeSummary;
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
}

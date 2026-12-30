import 'package:catch_payments/domain/host_membership.dart';

/// A membership that would make one event cheaper or bookable.
class HostMembershipEventOffer {
  const HostMembershipEventOffer({
    required this.planId,
    required this.planName,
    required this.interval,
    required this.planPriceInPaise,
    required this.memberPriceInPaise,
    required this.savingsInPaise,
    required this.unlocksAccess,
  });

  final String planId;
  final String planName;
  final HostMembershipInterval interval;
  final int planPriceInPaise;
  final int memberPriceInPaise;
  final int savingsInPaise;

  /// Members-only or early access would let the viewer book at all.
  final bool unlocksAccess;

  bool get makesEventFree => memberPriceInPaise == 0 && !unlocksAccess;
}

/// Membership facts for one viewer and event. The event screen builds them
/// on the device with `hostMembershipEventFacts`.
class EventHostMembershipFacts {
  const EventHostMembershipFacts({
    required this.memberPlanName,
    required this.memberStatus,
    required this.entitled,
    required this.listPriceInPaise,
    required this.memberPriceApplied,
    required this.bookingCapReached,
    required this.savingsInPaise,
    required this.membersOnly,
    required this.generalSaleOpensAt,
    required this.offer,
  });

  final String? memberPlanName;
  final HostMembershipStatus? memberStatus;
  final bool entitled;
  final int? listPriceInPaise;
  final bool memberPriceApplied;
  final bool bookingCapReached;
  final int savingsInPaise;
  final bool membersOnly;
  final DateTime? generalSaleOpensAt;
  final HostMembershipEventOffer? offer;
}

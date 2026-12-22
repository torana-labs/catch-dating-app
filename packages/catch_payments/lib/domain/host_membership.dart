import 'package:catch_payments/domain/host_membership_fields.dart';

/// Lifecycle of one member's paid membership with one organizer.
enum HostMembershipStatus {
  trialing('trialing'),
  active('active'),
  pastDue('past_due'),
  paused('paused'),
  canceling('canceling'),
  expired('expired');

  const HostMembershipStatus(this.wireValue);

  final String wireValue;

  static HostMembershipStatus fromWire(String value) =>
      membershipEnum(values, value, (status) => status.wireValue);
}

enum HostMembershipInterval {
  monthly,
  annual;

  static HostMembershipInterval fromWire(String value) =>
      membershipEnum(values, value, (interval) => interval.name);
}

enum HostMembershipPauseInitiator { member, host }

/// How the membership is paid: the provider charges each period
/// (subscription), or the member pays each period up front (prepaid).
enum HostMembershipBilling {
  subscription,
  prepaid;

  static HostMembershipBilling fromWire(String value) =>
      membershipEnum(values, value, (billing) => billing.name);
}

/// Prepaid billing only: what happens when the paid period ends.
enum HostMembershipPrepaidAtPeriodEnd {
  remind,
  pause,
  expire,
  hostPause;

  static HostMembershipPrepaidAtPeriodEnd fromWire(String value) =>
      membershipEnum(values, value, (atPeriodEnd) => atPeriodEnd.name);
}

/// Self-serve actions the server accepts for one membership status.
enum HostMembershipAction { pause, resume, cancelAtPeriodEnd }

/// A member's own `hostMemberships/{id}` document.
class HostMembership {
  const HostMembership({
    required this.id,
    required this.organizerId,
    required this.uid,
    required this.planId,
    required this.planName,
    required this.interval,
    required this.status,
    required this.priceInPaise,
    required this.currency,
    required this.currentPeriodEnd,
    required this.trialEndsAt,
    required this.cancelAtPeriodEnd,
    required this.pauseInitiator,
    required this.memberSince,
    required this.accumulatedTenure,
    required this.tenureStretchStartedAt,
    this.savedInPaise = 0,
    this.memberPricedBookings = 0,
    this.billing = HostMembershipBilling.subscription,
    this.prepaidAtPeriodEnd,
  });

  factory HostMembership.fromMap(String id, Map<Object?, Object?> map) {
    final pause = map['pause'];
    final prepaid = map['prepaid'];
    final tenure = membershipMap(map['tenure'], 'tenure');
    final billing = membershipNullableString(map, 'billing');
    return HostMembership(
      id: id,
      organizerId: membershipString(map, 'organizerId'),
      uid: membershipString(map, 'uid'),
      planId: membershipString(map, 'planId'),
      planName: membershipString(map, 'planName'),
      interval: HostMembershipInterval.fromWire(
        membershipString(map, 'interval'),
      ),
      status: HostMembershipStatus.fromWire(membershipString(map, 'status')),
      priceInPaise: membershipInt(map, 'priceInPaise'),
      currency: membershipString(map, 'currency'),
      currentPeriodEnd: membershipDateTime(map, 'currentPeriodEndMillis'),
      trialEndsAt: membershipDateTime(map, 'trialEndsAtMillis'),
      cancelAtPeriodEnd: membershipBool(map, 'cancelAtPeriodEnd'),
      pauseInitiator: pause == null
          ? null
          : membershipEnum(
              HostMembershipPauseInitiator.values,
              membershipString(membershipMap(pause, 'pause'), 'initiator'),
              (initiator) => initiator.name,
            ),
      memberSince: membershipDateTime(map, 'memberSinceMillis'),
      accumulatedTenure: Duration(
        milliseconds: membershipInt(tenure, 'accumulatedMillis'),
      ),
      tenureStretchStartedAt: membershipDateTime(
        tenure,
        'stretchStartedAtMillis',
      ),
      // Server-kept totals, absent until the first member-priced booking.
      savedInPaise: membershipNullableInt(map, 'savedInPaise') ?? 0,
      memberPricedBookings:
          membershipNullableInt(map, 'memberPricedBookings') ?? 0,
      // Documents written before billing existed are subscriptions.
      billing: billing == null
          ? HostMembershipBilling.subscription
          : HostMembershipBilling.fromWire(billing),
      prepaidAtPeriodEnd: prepaid == null
          ? null
          : HostMembershipPrepaidAtPeriodEnd.fromWire(
              membershipString(
                membershipMap(prepaid, 'prepaid'),
                'atPeriodEnd',
              ),
            ),
    );
  }

  final String id;
  final String organizerId;
  final String uid;
  final String planId;
  final String planName;
  final HostMembershipInterval interval;
  final HostMembershipStatus status;
  final int priceInPaise;

  /// The currency the plan bills in. Member prices are amounts in it, so
  /// they apply only to events priced in the same currency.
  final String currency;
  final DateTime? currentPeriodEnd;
  final DateTime? trialEndsAt;
  final bool cancelAtPeriodEnd;
  final HostMembershipPauseInitiator? pauseInitiator;
  final DateTime? memberSince;
  final Duration accumulatedTenure;
  final DateTime? tenureStretchStartedAt;

  /// What member-priced bookings that were not released saved the member.
  final int savedInPaise;

  /// How many bookings used a member price and were not released.
  final int memberPricedBookings;

  final HostMembershipBilling billing;

  /// Prepaid billing only: what happens when the paid period ends.
  final HostMembershipPrepaidAtPeriodEnd? prepaidAtPeriodEnd;

  /// Members keep their badge while paused; only expiry ends membership.
  bool get isCurrent => status != HostMembershipStatus.expired;

  bool get pausedByHost =>
      status == HostMembershipStatus.paused &&
      pauseInitiator == HostMembershipPauseInitiator.host;

  /// Cumulative membership time across pauses and rejoins.
  Duration tenureAt(DateTime now) {
    final stretch = tenureStretchStartedAt;
    if (stretch == null || now.isBefore(stretch)) return accumulatedTenure;
    return accumulatedTenure + now.difference(stretch);
  }

  /// Mirrors the server's self-serve gates so the UI only offers valid moves.
  Set<HostMembershipAction> get availableActions =>
      billing == HostMembershipBilling.prepaid
      ? _prepaidActions
      : _subscriptionActions;

  /// Prepaid: pause and cancel take effect at the period end, and resume
  /// undoes either before then. A paused prepaid member renews instead.
  Set<HostMembershipAction> get _prepaidActions {
    final pausing =
        prepaidAtPeriodEnd == HostMembershipPrepaidAtPeriodEnd.pause;
    final cancelable = const {
      HostMembershipStatus.active,
      HostMembershipStatus.trialing,
      HostMembershipStatus.pastDue,
    }.contains(status);
    return {
      if (status == HostMembershipStatus.active && !pausing)
        HostMembershipAction.pause,
      if (cancelable && !cancelAtPeriodEnd)
        HostMembershipAction.cancelAtPeriodEnd,
      if (status != HostMembershipStatus.paused &&
          status != HostMembershipStatus.expired &&
          (cancelAtPeriodEnd || pausing))
        HostMembershipAction.resume,
    };
  }

  Set<HostMembershipAction> get _subscriptionActions => switch (status) {
    HostMembershipStatus.active => {
      HostMembershipAction.pause,
      HostMembershipAction.cancelAtPeriodEnd,
    },
    HostMembershipStatus.trialing ||
    HostMembershipStatus.pastDue => {HostMembershipAction.cancelAtPeriodEnd},
    HostMembershipStatus.paused =>
      pausedByHost ? const {} : {HostMembershipAction.resume},
    HostMembershipStatus.canceling || HostMembershipStatus.expired => const {},
  };
}

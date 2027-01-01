import 'package:catch_payments/domain/host_membership_fields.dart';
import 'package:catch_payments/domain/payments_catalog.dart';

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

/// Prepaid billing only: whether the member can pay the next period.
enum HostMembershipRenewal {
  /// No renewal to offer: a subscription, an ended membership, a pending
  /// cancel or pause the member undoes first, or a host billing pause.
  none,

  /// Paid up: renewal opens at [HostMembership.prepaidRenewalOpensAt].
  upcoming,

  /// The renewal window is open, the period ended or the member is paused.
  open,
}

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
    this.endedByOrganizer = false,
    this.provider,
  });

  factory HostMembership.fromMap(String id, Map<Object?, Object?> map) {
    final pause = map['pause'];
    final prepaid = map['prepaid'];
    final tenure = membershipMap(map['tenure'], 'tenure');
    final billing = membershipNullableString(map, 'billing');
    final provider = membershipNullableString(map, 'provider');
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
      // Mirrors `endedByOrganizer` in
      // `functions/src/domain/payments/hostMemberships/stateMachine.ts`.
      endedByOrganizer: switch (prepaid) {
        {'atPeriodEnd': 'expire', 'lastPaymentId': null} =>
          map['cancelAtPeriodEnd'] == true,
        _ => false,
      },
      // A provider this app does not know reads as none, so its copy falls
      // back to neutral words instead of naming the wrong one.
      provider: provider == null
          ? null
          : CatalogPaymentProvider.values.asNameMap()[provider],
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

  /// Whether the organizer ended it and only the days already paid for are
  /// left, so the member can't undo it.
  final bool endedByOrganizer;

  /// The payments catalog provider the membership is paid through; null
  /// when the document names none or one this app does not know.
  final CatalogPaymentProvider? provider;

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

  /// How long before a prepaid period ends its renewal can be paid. Mirrors
  /// `prepaidRenewalLeadMillis` in
  /// `functions/src/domain/payments/hostMemberships/stateMachine.ts`.
  static Duration prepaidRenewalLead(HostMembershipInterval interval) =>
      switch (interval) {
        HostMembershipInterval.monthly => const Duration(days: 3),
        HostMembershipInterval.annual => const Duration(days: 7),
      };

  /// When the next prepaid period can first be paid; null when the period
  /// has no end, so it can be paid now.
  DateTime? get prepaidRenewalOpensAt =>
      currentPeriodEnd?.subtract(prepaidRenewalLead(interval));

  /// Whether a prepaid member can pay the next period at [now]. A display
  /// hint mirroring `prepaidAttempt` in
  /// `functions/src/domain/payments/hostMemberships/checkout.ts`; the server stays the judge.
  /// A pending member cancel or pause offers none: resume undoes it first.
  HostMembershipRenewal renewalAt(DateTime now) {
    final pendingPause =
        status != HostMembershipStatus.paused &&
        prepaidAtPeriodEnd == HostMembershipPrepaidAtPeriodEnd.pause;
    if (billing != HostMembershipBilling.prepaid ||
        !isCurrent ||
        cancelAtPeriodEnd ||
        pausedByHost ||
        pendingPause) {
      return HostMembershipRenewal.none;
    }
    final opensAt = prepaidRenewalOpensAt;
    return opensAt != null && now.isBefore(opensAt)
        ? HostMembershipRenewal.upcoming
        : HostMembershipRenewal.open;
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
      if (!endedByOrganizer &&
          status != HostMembershipStatus.paused &&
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

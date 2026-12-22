import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_fields.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';

enum HostMembershipPlanStatus {
  draft,
  published,
  archived;

  static HostMembershipPlanStatus fromWire(String value) =>
      membershipEnum(values, value, (status) => status.name);
}

/// Enforced plan benefits; free-text perks are fulfilled by the host.
sealed class HostMembershipBenefit {
  const HostMembershipBenefit();

  factory HostMembershipBenefit.fromMap(Map<Object?, Object?> map) =>
      switch (membershipString(map, 'type')) {
        'eventDiscount' => HostMembershipEventDiscount(
          membershipInt(map, 'percentOff'),
        ),
        'earlyAccess' => const HostMembershipEarlyAccess(),
        'membersOnlyAccess' => const HostMembershipMembersOnlyAccess(),
        final type => throw FormatException('Unknown benefit $type.'),
      };

  Map<String, Object?> toPayload();
}

class HostMembershipEventDiscount extends HostMembershipBenefit {
  const HostMembershipEventDiscount(this.percentOff);

  final int percentOff;

  bool get includesEvents => percentOff == 100;

  @override
  Map<String, Object?> toPayload() => {
    'type': 'eventDiscount',
    'percentOff': percentOff,
  };

  @override
  bool operator ==(Object other) =>
      other is HostMembershipEventDiscount && other.percentOff == percentOff;

  @override
  int get hashCode => percentOff.hashCode;
}

class HostMembershipEarlyAccess extends HostMembershipBenefit {
  const HostMembershipEarlyAccess();

  @override
  Map<String, Object?> toPayload() => {'type': 'earlyAccess'};

  @override
  bool operator ==(Object other) => other is HostMembershipEarlyAccess;

  @override
  int get hashCode => 1;
}

class HostMembershipMembersOnlyAccess extends HostMembershipBenefit {
  const HostMembershipMembersOnlyAccess();

  @override
  Map<String, Object?> toPayload() => {'type': 'membersOnlyAccess'};

  @override
  bool operator ==(Object other) => other is HostMembershipMembersOnlyAccess;

  @override
  int get hashCode => 2;
}

/// One membership tier: a published `hostMembershipPlans` document or the
/// managers' plan view. Provider price ids never reach clients' logic.
class HostMembershipPlan {
  const HostMembershipPlan({
    required this.id,
    required this.organizerId,
    required this.name,
    required this.description,
    required this.status,
    required this.monthlyPriceInPaise,
    required this.annualPriceInPaise,
    required this.memberCap,
    required this.activeMemberCount,
    required this.trialDays,
    required this.benefits,
    required this.perks,
    required this.maxUpcomingMemberPricedBookings,
    required this.sortOrder,
    required this.revision,
    this.terms,
  });

  factory HostMembershipPlan.fromMap(String id, Map<Object?, Object?> map) {
    final prices = membershipMap(map['prices'], 'prices');
    int? price(String interval) => prices[interval] == null
        ? null
        : membershipInt(
            membershipMap(prices[interval], interval),
            'amountPaise',
          );
    final benefits = map['benefits'];
    final perks = map['perks'];
    if (benefits is! List<Object?> || perks is! List<Object?>) {
      throw const FormatException('Invalid plan benefits.');
    }
    return HostMembershipPlan(
      id: id,
      organizerId: membershipString(map, 'organizerId'),
      name: membershipString(map, 'name'),
      description: map['description'] is String
          ? map['description']! as String
          : '',
      status: HostMembershipPlanStatus.fromWire(
        membershipString(map, 'status'),
      ),
      monthlyPriceInPaise: price('monthly'),
      annualPriceInPaise: price('annual'),
      memberCap: membershipNullableInt(map, 'memberCap'),
      activeMemberCount: membershipInt(map, 'activeMemberCount'),
      trialDays: membershipInt(map, 'trialDays'),
      benefits: List.unmodifiable(
        benefits.map(
          (item) =>
              HostMembershipBenefit.fromMap(membershipMap(item, 'benefit')),
        ),
      ),
      perks: List.unmodifiable(perks.whereType<String>()),
      maxUpcomingMemberPricedBookings: membershipNullableInt(
        membershipMap(map['limits'], 'limits'),
        'maxUpcomingMemberPricedBookings',
      ),
      sortOrder: membershipInt(map, 'sortOrder'),
      revision: membershipInt(map, 'revision'),
      terms: HostMembershipPlanTerms.tryFromMap(map['terms']),
    );
  }

  final String id;
  final String organizerId;
  final String name;
  final String description;
  final HostMembershipPlanStatus status;
  final int? monthlyPriceInPaise;
  final int? annualPriceInPaise;
  final int? memberCap;
  final int activeMemberCount;
  final int trialDays;
  final List<HostMembershipBenefit> benefits;
  final List<String> perks;
  final int? maxUpcomingMemberPricedBookings;
  final int sortOrder;
  final int revision;

  /// The plan's own payment terms, written by the server on published
  /// plans; null when absent or in a shape this app does not know.
  final HostMembershipPlanTerms? terms;

  /// How this plan sells: its own [terms] when it carries them, else the
  /// terms the catalogs give an organizer whose market prices in
  /// [marketCurrency].
  HostMembershipPlanTerms termsOr(String marketCurrency) =>
      terms ?? HostMembershipPlanTerms.forCurrency(marketCurrency);

  bool get isFull => memberCap != null && activeMemberCount >= memberCap!;

  HostMembershipEventDiscount? get eventDiscount =>
      benefits.whereType<HostMembershipEventDiscount>().firstOrNull;

  bool get hasEarlyAccess =>
      benefits.any((benefit) => benefit is HostMembershipEarlyAccess);

  bool get hasMembersOnlyAccess =>
      benefits.any((benefit) => benefit is HostMembershipMembersOnlyAccess);

  int? priceFor(HostMembershipInterval interval) => switch (interval) {
    HostMembershipInterval.monthly => monthlyPriceInPaise,
    HostMembershipInterval.annual => annualPriceInPaise,
  };

  List<HostMembershipInterval> get intervals => [
    for (final interval in HostMembershipInterval.values)
      if (priceFor(interval) != null) interval,
  ];
}

/// How a plan sells before any checkout exists: the currency its prices are
/// in, whether a period renews by itself, and the provider the member pays
/// on. A published plan may carry them as its `terms`; a plan without them
/// reads them from the organizer's market. The server stays the judge.
class HostMembershipPlanTerms {
  const HostMembershipPlanTerms({
    required this.currency,
    required this.billing,
    this.provider,
  });

  /// A plan document's `terms`, or null when they are missing or this app
  /// cannot read them: an unknown provider or billing, a currency that is
  /// not an ISO 4217 code, or any other shape. Never throws, so terms a
  /// later server writes cannot break an installed app; the plan then
  /// falls back to its market's terms.
  static HostMembershipPlanTerms? tryFromMap(Object? value) {
    if (value is! Map<Object?, Object?>) return null;
    final currency = value['currency'];
    final billing = value['billing'];
    final provider = value['provider'];
    if (currency is! String || !_currencyPattern.hasMatch(currency)) {
      return null;
    }
    if (billing is! String || provider is! String) return null;
    final knownBilling = HostMembershipBilling.values.asNameMap()[billing];
    final knownProvider = CatalogPaymentProvider.values.asNameMap()[provider];
    if (knownBilling == null || knownProvider == null) return null;
    return HostMembershipPlanTerms(
      currency: currency,
      billing: knownBilling,
      provider: knownProvider,
    );
  }

  static final _currencyPattern = RegExp(r'^[A-Z]{3}$');

  /// The terms the catalogs give plans priced in [currency]. Billing mirrors
  /// `routeMembershipBilling` in
  /// `functions/src/hostMemberships/prepaidRouting.ts`: prepaid when every
  /// provider serving the currency's market takes prepaid periods. The
  /// provider is named only when the market has exactly one, so a market
  /// with several reads neutral words rather than a guess.
  factory HostMembershipPlanTerms.forCurrency(String currency) {
    final providers = providersForCurrency(currency);
    final prepaid =
        providers.isNotEmpty &&
        providers.every(
          (provider) => provider.abilities.recurring == 'prepaid',
        );
    return HostMembershipPlanTerms(
      currency: currency,
      billing: prepaid
          ? HostMembershipBilling.prepaid
          : HostMembershipBilling.subscription,
      provider: prepaid && providers.length == 1 ? providers.single : null,
    );
  }

  /// ISO 4217 code the plan's prices are minor units of.
  final String currency;
  final HostMembershipBilling billing;

  /// The provider the member pays on; null when it cannot be told.
  final CatalogPaymentProvider? provider;

  bool get isPrepaid => billing == HostMembershipBilling.prepaid;
}

/// Advisory pricing guidance for plans that include or discount events.
enum HostMembershipPricingHint {
  /// No discount benefit, or not enough information to compare.
  none,

  /// The plan costs less than a regular's typical monthly ticket spend that
  /// it gives away, so frequent members may cost the host money.
  belowTypicalSpend,

  /// The plan is in line with what regulars already spend.
  healthy,
}

/// Regulars are assumed to attend weekly when comparing a plan's monthly
/// price with the ticket revenue its event discount gives away.
const hostMembershipPricingHintEventsPerMonth = 4;

/// Never blocks saving; shown beside the price in the plan editor.
HostMembershipPricingHint hostMembershipPricingHint({
  required int? monthlyPriceInPaise,
  required int? annualPriceInPaise,
  required int? typicalEventPriceInPaise,
  required int? discountPercent,
}) {
  final monthly =
      monthlyPriceInPaise ??
      (annualPriceInPaise == null ? null : annualPriceInPaise ~/ 12);
  if (monthly == null ||
      typicalEventPriceInPaise == null ||
      typicalEventPriceInPaise <= 0 ||
      discountPercent == null ||
      discountPercent <= 0) {
    return HostMembershipPricingHint.none;
  }
  final givenAway =
      typicalEventPriceInPaise *
      hostMembershipPricingHintEventsPerMonth *
      discountPercent ~/
      100;
  return monthly < givenAway
      ? HostMembershipPricingHint.belowTypicalSpend
      : HostMembershipPricingHint.healthy;
}

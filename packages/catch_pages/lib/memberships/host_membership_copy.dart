import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/host_membership.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_ui/catch_ui.dart';

/// A membership amount in [currency], the plan's or membership's own: its
/// minor units formatted by the market catalog, so INR reads as before.
String hostMembershipPrice(int paise, {required String currency}) =>
    EventFormatters.priceInPaise(paise, currencyCode: currency);

String hostMembershipIntervalPrice(
  AppLocalizations l10n,
  int paise,
  HostMembershipInterval interval, {
  required String currency,
}) {
  final price = hostMembershipPrice(paise, currency: currency);
  return switch (interval) {
    HostMembershipInterval.monthly => l10n.membershipsPricePerMonth(
      price: price,
    ),
    HostMembershipInterval.annual => l10n.membershipsPricePerYear(price: price),
  };
}

/// The provider's brand name for a sentence, or neutral words when the
/// provider is unknown. Never guesses one.
String hostMembershipProviderName(
  AppLocalizations l10n,
  CatalogPaymentProvider? provider,
) => provider?.label ?? l10n.membershipsPaymentPageFallback;

/// The brand name of the provider that renews a subscription: the one the
/// membership or plan records, else the only provider of its currency's
/// market. A record that settles neither predates every other provider, so it
/// is the sign-in provider's.
String hostSubscriptionProviderName(
  CatalogPaymentProvider? provider, {
  required String currency,
}) =>
    (provider ??
            HostMembershipPlanTerms.forCurrency(currency).provider ??
            signInPaymentProvider)
        .label;

String hostMembershipStatusLabel(
  AppLocalizations l10n,
  HostMembership membership,
) => hostMembershipStatusLabelFor(
  l10n,
  membership.status,
  pausedByHost: membership.pausedByHost,
);

String hostMembershipStatusLabelFor(
  AppLocalizations l10n,
  HostMembershipStatus status, {
  bool pausedByHost = false,
}) => switch (status) {
  HostMembershipStatus.trialing => l10n.membershipsStatusTrialing,
  HostMembershipStatus.active => l10n.membershipsStatusActive,
  HostMembershipStatus.pastDue => l10n.membershipsStatusPastDue,
  HostMembershipStatus.paused =>
    pausedByHost
        ? l10n.membershipsStatusPausedByHost
        : l10n.membershipsStatusPaused,
  HostMembershipStatus.canceling => l10n.membershipsStatusCanceling,
  HostMembershipStatus.expired => l10n.membershipsStatusExpired,
};

CatchBadgeTone hostMembershipStatusTone(HostMembershipStatus status) =>
    switch (status) {
      HostMembershipStatus.trialing ||
      HostMembershipStatus.active => CatchBadgeTone.success,
      HostMembershipStatus.pastDue => CatchBadgeTone.warning,
      HostMembershipStatus.paused ||
      HostMembershipStatus.canceling => CatchBadgeTone.neutral,
      HostMembershipStatus.expired => CatchBadgeTone.neutral,
    };

String hostMembershipBenefitLabel(
  AppLocalizations l10n,
  HostMembershipBenefit benefit,
) => switch (benefit) {
  HostMembershipEventDiscount(:final percentOff) =>
    percentOff == 100
        ? l10n.membershipsBenefitEventsIncluded
        : l10n.membershipsBenefitEventDiscount(percent: percentOff),
  HostMembershipEarlyAccess() => l10n.membershipsBenefitEarlyAccess,
  HostMembershipMembersOnlyAccess() => l10n.membershipsBenefitMembersOnly,
};

/// The plan's cheapest billing option, as shown on a plan row.
String? hostMembershipPlanPriceSummary(
  AppLocalizations l10n,
  HostMembershipPlan plan, {
  required String currency,
}) {
  for (final interval in plan.intervals) {
    final price = plan.priceFor(interval);
    if (price != null) {
      return hostMembershipIntervalPrice(
        l10n,
        price,
        interval,
        currency: currency,
      );
    }
  }
  return null;
}

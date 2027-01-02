import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_policy.dart'
    show EventAdmissionFormat, EventPrivateAccessMode;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/domain/payment_markets.dart';

/// Why guests cannot book an event in the apps, the reason that no other fix
/// can lift first.
///
/// The server checks the same things when booking is turned on
/// (`assertPublicRegistrationAvailability`); this says which one it is.
enum OutmoreBookingBlock {
  canceled,
  started,
  soldElsewhere,
  pageHidden,
  currency,
  inviteOnly,
  approval,
  members,
  places,
  price;

  /// What the page says, and how to change it where the host can.
  String reason(AppLocalizations l10n) => switch (this) {
    canceled => l10n.hostEventsSourcesBlockCanceled,
    started => l10n.hostEventsSourcesBlockStarted,
    soldElsewhere => l10n.hostEventsSourcesBlockElsewhere,
    pageHidden => l10n.hostEventsSourcesBlockPage,
    currency => l10n.hostEventsSourcesBlockCurrency,
    inviteOnly => l10n.hostEventsSourcesBlockInvite,
    approval => l10n.hostEventsSourcesBlockApproval,
    members => l10n.hostEventsSourcesBlockMembers,
    places => l10n.hostEventsSourcesBlockPlaces,
    price => l10n.hostEventsSourcesBlockPrice,
  };

  /// Where the host lifts it; null when nothing they set can.
  OutmoreBookingFix? get fix => switch (this) {
    canceled || started || currency => null,
    pageHidden => OutmoreBookingFix.page,
    approval => OutmoreBookingFix.whoCanBook,
    soldElsewhere ||
    inviteOnly ||
    members ||
    places ||
    price => OutmoreBookingFix.editEvent,
  };
}

/// The page that lifts an [OutmoreBookingBlock].
enum OutmoreBookingFix { page, whoCanBook, editEvent }

/// Whether an event in [currency] can open booking in the apps.
///
/// The payments catalog decides: booking opens where a provider serves the
/// currency's market, and stays closed for a currency with no market or no
/// provider, such as GBP. The website projects a paid event on the same
/// answer, and the server still opens paid booking only once it can prepare a
/// payment route for the organizer.
bool standaloneRegistrationCurrency(String currency) =>
    opensOrganizerCheckout(currency);

/// What keeps guests from booking [event] in the apps at [now]; null when the
/// switch can go on.
OutmoreBookingBlock? outmoreBookingBlock({
  required Organizer organizer,
  required Event event,
  required DateTime now,
}) {
  if (event.isCancelled) return OutmoreBookingBlock.canceled;
  if (!event.startTime.isAfter(now)) return OutmoreBookingBlock.started;
  if (event.externalBooking != null) return OutmoreBookingBlock.soldElsewhere;
  if (organizer.appVisibility != OrganizerAppVisibility.discoverable ||
      organizer.publicPage?.allowsPublicWebRead != true) {
    return OutmoreBookingBlock.pageHidden;
  }
  if (!standaloneRegistrationCurrency(event.currency)) {
    return OutmoreBookingBlock.currency;
  }
  final policy = event.effectiveEventPolicy;
  final admission = policy.admissionPolicy;
  if (admission.format == EventAdmissionFormat.inviteOnly ||
      admission.inviteRequired ||
      admission.privateAccessPolicy.mode != EventPrivateAccessMode.none) {
    return OutmoreBookingBlock.inviteOnly;
  }
  if (admission.format == EventAdmissionFormat.manualApproval ||
      admission.manualApprovalRequired) {
    return OutmoreBookingBlock.approval;
  }
  if (admission.format == EventAdmissionFormat.membersOnly ||
      admission.membershipRequired) {
    return OutmoreBookingBlock.members;
  }
  if (admission.format != EventAdmissionFormat.open ||
      admission.cohortCapacityLimits.isNotEmpty ||
      admission.balancedRatioPolicy != null ||
      admission.crossPathsPairInventory.enabled ||
      event.constraints.maxMen != null ||
      event.constraints.maxWomen != null ||
      event.crossPathsPairHeldCount != 0 ||
      event.crossPathsPairConfirmedCount != 0 ||
      event.crossPathsPairHeldCohortCounts.values.any((count) => count != 0)) {
    return OutmoreBookingBlock.places;
  }
  final price = event.priceInPaise;
  if (policy.basePriceInPaise != price ||
      (price != 0 && (price < 100 || price > 100000000)) ||
      policy.pricingPolicy.cohortAdjustments.isNotEmpty ||
      policy.pricingPolicy.demandPricingRules.isNotEmpty) {
    return OutmoreBookingBlock.price;
  }
  return null;
}

import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_organizers/domain/organizer_web_address.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:flutter/foundation.dart';

/// The figures under Last 30 days, in board order.
enum OrganizerStatKind { bookings, ticketSales, pageVisits, followers }

@immutable
class OrganizerStat {
  const OrganizerStat({
    required this.kind,
    required this.value,
    this.previousValue,
    this.currencyCode,
  });

  final OrganizerStatKind kind;
  final num value;

  /// The same figure for the thirty days before, for the change note.
  final num? previousValue;

  /// Set for money in minor units.
  final String? currencyCode;
}

/// Where Last 30 days stands.
enum OrganizerNumbers {
  /// The host may see neither events nor sales, so there are none to show.
  hidden,
  loading,
  ready,
  failed,

  /// The organizer has not run an event yet.
  none,
}

/// Where something the organizer connects stands: a payment provider, a
/// WhatsApp number or a web address.
enum OrganizerConnection {
  missing,

  /// The next step is the organizer's.
  unfinished,

  /// The provider is, or we are, checking something, and the organizer has
  /// nothing to do.
  waiting,
  ready,
  broken,
}

/// What the page still needs before guests can see it.
enum OrganizerPageStep {
  /// A name, a city, an area and a few words: the server asks for all four.
  words,
  pictures,

  /// Only the switch is left, and only the owner has it.
  show,
}

/// What a row or button on the Organizer tab asks for.
enum OrganizerAction {
  editPage,
  pageNotes,
  copyLink,
  journey,
  insights,
  retryNumbers,
  createEvent,
  payments,
  sales,
  memberships,
  bill,
  team,
  whatsapp,
  agents,
  webAddress,
  settings,
  help,
}

/// Everything the Organizer tab shows, as plain values. A figure still being
/// read, or that could not be read, is null: its row then says what the
/// screen is for and claims nothing.
@immutable
class OrganizerState {
  const OrganizerState({
    required this.organizer,
    required this.isOwner,
    this.can = const {},
    this.accessPending = false,
    this.ownerName = '',
    this.pageLive = false,
    this.hasLink = false,
    this.pageStep,
    this.pageStarted = true,
    this.numbers = OrganizerNumbers.hidden,
    this.stats = const <OrganizerStat>[],
    this.payments,
    this.paymentsProvider,
    this.nothingSold = false,
    this.memberCount,
    this.planCount,
    this.trial,
    this.whatsapp,
    this.agentCount,
    this.webAddress,
    this.accountName,
  });

  final Organizer organizer;

  /// The owner can do everything here, and alone sees the platform bill.
  final bool isOwner;

  /// What the signed-in person can do; everything for the owner.
  final Set<OrganizerPermission> can;

  /// What they can do has not been read yet.
  final bool accessPending;

  /// Who to ask for more.
  final String ownerName;

  /// The public page is on the website.
  final bool pageLive;

  /// The page has an address to copy.
  final bool hasLink;

  /// What the page needs next; null once guests can see it.
  final OrganizerPageStep? pageStep;

  /// The page already says something about the organizer.
  final bool pageStarted;

  final OrganizerNumbers numbers;
  final List<OrganizerStat> stats;

  /// The provider the organizer sells tickets through, and its name; null
  /// where the app connects none.
  final OrganizerConnection? payments;
  final String? paymentsProvider;

  final bool nothingSold;
  final int? memberCount;
  final int? planCount;

  /// The free trial; the owner's only.
  final HostTrialStatus? trial;

  final OrganizerConnection? whatsapp;
  final int? agentCount;

  /// The organizer's own web address; null while it is read, and for anyone
  /// but the owner.
  final WebAddressStanding? webAddress;

  /// The signed-in person's first name, for the Settings row.
  final String? accountName;

  int get teamCount => organizer.displayHostProfiles.length;

  /// Shown once web addresses are switched on and the organizer may have one.
  bool get showsWebAddress =>
      webAddress != null &&
      (webAddress!.canManage || webAddress!.address != null);

  bool has(OrganizerPermission permission) => can.contains(permission);
}

/// Where the organizer's own web address stands; null when there is none.
OrganizerConnection? organizerWebAddressConnection(
  WebAddressStanding? standing,
) {
  final address = standing?.address;
  return switch (address?.status) {
    null || WebAddressStatus.ended => null,
    WebAddressStatus.waiting
        when address?.problem != WebAddressProblem.review =>
      OrganizerConnection.unfinished,
    WebAddressStatus.waiting ||
    WebAddressStatus.settingUp => OrganizerConnection.waiting,
    WebAddressStatus.live => OrganizerConnection.ready,
    WebAddressStatus.stopped ||
    WebAddressStatus.paused ||
    WebAddressStatus.failed => OrganizerConnection.broken,
  };
}

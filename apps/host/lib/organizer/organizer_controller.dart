import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_forms/domain/forms/host_form_payment.dart';
import 'package:catch_host_app/forms/host_form_payment_controller.dart';
import 'package:catch_host_app/organizer/memberships/host_memberships_controller.dart';
import 'package:catch_host_app/organizer/messaging_state.dart';
import 'package:catch_host_app/organizer/organizer_refunds_controller.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/organizer/payments/host_key_connection_controller.dart';
import 'package:catch_host_app/organizer/payments/host_onboarded_connection_controller.dart';
import 'package:catch_host_app/organizer/payments_state.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/data/agent_connections_repository.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/data/organizer_web_address_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_payments/domain/host_membership_plan.dart';
import 'package:catch_payments/domain/host_organizer_billing_status.dart';
import 'package:catch_payments/domain/payment_markets.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'organizer_controller.g.dart';

/// Who is signed in, the organizers they run, and the one on screen.
@immutable
class HostOrganizerScope {
  const HostOrganizerScope({
    required this.uid,
    required this.organizers,
    required this.organizer,
  });

  final String uid;
  final List<Organizer> organizers;

  /// Null when the account runs no organizer, or not the one asked for.
  final Organizer? organizer;

  bool get isOwner => organizer?.isOwnedBy(uid) ?? false;
}

/// The organizer screens' common read: a scope, or why there is none yet.
typedef HostOrganizerScopeRead = ({
  HostOrganizerScope? scope,
  HostOrganizerScopeGap? gap,
  Object? error,
});

/// Why there is no [HostOrganizerScope] yet.
enum HostOrganizerScopeGap { loading, signedOut, authError, organizersError }

/// The organizer screens' common read: the signed-in account and its
/// operable organizers, a listener each. With [organizerId] the screen is
/// for that organizer; without it, for the one the shell has selected.
@riverpod
HostOrganizerScopeRead hostOrganizerScope(Ref ref, {String? organizerId}) {
  final uidValue = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
  final uid = uidValue.value;
  if (uid == null) {
    if (uidValue.hasError) {
      return (
        scope: null,
        gap: HostOrganizerScopeGap.authError,
        error: uidValue.error,
      );
    }
    return (
      scope: null,
      gap: uidValue.isLoading
          ? HostOrganizerScopeGap.loading
          : HostOrganizerScopeGap.signedOut,
      error: null,
    );
  }
  final organizersValue = catchAsyncStateFromAsyncValue(
    ref.watch(hostOperableOrganizersProvider(uid)),
  );
  final organizers = organizersValue.value;
  if (organizers == null) {
    return organizersValue.hasError
        ? (
            scope: null,
            gap: HostOrganizerScopeGap.organizersError,
            error: organizersValue.error,
          )
        : (scope: null, gap: HostOrganizerScopeGap.loading, error: null);
  }
  final Organizer? organizer;
  if (organizerId != null && organizerId.isNotEmpty) {
    organizer = organizers.where((item) => item.id == organizerId).firstOrNull;
  } else {
    organizer = resolveSelectedHostOrganizer(
      organizers,
      selectedOrganizerId: ref.watch(hostOrganizerSelectionProvider(uid)),
    );
  }
  return (
    scope: HostOrganizerScope(
      uid: uid,
      organizers: organizers,
      organizer: organizer,
    ),
    gap: null,
    error: null,
  );
}

/// While watched, reads the guest page again each time the organizer's saved
/// details change, since what was saved is on that page now.
@riverpod
void organizerPagePreviewRefresh(Ref ref, {String? organizerId}) => ref.listen(
  hostOrganizerScopeProvider(organizerId: organizerId),
  (previous, next) {
    final was = previous?.scope?.organizer;
    final saved = next.scope?.organizer;
    if (was != null && saved != null && was != saved) {
      ref.invalidate(organizerPagePreviewProvider(saved.id));
    }
  },
);

/// The organizer screens' commands on their reads.
@riverpod
HostOrganizerReadActions hostOrganizerReadActions(Ref ref) =>
    HostOrganizerReadActions(ref);

/// Starts the organizer screens' reads again after a failure.
class HostOrganizerReadActions {
  HostOrganizerReadActions(this._ref);

  final Ref _ref;

  /// Starts the scope reads again after one failed.
  void retryScope() {
    _ref.invalidate(uidProvider);
    final uid = _ref.read(uidProvider).value;
    if (uid != null) hostOperableOrganizerReads(uid).forEach(_ref.invalidate);
  }

  /// Reads the thirty-day report again after a failure.
  void retryNumbers(Organizer organizer) {
    final report = _report(_ref.read, organizer);
    if (report != null) _ref.invalidate(report);
  }

  /// Restarts the listener on what the organizer's hosts can do.
  void retryAccess(String organizerId) =>
      _ref.invalidate(watchOrganizerAccessProvider(organizerId));

  /// Restarts the bills listener and the billing status read after a failure.
  void retryBills(String organizerId) {
    _ref
      ..invalidate(hostOrganizerBillsProvider(organizerId))
      ..invalidate(hostOrganizerBillingStatusStreamProvider(organizerId));
  }
}

/// The public page as an address, or null until the page has a route.
Uri? organizerPageUri(Organizer organizer) {
  final path = organizer.publicPage?.canonicalPath;
  if (path == null) return null;
  return AppConfig.publicSiteUrl.resolve(path);
}

/// [uri] without its scheme or a trailing slash, as the board prints it.
String organizerPageLink(Uri uri) {
  final text = '${uri.host}${uri.path}';
  return text.endsWith('/') ? text.substring(0, text.length - 1) : text;
}

/// Which organizer the tab is for and who is looking.
@immutable
class OrganizerTabRequest {
  const OrganizerTabRequest({required this.organizer, required this.uid});

  final Organizer organizer;
  final String uid;

  @override
  bool operator ==(Object other) =>
      other is OrganizerTabRequest &&
      other.organizer == organizer &&
      other.uid == uid;

  @override
  int get hashCode => Object.hash(organizer, uid);
}

/// What the signed-in person can do for one organizer.
@immutable
class OrganizerMember {
  const OrganizerMember({
    required this.isOwner,
    required this.can,
    required this.ownerName,
    this.pending = false,
    this.failedAccess,
  });

  final bool isOwner;

  /// Everything for the owner; for a host, what the owner turned on.
  final Set<OrganizerPermission> can;

  /// Who a host asks for more.
  final String ownerName;

  /// What a host can do is still being read, so [can] says nothing yet.
  final bool pending;

  /// What a host can do could not be read. Until it is, [can] is the little
  /// every host has, and a screen it closes may well be open to them.
  final ({Object error, VoidCallback onRetry})? failedAccess;

  bool has(OrganizerPermission permission) => can.contains(permission);
}

/// What [OrganizerTabRequest.uid] can do for the organizer, so its screens
/// show only what works. The server decides every request by the same
/// permissions. When they can't be read, a host keeps what hosts had before
/// permissions, which is less than any money or contact details.
@riverpod
OrganizerMember organizerMember(Ref ref, OrganizerTabRequest request) {
  final organizer = request.organizer;
  final ownerName = organizerOwnerName(organizer);
  if (organizer.isOwnedBy(request.uid)) {
    return OrganizerMember(
      isOwner: true,
      can: OrganizerPermission.everything,
      ownerName: ownerName,
    );
  }
  final accessRead = watchOrganizerAccessProvider(organizer.id);
  final access = catchAsyncStateFromAsyncValue(ref.watch(accessRead));
  return OrganizerMember(
    isOwner: false,
    can: switch (access) {
      CatchAsyncState(value: final access?) => access.hostCan(request.uid),
      CatchAsyncState(hasError: true) => OrganizerPermission.beforePermissions,
      _ => const {},
    },
    ownerName: ownerName,
    pending: !access.hasData && !access.hasError,
    failedAccess: switch (access) {
      CatchAsyncState(value: null, :final error?) => (
        error: error,
        onRetry: () => ref.invalidate(accessRead),
      ),
      _ => null,
    },
  );
}

/// Whether the signed-in person can do [permission] for the organizer, for a
/// screen that knows only its id. The records they read already leave out
/// what they may not see; this hides what would be refused. True until the
/// organizer is known, when there is nothing to act on.
@riverpod
bool hostCan(Ref ref, String organizerId, OrganizerPermission permission) {
  final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
  if (uid == null) return true;
  final organizer = catchAsyncStateFromAsyncValue(
    ref.watch(hostOperableOrganizersProvider(uid)),
  ).value?.where((organizer) => organizer.id == organizerId).firstOrNull;
  if (organizer == null) return true;
  return ref
      .watch(
        organizerMemberProvider(
          OrganizerTabRequest(organizer: organizer, uid: uid),
        ),
      )
      .has(permission);
}

// provider-graph: high-fan-out:organizerTabControllerProvider accepted -- One route read model for the Organizer tab: who is signed in and what the owner lets them do, then one figure for each row (payments, refunds, memberships, the bill, WhatsApp, agents, numbers). A row the person may not see is not read, and each figure keeps its own read owner.
/// The Organizer tab composed from its read owners. Each row reads only what
/// the signed-in person may see, and a row whose figure is missing still
/// opens its screen.
@riverpod
OrganizerState organizerTabController(Ref ref, OrganizerTabRequest request) {
  final organizer = request.organizer;
  final id = organizer.id;
  final member = ref.watch(organizerMemberProvider(request));
  final currency = currencyCodeForCityName(organizer.location);
  final live = organizer.publicPage?.isPublicWebsiteEnabled ?? false;
  T? read<T>(AsyncValue<T?> value) =>
      catchAsyncStateFromAsyncValue(value).value;

  final owner = member.isOwner;
  final bills = owner ? read(ref.watch(hostOrganizerBillsProvider(id))) : null;
  final trial = owner
      ? read(ref.watch(hostOrganizerBillingStatusProvider(id)))
      : null;
  // Only the owner's trial says whether there has been an event at all.
  final noEventYet = trial?.trial.state == HostTrialState.notStarted;
  final numbers = _numbers(ref, organizer, member, currency, noEventYet);

  final money = member.has(OrganizerPermission.money);
  final provider = hostConnectableProviders(
    currency,
    organizerType: organizer.organizerType,
  ).firstOrNull;
  // Few providers leave a refund to the organizer; the rest have none to ask
  // about.
  final refundsByHand = organizerProvidersForCurrency(
    currency,
  ).any((provider) => provider.abilities.refund == 'manual');
  final refunds = owner && refundsByHand
      ? catchAsyncStateFromAsyncValue(
          ref.watch(organizerRefundsControllerProvider(id)),
        )
      : null;
  final memberships = money
      ? read(ref.watch(hostMembershipsControllerProvider(id)))
      : null;

  return OrganizerState(
    organizer: organizer,
    isOwner: owner,
    can: member.can,
    accessPending: member.pending,
    accessFailed: member.failedAccess != null,
    ownerName: member.ownerName,
    pageLive: live,
    hasLink: organizerPageUri(organizer) != null,
    pageStep: live ? null : _pageStep(organizer),
    pageStarted: organizer.description.trim().isNotEmpty,
    numbers: numbers.stage,
    stats: numbers.stats,
    payments: money && provider != null
        ? _paymentConnection(ref, organizer, provider)
        : null,
    paymentsProvider: provider?.label,
    refundsToMake: refunds?.value?.refunds.length ?? 0,
    refundsUnread: refunds != null && refunds.value == null && refunds.hasError,
    nothingSold: noEventYet && numbers.stage == OrganizerNumbers.none,
    memberCount: memberships?.program.memberCount,
    planCount: memberships?.plans
        .where((plan) => plan.status != HostMembershipPlanStatus.archived)
        .length,
    bill: bills?.firstOrNull,
    trial: trial?.trial,
    now: ref.watch(appClockProvider).now(),
    whatsapp: member.has(OrganizerPermission.messages)
        ? _whatsappConnection(read(ref.watch(hostMessagingSetupProvider(id))))
        : null,
    agentCount: member.can.isEmpty
        ? null
        : read(ref.watch(agentConnectionsProvider(id)))?.length,
    webAddress: member.isOwner
        ? read(ref.watch(organizerWebAddressStandingProvider(id)))
        : null,
    accountName: _firstName(read(ref.watch(watchUserProfileProvider))),
  );
}

/// What an unseen page needs next, in the order the editor asks for it.
OrganizerPageStep _pageStep(Organizer organizer) {
  final words = [
    organizer.name,
    organizer.description,
    organizer.location,
    organizer.area,
  ];
  if (words.any((value) => value.trim().isEmpty)) {
    return OrganizerPageStep.words;
  }
  return organizer.logoPhotoUrl == null || organizer.organizerPhotos.isEmpty
      ? OrganizerPageStep.pictures
      : OrganizerPageStep.show;
}

/// Where [provider]'s account stands; null while it is read.
OrganizerConnection? _paymentConnection(
  Ref ref,
  Organizer organizer,
  CatalogPaymentProvider provider,
) {
  final HostPaymentConnectionState? state;
  switch (hostPaymentConnectPath(provider)) {
    case HostPaymentConnectPath.signIn:
      state = catchAsyncStateFromAsyncValue(
        ref.watch(hostFormPaymentControllerProvider(organizer.id)),
      ).value?.setup.connectionState;
    case HostPaymentConnectPath.onboarding:
      final account = hostOnboardedPaymentProvider(provider);
      state = account == null
          ? null
          : catchAsyncStateFromAsyncValue(
              ref.watch(
                hostOnboardedConnectionControllerProvider(
                  organizer.id,
                  account,
                ),
              ),
            ).value?.connectionState;
    case HostPaymentConnectPath.secretKey:
      final key = hostKeyPaymentProvider(provider);
      final read = key == null
          ? null
          : catchAsyncStateFromAsyncValue(
              ref.watch(hostKeyConnectionControllerProvider(organizer.id, key)),
            ).value;
      state = read == null
          ? null
          : read.ready
          ? HostPaymentConnectionState.ready
          : read.needsNewKey
          ? HostPaymentConnectionState.needsReconnect
          : read.live.isEmpty
          ? HostPaymentConnectionState.notConnected
          : HostPaymentConnectionState.connecting;
    case HostPaymentConnectPath.none:
      state = null;
  }
  return switch (state) {
    null => null,
    HostPaymentConnectionState.ready => OrganizerConnection.ready,
    HostPaymentConnectionState.connecting => OrganizerConnection.unfinished,
    HostPaymentConnectionState.needsReconnect => OrganizerConnection.broken,
    HostPaymentConnectionState.notConnected => OrganizerConnection.missing,
  };
}

/// Where the organizer's WhatsApp number stands; null while it is read.
OrganizerConnection? _whatsappConnection(HostMessagingSetup? setup) =>
    switch (OrganizerMessagingState(setup: setup).stage) {
      null => null,
      OrganizerMessagingStage.connected => OrganizerConnection.ready,
      OrganizerMessagingStage.needsReconnect => OrganizerConnection.broken,
      OrganizerMessagingStage.unavailable ||
      OrganizerMessagingStage.notConnected => OrganizerConnection.missing,
      OrganizerMessagingStage.connecting ||
      OrganizerMessagingStage.cardNeeded ||
      OrganizerMessagingStage.approvalWaiting ||
      OrganizerMessagingStage.messageNeeded ||
      OrganizerMessagingStage.checking => OrganizerConnection.unfinished,
    };

/// The cached thirty-day report Today also reads; null until the session is
/// known. [look] watches while the tab builds and only reads for a retry.
HostAnalyticsProvider? _report(
  T Function<T>(ProviderListenable<T> provider) look,
  Organizer organizer,
) {
  final session = catchAsyncStateFromAsyncValue(
    look(authenticatedSessionProvider),
  ).value;
  if (session == null) return null;
  final timezone =
      catchAsyncStateFromAsyncValue(
        look(hostAnalyticsDeviceTimezoneProvider),
      ).value ??
      marketForCityName(organizer.location).timeZone;
  return hostAnalyticsProvider(
    HostAnalyticsRead(
      session,
      HostAnalyticsQuery(
        organizerId: organizer.id,
        granularity: HostAnalyticsGranularity.week,
        timezone: timezone,
      ),
    ),
  );
}

/// The thirty-day figures the person may see. Bookings, visits and followers
/// are about events; ticket sales are sales.
({OrganizerNumbers stage, List<OrganizerStat> stats}) _numbers(
  Ref ref,
  Organizer organizer,
  OrganizerMember member,
  String currency,
  bool noEventYet,
) {
  const empty = <OrganizerStat>[];
  final events = member.has(OrganizerPermission.events);
  final sales = member.has(OrganizerPermission.sales);
  if (!events && !sales) return (stage: OrganizerNumbers.hidden, stats: empty);
  final provider = _report(ref.watch, organizer);
  if (provider == null) return (stage: OrganizerNumbers.loading, stats: empty);
  final report = catchAsyncStateFromAsyncValue(ref.watch(provider));
  final cards = report.value?.data.summaryCards;
  if (cards == null) {
    return (
      stage: report.hasError
          ? OrganizerNumbers.failed
          : OrganizerNumbers.loading,
      stats: empty,
    );
  }
  OrganizerStat? stat(String id, OrganizerStatKind kind, {String? currency}) {
    final card = cards.where((card) => card.id == id).firstOrNull;
    if (card == null || card.status == HostAnalyticsMetricStatus.missing) {
      return null;
    }
    return OrganizerStat(
      kind: kind,
      value: card.value,
      previousValue: card.previousValue,
      currencyCode: currency,
    );
  }

  final stats = List<OrganizerStat>.unmodifiable([
    if (events)
      ?stat(HostAnalyticsMetricIds.bookings, OrganizerStatKind.bookings),
    if (sales)
      ?stat(
        HostAnalyticsMetricIds.revenue,
        OrganizerStatKind.ticketSales,
        currency: currency,
      ),
    if (events) ...[
      ?stat(HostAnalyticsMetricIds.listingViews, OrganizerStatKind.pageVisits),
      OrganizerStat(
        kind: OrganizerStatKind.followers,
        value: organizer.followerCount,
      ),
    ],
  ]);
  final nothing = stats.every((stat) => stat.value == 0);
  return stats.isEmpty || (noEventYet && nothing)
      ? (stage: OrganizerNumbers.none, stats: empty)
      : (stage: OrganizerNumbers.ready, stats: stats);
}

String? _firstName(UserProfile? profile) {
  if (profile == null) return null;
  final name = profile.firstName.trim().isNotEmpty
      ? profile.firstName
      : profile.accountDisplayName;
  final word = name.trim().split(RegExp(r'\s+')).first;
  return word.isEmpty ? null : word;
}

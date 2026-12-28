import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_kernel/city_catalog.dart';
import 'package:catch_organizers/data/organizer_page_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_payments/data/host_organizer_bills_repository.dart';
import 'package:catch_platform/app_config.dart';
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

/// The Organiser tab composed from its read owners: the organizer listener
/// the screen already holds, the cached thirty-day host report Today also
/// reads, the newest Catch bill for owners and the signed-in profile.
@riverpod
OrganizerState organizerTabController(Ref ref, OrganizerTabRequest request) {
  final organizer = request.organizer;
  final isOwner = organizer.isOwnedBy(request.uid);
  final pageUri = organizerPageUri(organizer);
  final currency = currencyCodeForCityName(organizer.location);
  final stats = _stats(ref, organizer, currency);
  final bills = isOwner
      ? catchAsyncStateFromAsyncValue(
          ref.watch(hostOrganizerBillsProvider(organizer.id)),
        ).value
      : null;
  return OrganizerState(
    organizer: organizer,
    isOwner: isOwner,
    pageLink: pageUri == null ? null : organizerPageLink(pageUri),
    pageLive: organizer.publicPage?.isPublicWebsiteEnabled ?? false,
    stats: stats ?? const <OrganizerStat>[],
    statsPending: stats == null,
    // Message charges are priced on the website only (3.1.3(f)).
    billMinor: switch (bills?.firstOrNull) {
      final bill? when !bill.hasMessageCharges => bill.billMinor,
      _ => null,
    },
    billCurrencyCode: currency,
    accountName: _firstName(
      catchAsyncStateFromAsyncValue(ref.watch(watchUserProfileProvider)).value,
    ),
    helpAvailable: AppConfig.helpUrl != null,
  );
}

/// The thirty-day stats, or null while the report is first read. A failed
/// report keeps the followers figure, which the organizer itself carries.
List<OrganizerStat>? _stats(Ref ref, Organizer organizer, String currency) {
  final followers = OrganizerStat(
    kind: OrganizerStatKind.followers,
    value: organizer.followerCount,
  );
  final session = catchAsyncStateFromAsyncValue(
    ref.watch(authenticatedSessionProvider),
  ).value;
  if (session == null) return null;
  final timezone =
      catchAsyncStateFromAsyncValue(
        ref.watch(hostAnalyticsDeviceTimezoneProvider),
      ).value ??
      marketForCityName(organizer.location).timeZone;
  final report = catchAsyncStateFromAsyncValue(
    ref.watch(
      hostAnalyticsProvider(
        HostAnalyticsRead(
          session,
          HostAnalyticsQuery(
            organizerId: organizer.id,
            granularity: HostAnalyticsGranularity.week,
            timezone: timezone,
          ),
        ),
      ),
    ),
  );
  final cards = report.value?.data.summaryCards;
  if (cards == null) {
    return report.hasError ? [followers] : null;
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

  return List<OrganizerStat>.unmodifiable([
    ?stat(HostAnalyticsMetricIds.bookings, OrganizerStatKind.bookings),
    ?stat(
      HostAnalyticsMetricIds.revenue,
      OrganizerStatKind.ticketSales,
      currency: currency,
    ),
    followers,
    ?stat(HostAnalyticsMetricIds.listingViews, OrganizerStatKind.pageVisits),
  ]);
}

String? _firstName(UserProfile? profile) {
  if (profile == null) return null;
  final name = profile.firstName.trim().isNotEmpty
      ? profile.firstName
      : profile.accountDisplayName;
  final word = name.trim().split(RegExp(r'\s+')).first;
  return word.isEmpty ? null : word;
}

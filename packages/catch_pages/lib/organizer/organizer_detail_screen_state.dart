import 'package:catch_events/domain/page_event.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_pages/public_page_layout.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_profiles/domain/profile_readiness.dart';
import 'package:catch_profiles/domain/user_profile.dart';

enum HostOrganizerDetailRetryIntent { reloadDetail }

enum OrganizerContactActionKind { instagram, phone, email }

enum OrganizerDetailEventRouteTarget { consumerEventDetail, hostEventDetail }

Organizer? organizerDetailInitialOrganizerForRoute({
  required String organizerId,
  required Organizer? initialOrganizer,
}) => initialOrganizer?.id == organizerId ? initialOrganizer : null;

class OrganizerContactAction {
  const OrganizerContactAction._({
    required this.kind,
    required this.label,
    required this.uri,
    required this.openExternally,
  });

  factory OrganizerContactAction.instagram(String handle) {
    return OrganizerContactAction._(
      kind: OrganizerContactActionKind.instagram,
      label: '@$handle',
      uri: Uri.parse('https://instagram.com/$handle'),
      openExternally: true,
    );
  }

  factory OrganizerContactAction.phone(String phoneNumber) {
    return OrganizerContactAction._(
      kind: OrganizerContactActionKind.phone,
      label: phoneNumber,
      uri: Uri(scheme: 'tel', path: phoneNumber),
      openExternally: false,
    );
  }

  factory OrganizerContactAction.email(String email) {
    return OrganizerContactAction._(
      kind: OrganizerContactActionKind.email,
      label: email,
      uri: Uri(scheme: 'mailto', path: email),
      openExternally: false,
    );
  }

  final OrganizerContactActionKind kind;
  final String label;
  final Uri uri;
  final bool openExternally;
}

class OrganizerDetailFollowState {
  const OrganizerDetailFollowState({
    required this.isMember,
    required this.isAuthenticated,
    required this.isMutating,
    required this.pushNotificationsEnabled,
    required this.isPushMutating,
  });

  final bool isMember;
  final bool isAuthenticated;
  final bool isMutating;
  final bool pushNotificationsEnabled;
  final bool isPushMutating;
}

class OrganizerDetailBodyState {
  const OrganizerDetailBodyState({
    required this.page,
    required this.hosts,
    required this.upcomingEvents,
    required this.isHost,
    required this.isAuthenticated,
    required this.isMessageHostPending,
    required this.contactActions,
    required this.messageableHostUids,
    required this.eventRouteTarget,
    required this.followState,
    this.links = const [],
    this.hasMemberships = false,
    this.isPreview = false,
  });

  factory OrganizerDetailBodyState.fromContent(
    HostOrganizerDetailContent content, {
    required AppRole appRole,
    bool isMutating = false,
    bool organizerPushNotificationsEnabled = false,
    bool isOrganizerPushMutating = false,
    bool isMessageHostPending = false,
    bool hasMemberships = false,
    DateTime? now,
  }) => OrganizerDetailBodyState.fromPage(
    page: content.page,
    organizer: content.organizer,
    upcomingEvents: content.upcomingEvents,
    userProfile: content.userProfile,
    uid: content.uid,
    isHost: content.isHost,
    isMember: content.isMember,
    isAuthenticated: content.isAuthenticated,
    appRole: appRole,
    isMutating: isMutating,
    organizerPushNotificationsEnabled: organizerPushNotificationsEnabled,
    isOrganizerPushMutating: isOrganizerPushMutating,
    isMessageHostPending: isMessageHostPending,
    hasMemberships: hasMemberships,
    isPreview: appRole.isHost,
    now: now,
  );

  /// The page record with what this reader may do on it. The Host app opens
  /// it as a preview, with nothing to follow and nobody to message.
  factory OrganizerDetailBodyState.fromPage({
    required OrganizerPage page,
    Organizer? organizer,
    List<PageEvent>? upcomingEvents,
    UserProfile? userProfile,
    String? uid,
    bool isHost = false,
    bool isMember = false,
    bool isMutating = false,
    bool organizerPushNotificationsEnabled = false,
    bool isOrganizerPushMutating = false,
    bool isAuthenticated = false,
    bool isMessageHostPending = false,
    bool hasMemberships = false,
    bool isPreview = false,
    AppRole appRole = AppRole.consumer,
    DateTime? now,
  }) {
    final readAt = now ?? DateTime.now();
    final links = page.linksAt(readAt);
    final isGuest = !appRole.isHost && !isHost;
    final canReachHosts =
        organizer?.supplyCapabilities.hostContactEnabled ?? false;
    final hosts = organizer?.displayHostProfiles ?? const [];
    final canMessageHosts =
        isGuest &&
        isAuthenticated &&
        canReachHosts &&
        userProfile?.hasSocialReadyProfileOn(readAt) == true;
    return OrganizerDetailBodyState(
      page: page,
      hosts: hosts,
      upcomingEvents: upcomingEvents ?? page.upcomingEvents,
      isHost: isHost,
      isAuthenticated: isAuthenticated,
      isMessageHostPending: isMessageHostPending,
      links: links,
      contactActions: [
        // Their own links often hold their Instagram already.
        if (page.instagramHandle case final handle?
            when !links.any((link) => link.url.host.contains('instagram.')))
          OrganizerContactAction.instagram(handle),
        if (canReachHosts) ...[
          if (organizer?.phoneNumber case final phone?)
            OrganizerContactAction.phone(phone),
          if (organizer?.email case final email?)
            OrganizerContactAction.email(email),
        ],
      ],
      messageableHostUids: {
        if (canMessageHosts && uid != null)
          for (final host in hosts)
            if (host.uid != uid) host.uid,
      },
      eventRouteTarget: appRole.isHost
          ? OrganizerDetailEventRouteTarget.hostEventDetail
          : OrganizerDetailEventRouteTarget.consumerEventDetail,
      followState: isGuest
          ? OrganizerDetailFollowState(
              isMember: isMember,
              isAuthenticated: isAuthenticated,
              isMutating: isMutating,
              pushNotificationsEnabled: organizerPushNotificationsEnabled,
              isPushMutating: isOrganizerPushMutating,
            )
          : null,
      // Guests join plans from the page; hosts manage them in the Host app.
      hasMemberships: hasMemberships && !isHost && isAuthenticated,
      isPreview: isPreview,
    );
  }

  final OrganizerPage page;

  /// Who runs it, which only the apps show.
  final List<OrganizerHostProfile> hosts;

  /// Soonest first; the first is the page's next event.
  final List<PageEvent> upcomingEvents;
  final bool isHost;
  final bool isAuthenticated;
  final bool isMessageHostPending;

  /// The links they chose, pinned first, without any that have ended.
  final List<OrganizerPageLink> links;
  final List<OrganizerContactAction> contactActions;
  final Set<String> messageableHostUids;
  final OrganizerDetailEventRouteTarget eventRouteTarget;
  final OrganizerDetailFollowState? followState;

  /// The organizer has a plan a guest can join.
  final bool hasMemberships;

  /// The Host app shows its team the page guests see, and nothing around it
  /// says so.
  final bool isPreview;

  PageEvent? get nextEvent => upcomingEvents.firstOrNull;

  /// The dates after the next one.
  List<PageEvent> get laterEvents => upcomingEvents.skip(1).toList();

  /// Whether the page has something for [section]; one with nothing to show
  /// leaves no gap.
  bool shows(OrganizerPageSection section) => switch (section) {
    OrganizerPageSection.heading ||
    OrganizerPageSection.nextUp ||
    OrganizerPageSection.about => true,
    OrganizerPageSection.follow => followState != null,
    OrganizerPageSection.links => links.isNotEmpty || contactActions.isNotEmpty,
    OrganizerPageSection.notes => page.notes.isNotEmpty,
    OrganizerPageSection.moreDates => upcomingEvents.length > 1,
    OrganizerPageSection.memberships => hasMemberships,
    OrganizerPageSection.photos => page.moments.isNotEmpty,
    OrganizerPageSection.reviews => page.latestReviews.isNotEmpty,
  };
}

sealed class HostOrganizerDetailScreenState {
  const HostOrganizerDetailScreenState();

  factory HostOrganizerDetailScreenState.fromState({
    required CatchAsyncState<OrganizerDetailViewModel?> viewModel,
    required Organizer? initialOrganizer,
    required String? currentUid,
    required AppRole appRole,
    bool authResolved = true,
  }) {
    final content = viewModel.value;
    if (viewModel.status == CatchAsyncStatus.data && content != null) {
      return HostOrganizerDetailContent.fromViewModel(content);
    }
    if (viewModel.status == CatchAsyncStatus.loading &&
        initialOrganizer != null) {
      final shown = appRole.isHost
          ? !authResolved ||
                (currentUid != null && initialOrganizer.isHostedBy(currentUid))
          : initialOrganizer.isPubliclyBrowseable;
      return shown
          ? HostOrganizerDetailLoading(opening: initialOrganizer)
          : const HostOrganizerDetailNotFound();
    }
    return switch (viewModel.status) {
      CatchAsyncStatus.error => HostOrganizerDetailError(
        error: viewModel.error!,
      ),
      CatchAsyncStatus.loading => const HostOrganizerDetailLoading(),
      CatchAsyncStatus.data => const HostOrganizerDetailNotFound(),
    };
  }
}

final class HostOrganizerDetailLoading extends HostOrganizerDetailScreenState {
  const HostOrganizerDetailLoading({this.opening});

  /// The organizer whose card was tapped, so its name and picture stay on
  /// screen while the page loads.
  final Organizer? opening;
}

final class HostOrganizerDetailError extends HostOrganizerDetailScreenState {
  const HostOrganizerDetailError({
    required this.error,
    this.retryIntent = HostOrganizerDetailRetryIntent.reloadDetail,
  });

  final Object error;
  final HostOrganizerDetailRetryIntent retryIntent;
}

final class HostOrganizerDetailNotFound extends HostOrganizerDetailScreenState {
  const HostOrganizerDetailNotFound();
}

final class HostOrganizerDetailContent extends HostOrganizerDetailScreenState {
  const HostOrganizerDetailContent({
    required this.page,
    required this.organizer,
    required this.upcomingEvents,
    required this.userProfile,
    required this.uid,
    required this.isHost,
    required this.isMember,
    required this.isAuthenticated,
  });

  factory HostOrganizerDetailContent.fromViewModel(
    OrganizerDetailViewModel viewModel,
  ) => HostOrganizerDetailContent(
    page: viewModel.page,
    organizer: viewModel.organizer,
    upcomingEvents: viewModel.upcomingEvents,
    userProfile: viewModel.userProfile,
    uid: viewModel.uid,
    isHost: viewModel.isHost,
    isMember: viewModel.isMember,
    isAuthenticated: viewModel.isAuthenticated,
  );

  final OrganizerPage page;
  final Organizer? organizer;
  final List<PageEvent> upcomingEvents;
  final UserProfile? userProfile;
  final String? uid;
  final bool isHost;
  final bool isMember;
  final bool isAuthenticated;
}

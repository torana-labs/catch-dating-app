import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_switcher_sheet.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_pile_keeper.dart';
import 'package:catch_host_app/routing/shell/host_shell_navigation.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_entitlement_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_pages/frame/notifications/foreground_notification_controller.dart';
import 'package:catch_pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_pages/frame/routing/shell/shell_chrome.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The Host app's frame: the four destinations around the branch navigator.
///
/// It keeps the selected organizer in step with the route's requested
/// organizer, opens the organizer switcher, starts Firebase Messaging and
/// tags errors and analytics with the signed-in person. Every screen inside
/// brings its own frame; legacy screens keep their legacy top bars.
class HostShellScreen extends ConsumerStatefulWidget {
  const HostShellScreen({
    super.key,
    required this.navigationShell,
    this.requestedOrganizerId,
  });

  final StatefulNavigationShell navigationShell;
  final String? requestedOrganizerId;

  @override
  ConsumerState<HostShellScreen> createState() => _HostShellScreenState();
}

class _HostShellScreenState extends ConsumerState<HostShellScreen> {
  String? _consumedRequestedOrganizerId;
  String? _scheduledSelection;
  String? _scheduledPlannerHome;

  @override
  void didUpdateWidget(covariant HostShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requestedOrganizerId = widget.requestedOrganizerId?.trim();
    if (requestedOrganizerId != null &&
        requestedOrganizerId.isNotEmpty &&
        requestedOrganizerId != _consumedRequestedOrganizerId) {
      _consumedRequestedOrganizerId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid =
        catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value ?? '';
    final isAuthenticated = uid.isNotEmpty;
    final unreadCount = isAuthenticated
        ? ref.watch(totalUnreadCountProvider(uid))
        : 0;
    final errorLogger = ref.read(errorLoggerProvider);
    final analytics = ref.read(appAnalyticsProvider);
    final loadedOrganizers = isAuthenticated
        ? catchAsyncStateFromAsyncValue(
            ref.watch(hostOperableOrganizersProvider(uid)),
          ).value
        : null;
    final organizers = loadedOrganizers ?? const <Organizer>[];
    final selectedOrganizerId = isAuthenticated
        ? ref.watch(hostOrganizerSelectionProvider(uid))
        : null;
    final requestedOrganizerId = widget.requestedOrganizerId?.trim();
    final hasUnconsumedRequest =
        requestedOrganizerId != null &&
        requestedOrganizerId.isNotEmpty &&
        requestedOrganizerId != _consumedRequestedOrganizerId;
    final selectedOrganizer = resolveSelectedHostOrganizer(
      organizers,
      selectedOrganizerId: selectedOrganizerId,
      preferredOrganizerId: hasUnconsumedRequest ? requestedOrganizerId : null,
    );
    if (hasUnconsumedRequest && loadedOrganizers != null) {
      _consumedRequestedOrganizerId = requestedOrganizerId;
    }
    if (isAuthenticated && selectedOrganizer != null) {
      _scheduleSelectionSync(
        uid: uid,
        organizerId: selectedOrganizer.id,
        currentOrganizerId: selectedOrganizerId,
        // A link that names the organizer is a choice; the first organizer
        // standing in for no choice is not.
        chosen:
            hasUnconsumedRequest &&
            selectedOrganizer.id == requestedOrganizerId,
      );
    }

    if (isAuthenticated) {
      // Reuse the shared FCM-init provider so host and consumer shells cannot
      // drift apart.
      final router = GoRouter.of(context);
      final fcmInitialization = appShellFcmInitializationProvider(uid, router);
      ref.watch(fcmInitialization);
      ref.listen(fcmInitialization, (previous, next) {
        if (!next.hasError) return;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: next.error!,
            stack: next.stackTrace,
            library: 'catch_fcm',
            context: ErrorDescription(
              'while initializing host Firebase Messaging',
            ),
          ),
        );
      });
    }

    ref.watch(phoneImportSignOutProvider);
    errorLogger.setUserId(uid.isEmpty ? null : uid);
    analytics.setUserId(uid.isEmpty ? null : uid);
    ref.listen(uidProvider, (previous, next) {
      final nextUid = next.asData?.value;
      final normalized = nextUid == null || nextUid.isEmpty ? null : nextUid;
      errorLogger.setUserId(normalized);
      analytics.setUserId(normalized);
      if (nextUid != previous?.asData?.value) {
        ref.read(foregroundNotificationControllerProvider.notifier).reset();
      }
      if (nextUid == null && previous?.asData?.value != null) {
        unawaited(ref.read(fcmServiceProvider).reset());
      }
    });

    final size = CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width);
    // Only the sidebar shows who is signed in.
    final profile = isAuthenticated && size == CatchWindowSize.expanded
        ? catchAsyncStateFromAsyncValue(
            ref.watch(watchUserProfileProvider),
          ).value
        : null;
    // The switcher opens with one organizer too: its last row starts another
    // organizer, so an account of one can grow and the sheet can be tested.
    final onSwitchOrganizer = selectedOrganizer != null
        ? () => unawaited(
            _openOrganizerSwitcher(
              uid: uid,
              organizers: organizers,
              selectedOrganizer: selectedOrganizer,
            ),
          )
        : null;
    final l10n = context.l10n;
    final placement = hostShellPlacement(size);
    final plannerOrganizer =
        isAuthenticated &&
            selectedOrganizer != null &&
            hostShowsPlannerNavigation(
              size: size,
              hasWeddingsPlan:
                  catchAsyncStateFromAsyncValue(
                    ref.watch(
                      organizerEntitlementProvider(selectedOrganizer.id),
                    ),
                  ).value?.hasWeddingsPlan ??
                  false,
            )
        ? selectedOrganizer
        : null;
    final canCreateEvents =
        selectedOrganizer != null &&
        ref
            .watch(
              organizerMemberProvider(
                OrganizerTabRequest(organizer: selectedOrganizer, uid: uid),
              ),
            )
            .has(OrganizerPermission.events);
    final header = selectedOrganizer == null
        ? null
        : CatchTabBarIdentity(
            key: const ValueKey<String>('host-shell-organizer-identity'),
            name: selectedOrganizer.name,
            photoUrl: selectedOrganizer.logoPhotoUrl,
            switcher: true,
            note: l10n.hostsHostTodayTooltipSwitchOrganizer,
            onTap: onSwitchOrganizer,
          );
    final footer = profile == null
        ? null
        : CatchTabBarIdentity(
            key: const ValueKey<String>('host-shell-person-identity'),
            name: profile.accountDisplayName,
            photoUrl: profile.primaryPhotoThumbnailUrl,
          );

    if (plannerOrganizer != null) {
      _schedulePlannerHome(GoRouter.of(context).state.uri, plannerOrganizer.id);
    }
    final CatchTabBar<Object?> navigation = plannerOrganizer != null
        ? CatchTabBar<HostPlannerDestination>(
            key: AppShellKeys.navigationBar,
            layout: placement,
            label: l10n.hostPlannerNavigationLabel,
            active:
                // The invite and each host's own screens open over the team.
                GoRouter.of(
                  context,
                ).state.uri.path.startsWith(Routes.hostOrganizerTeamScreen.path)
                ? HostPlannerDestination.crew
                : HostPlannerDestination.weddings,
            onChanged: (destination) => context.go(
              hostPlannerDestinationLocation(destination, plannerOrganizer.id),
            ),
            items: hostPlannerDestinations(l10n: l10n),
            primaryAction: hostPlannerNewWedding(
              l10n: l10n,
              onPressed: () => unawaited(
                GoRouter.of(context).pushNamed(
                  Routes.hostCreateProgramScreen.name,
                  pathParameters: {'organizerId': plannerOrganizer.id},
                ),
              ),
            ),
            header: header,
            footer: footer,
          )
        : CatchTabBar<HostShellDestination>(
            key: AppShellKeys.navigationBar,
            layout: placement,
            label: l10n.appTitleHost,
            active: HostShellDestination
                .values[widget.navigationShell.currentIndex],
            onChanged: (destination) => widget.navigationShell.goBranch(
              destination.index,
              initialLocation:
                  destination.index == widget.navigationShell.currentIndex,
            ),
            items: hostShellDestinations(
              l10n: l10n,
              unreadCount: unreadCount,
              organizerName: selectedOrganizer?.name,
              organizerLogoUrl: selectedOrganizer?.logoPhotoUrl,
              onSwitchOrganizer: onSwitchOrganizer,
            ),
            primaryAction: hostShellNewEvent(
              l10n: l10n,
              onPressed: selectedOrganizer == null || !canCreateEvents
                  ? null
                  : () => unawaited(_openCreateEvent(selectedOrganizer)),
            ),
            header: header,
            footer: footer,
          );

    return CatchWorkspaceHeaderLayout(
      child: CatchAppShell(
        navigation: navigation,
        navigationYieldsToDock: true,
        child: CatchWorkspacePaneScope(
          isSinglePane: true,
          child: widget.navigationShell,
        ),
      ),
    );
  }

  /// A Host tab's home has no place in the weddings navigation, so it opens
  /// the weddings instead. Records and deep links inside a tab stay put.
  void _schedulePlannerHome(Uri location, String organizerId) {
    if (!hostPlannerOpensWeddingsFrom(location)) return;
    final target = hostPlannerDestinationLocation(
      HostPlannerDestination.weddings,
      organizerId,
    );
    if (_scheduledPlannerHome == target) return;
    _scheduledPlannerHome = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scheduledPlannerHome == target) _scheduledPlannerHome = null;
      if (hostPlannerOpensWeddingsFrom(GoRouter.of(context).state.uri)) {
        context.go(target);
      }
    });
  }

  void _scheduleSelectionSync({
    required String uid,
    required String organizerId,
    required String? currentOrganizerId,
    required bool chosen,
  }) {
    if (currentOrganizerId == organizerId ||
        _scheduledSelection == organizerId) {
      return;
    }
    _scheduledSelection = organizerId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final selection = ref.read(hostOrganizerSelectionProvider(uid).notifier);
      if (chosen) {
        selection.select(organizerId);
      } else {
        selection.adopt(organizerId);
      }
      if (_scheduledSelection == organizerId) _scheduledSelection = null;
    });
  }

  Future<void> _openCreateEvent(Organizer organizer) async {
    await GoRouter.of(context).pushNamed(
      Routes.hostCreateEventScreen.name,
      pathParameters: {'organizerId': organizer.id},
      extra: HostCreateEventRouteArguments(initialOrganizer: organizer),
    );
  }

  Future<void> _openOrganizerSwitcher({
    required String uid,
    required List<Organizer> organizers,
    required Organizer selectedOrganizer,
  }) async {
    catchTransitionHaptic();
    final organizerId = await showHostOrganizerSwitcherSheet(
      context: context,
      uid: uid,
      organizers: organizers,
      selectedOrganizerId: selectedOrganizer.id,
    );
    if (!mounted ||
        organizerId == null ||
        organizerId == selectedOrganizer.id) {
      return;
    }
    ref.read(hostOrganizerSelectionProvider(uid).notifier).select(organizerId);
  }
}

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/insights/host_insights_body.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The organizer's Insights: the stats, bookings over time, where visitors
/// came from and the fullest nights for the last 7, 30 or 90 days.
///
/// It resolves who is signed in and which organizer is selected, keeps the
/// chosen period, watches [hostInsightsControllerProvider] and opens a
/// night's event report. The report is the cached host-reports read, so
/// nothing here refreshes on return.
class HostInsightsScreen extends ConsumerStatefulWidget {
  const HostInsightsScreen({
    super.key,
    this.initialOrganizerId,
    this.initialRange = HostInsightsRange.thirtyDays,
  });

  final String? initialOrganizerId;
  final HostInsightsRange initialRange;

  @override
  ConsumerState<HostInsightsScreen> createState() => _HostInsightsScreenState();
}

class _HostInsightsScreenState extends ConsumerState<HostInsightsScreen> {
  late HostInsightsRange _range = widget.initialRange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final uidValue = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = uidValue.value;
    final organizersValue = _organizers(uid);
    final selectedId = uid == null
        ? null
        : ref.watch(hostOrganizerSelectionProvider(uid));
    final organizers = organizersValue.value;
    final organizer = organizers == null
        ? null
        : resolveSelectedHostOrganizer(
            organizers,
            selectedOrganizerId: selectedId,
            preferredOrganizerId: selectedId == null
                ? widget.initialOrganizerId
                : null,
          );

    final member = organizer == null || uid == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: uid),
            ),
          );

    Widget? body;
    HostInsightsState? insights;
    VoidCallback? retryRefresh;
    if (uidValue.hasError && uid == null) {
      body = CatchLocalizedErrorState(
        uidValue.error!,
        title: l10n.loadFailedYourInsights,
        context: AppErrorContext.auth,
        onRetry: () => ref.invalidate(uidProvider),
      );
    } else if (uid == null && !uidValue.isLoading) {
      body = CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.locked(
            title: l10n.hostsHostAuthRequiredScreenTitleSignInRequired,
            message: l10n.hostsHostAuthRequiredScreenMessageSignInToManage,
            action: CatchEmptyAction(
              label: l10n.hostsHostAuthRequiredScreenVisiblecopySignIn,
              onPressed: () => context.go(Routes.authScreen.path),
            ),
          ),
          icon: CatchIcons.locked,
        ),
      );
    } else if (organizersValue.hasError && organizers == null) {
      body = CatchLocalizedErrorState(
        organizersValue.error!,
        title: l10n.loadFailedYourOrganizers,
        context: AppErrorContext.organizer,
        onRetry: () => hostOperableOrganizerReads(uid!).forEach(ref.invalidate),
      );
    } else if (organizers == null) {
      insights = HostInsightsState.loading(_range);
    } else if (organizer == null) {
      body = CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.firstUse(
            title: l10n.hostEventsNoOrganizerTitle,
            message: l10n.emptyTodayNoOrganizerYetBody,
            action: CatchEmptyAction(
              label: l10n.hostEventsCreateOrganizer,
              onPressed: () =>
                  context.pushNamed(Routes.hostCreateOrganizerScreen.name),
            ),
          ),
          icon: CatchIcons.organizer,
        ),
      );
    } else if (member != null &&
        !member.has(OrganizerPermission.events) &&
        !member.has(OrganizerPermission.sales)) {
      body = OrganizerLockedBody(
        member: member,
        permission: OrganizerPermission.events,
      );
    } else {
      final request = HostInsightsRequest(
        organizerId: organizer.id,
        range: _range,
        cityName: organizer.location,
      );
      final state = ref.watch(hostInsightsControllerProvider(request));
      if (state.status == HostInsightsStatus.error) {
        body = CatchLocalizedErrorState(
          state.error!,
          title: l10n.loadFailedYourInsights,
          context: AppErrorContext.organizer,
          onRetry: () =>
              ref.read(hostInsightsActionsProvider).retryInsights(request),
        );
      } else {
        insights = state;
        retryRefresh = () =>
            ref.read(hostInsightsActionsProvider).retryInsights(request);
      }
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-insights-scroll-view'),
        // Insights opens from the Organizer tab and Today, so it is a pushed
        // screen with back to the organizer, not a tab of its own.
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostTodayInsights,
          back: CatchTopBarBack(
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostOrganizerScreen.path,
            ),
          ),
        ),
        body:
            body ??
            HostInsightsBody(
              state: insights!,
              onRangeChanged: (range) => setState(() => _range = range),
              onOpenNight: (night) => _openNight(organizer, night),
              onRetryRefresh: retryRefresh,
              allTime: organizer == null
                  ? null
                  : ref.watch(hostInsightsAllTimeProvider(organizer.id)),
              onOpenReviews: () => context.pushNamed(
                Routes.hostOrganizerReviewsScreen.name,
                queryParameters: {'organizerId': ?organizer?.id},
              ),
              onOpenCameBack: () => context.pushNamed(
                Routes.hostAudienceScreen.name,
                queryParameters: {
                  'organizerId': ?organizer?.id,
                  'filter': HostPeopleFilter.cameBack.name,
                },
              ),
            ),
      ),
    );
  }

  CatchAsyncState<List<Organizer>> _organizers(String? uid) => uid == null
      ? const CatchAsyncState<List<Organizer>>.loading()
      : catchAsyncStateFromAsyncValue(
          ref.watch(hostOperableOrganizersProvider(uid)),
        );

  void _openNight(Organizer? organizer, HostAnalyticsNight night) {
    if (organizer == null) return;
    context.pushNamed(
      Routes.hostAppEventManageScreen.name,
      pathParameters: {'organizerId': organizer.id, 'eventId': night.eventId},
      queryParameters: const {'section': 'report'},
    );
  }
}

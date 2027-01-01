import 'package:catch_host_app/insights/host_insights_body.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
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
    final read = ref.watch(hostOrganizerScopeProvider());
    final scope = read.scope;
    final selectedId = scope == null
        ? null
        : ref.watch(hostOrganizerSelectionProvider(scope.uid));
    final organizer = scope == null
        ? null
        : resolveSelectedHostOrganizer(
            scope.organizers,
            selectedOrganizerId: selectedId,
            preferredOrganizerId: selectedId == null
                ? widget.initialOrganizerId
                : null,
          );
    final member = organizer == null
        ? null
        : ref.watch(
            organizerMemberProvider(
              OrganizerTabRequest(organizer: organizer, uid: scope!.uid),
            ),
          );

    Widget? body;
    var insights = HostInsightsState.loading(_range);
    VoidCallback? retry;
    if (organizer == null) {
      if (read.gap != HostOrganizerScopeGap.loading) {
        body = HostOrganizerScopeBody(
          gap: read.gap,
          error: read.error,
          onRetry: () =>
              ref.read(hostOrganizerReadActionsProvider).retryScope(),
        );
      }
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
      insights = ref.watch(hostInsightsControllerProvider(request));
      retry = () =>
          ref.read(hostInsightsActionsProvider).retryInsights(request);
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-insights-scroll-view'),
        // Insights opens from the Organizer tab and Today, so it is a pushed
        // screen with back to the organizer, not a tab of its own.
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostTodayInsights,
          back: const CatchTopBarBack(),
        ),
        body:
            body ??
            HostInsightsBody(
              state: insights,
              onRangeChanged: (range) => setState(() => _range = range),
              onOpenNight: (night) => _openNight(organizer, night),
              onRetryRefresh: retry,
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

  void _openNight(Organizer? organizer, HostAnalyticsNight night) {
    if (organizer == null) return;
    context.pushNamed(
      Routes.hostAppEventManageScreen.name,
      pathParameters: {'organizerId': organizer.id, 'eventId': night.eventId},
      queryParameters: const {'section': 'report'},
    );
  }
}

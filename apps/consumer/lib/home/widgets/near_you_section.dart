import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/dashboard_home_body.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Events this week in one city: a rail of posters on phones, a grid wider.
///
/// Home shows it under the guest's own plans, and pages with nothing of their
/// own show it under their message. With no events there is nothing to show,
/// so the page leaves it out.
class NearYouSection extends StatelessWidget {
  const NearYouSection({
    super.key = const ValueKey<String>('dashboard-home-near-you'),
    required this.events,
    required this.onOpenEvent,
    required this.onRetry,
    this.city,
    this.onExplore,
  });

  final DashboardSectionModel<List<Event>> events;
  final ValueChanged<Event> onOpenEvent;
  final VoidCallback onRetry;

  /// Named in the heading when the events are not from the guest's own city.
  final String? city;

  /// Opens Explore for the rest; null where the page already has that button.
  final VoidCallback? onExplore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = switch (city) {
      null => l10n.dashboardHomeNearYouTitle,
      final city => l10n.nearbyEventsInCityTitle(city: city),
    };
    if (events.hasError) {
      return CatchSection.failed(
        title: title,
        message: l10n.loadFailedEvents,
        retryLabel: l10n.sharedActionTryAgain,
        onRetry: onRetry,
      );
    }
    final data = events.data;
    final onExplore = this.onExplore;
    return CatchStack(
      children: [
        CatchSection(
          title: title,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchSkeleton.content(
              enabled: data == null,
              child: CatchRail(
                label: title,
                itemWidth: CatchLayout.recommendationRailItemMinWidth,
                wrap:
                    CatchRootScope.sizeClassOf(context) ==
                        CatchWindowSize.compact
                    ? CatchRailMode.never
                    : CatchRailMode.always,
                children: [
                  if (data == null)
                    for (var index = 0; index < 2; index += 1)
                      CatchEventCard(
                        variant: CatchEventCardVariant.compact,
                        title: l10n.dashboardHomeNearYouTitle,
                        format: CatchFormat.games,
                        when: l10n.dashboardHomeLaterThisWeek,
                        place: l10n.dashboardHomeYourPlans,
                      )
                  else
                    for (final event in data)
                      CatchEventCard(
                        key: ValueKey<String>(
                          'dashboard-home-near-you-${event.id}',
                        ),
                        title: event.title,
                        format: catchFormatForActivity(event.activityKind),
                        variant: CatchEventCardVariant.compact,
                        formatLabel: event.eventFormat.label,
                        when:
                            '${EventFormatters.shortWeekday(event.localStartTime)} '
                            '${EventFormatters.time(event.localStartTime)}',
                        flag: event.isFull ? l10n.dashboardHomeFull : null,
                        place: event.locationName,
                        price: dashboardEventPrice(l10n, event),
                        imageUrl: event.photoUrl,
                        status: event.isFull
                            ? CatchEventCardStatus.soldOut
                            : null,
                        onTap: () => onOpenEvent(event),
                      ),
                ],
              ),
            ),
          ],
        ),
        if (data != null && onExplore != null)
          CatchButton(
            key: DashboardHomeBody.actionKey('explore'),
            label: l10n.dashboardHomeSeeMoreOnExplore,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.sm,
            trailing: CatchIcon(CatchIcons.forward),
            onPressed: onExplore,
          ),
      ],
    );
  }
}

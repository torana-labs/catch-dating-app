import 'package:catch_host_app/organizer/organizer_state.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/parts/organizer_page_tile.dart';
import 'package:catch_payments/parts/host_organizer_bill_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The Organiser tab in board order: Your page, Last 30 days, Running the
/// organizer and You.
class OrganizerBody extends StatelessWidget {
  const OrganizerBody({super.key, required this.state, required this.onAction});

  final OrganizerState state;
  final ValueChanged<OrganizerAction> onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final billMinor = state.billMinor;
    final currency = state.billCurrencyCode;
    return CatchPageBody.screen(
      children: [
        CatchSection(
          title: l10n.hostOrganizerYourPageTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            OrganizerPageTile(
              live: state.pageLive,
              link: state.pageLink,
              onEdit: () => onAction(OrganizerAction.editPage),
              onView: () => onAction(OrganizerAction.viewPage),
              onShare: state.pageLink == null
                  ? null
                  : () => onAction(OrganizerAction.sharePage),
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostOrganizerLastThirtyDaysTitle,
          action: CatchSectionAction(
            label: l10n.hostOrganizerAllInsights,
            onPressed: () => onAction(OrganizerAction.insights),
          ),
          dividers: CatchSectionPlacement.none,
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-audience'),
              title: l10n.hostsHostOrganizerCrmTitle,
              subtitle: l10n.hostsHostAnalyticsLabelAllTime,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () => onAction(OrganizerAction.audience),
            ),
            if (state.statsPending)
              const CatchSkeleton.content(child: _OrganizerStatGrid.loading())
            else
              _OrganizerStatGrid(stats: state.stats),
          ],
        ),
        CatchSection(
          title: l10n.hostOrganizerRunningTitle(name: state.organizer.name),
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-payments'),
              title: l10n.hostOrganizerRowPayments,
              subtitle: l10n.hostOrganizerRowPaymentsNote,
              end: CatchRowEnd.value(
                billMinor == null || currency == null
                    ? null
                    : hostOrganizerMoney(
                        locale,
                        currency,
                      ).format(currencyMajorUnits(billMinor, currency)),
              ),
              density: CatchIndexRowSize.regular,
              onTap: () => onAction(OrganizerAction.payments),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-team'),
              title: l10n.hostOrganizerRowTeam,
              subtitle: l10n.hostOrganizerRowTeamNote,
              end: CatchRowEnd.value(
                l10n.hostOrganizerRowTeamCount(count: state.teamCount),
              ),
              density: CatchIndexRowSize.regular,
              onTap: () => onAction(OrganizerAction.team),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-memberships'),
              title: l10n.hostOrganizerRowMemberships,
              subtitle: l10n.hostOrganizerRowMembershipsNote,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () => onAction(OrganizerAction.memberships),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-defaults'),
              title: l10n.hostOrganizerRowDefaults,
              subtitle: l10n.hostOrganizerRowDefaultsNote,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () => onAction(OrganizerAction.eventDefaults),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-live-guide'),
              title: l10n.hostsHostOrganizerEditTabLabelLiveEventGuide,
              subtitle: l10n
                  .hostsOrganizerEventSuccessDefaultsStepSubtitleNewEventsStartWithAReadyToRunPlanForThisActivity,
              end: CatchRowEnd.value(
                state.organizer.hostDefaults
                        .eventSuccessForActivity(
                          state.organizer.hostDefaults.primaryActivityKind,
                        )
                        .enabled
                    ? l10n.hostsHostOrganizerEditTabValueOn
                    : l10n.hostsHostOrganizerEditTabValueOff,
              ),
              density: CatchIndexRowSize.regular,
              onTap: () => onAction(OrganizerAction.liveGuide),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-journey'),
              title: l10n.hostJourneyTitle,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () => onAction(OrganizerAction.journey),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-tracking'),
              title: l10n.hostsTrackingSettingsTitle,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () => onAction(OrganizerAction.tracking),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-rehearse'),
              title: l10n.hostOrganizerRowRehearse,
              subtitle: l10n.hostOrganizerRowRehearseNote,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () => onAction(OrganizerAction.rehearse),
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostOrganizerYouTitle,
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-settings'),
              title: l10n.hostOrganizerRowSettings,
              subtitle: l10n.hostOrganizerRowSettingsNote,
              end: CatchRowEnd.value(state.accountName),
              density: CatchIndexRowSize.regular,
              onTap: () => onAction(OrganizerAction.settings),
            ),
            CatchIndexRow(
              key: const ValueKey<String>('organizer-row-start-another'),
              title: l10n.hostOrganizerSwitcherStartAnother,
              subtitle: l10n.hostOrganizerRowStartAnotherNote,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: () => onAction(OrganizerAction.startAnother),
            ),
            if (state.helpAvailable)
              CatchIndexRow(
                key: const ValueKey<String>('organizer-row-help'),
                title: l10n.hostOrganizerRowHelp,
                subtitle: l10n.hostOrganizerRowHelpNote,
                density: CatchIndexRowSize.regular,
                end: const CatchRowEnd.opens(),
                onTap: () => onAction(OrganizerAction.help),
              ),
          ],
        ),
      ],
    );
  }
}

/// The stats two to a row in equal widths.
class _OrganizerStatGrid extends StatelessWidget {
  const _OrganizerStatGrid({required this.stats});

  const _OrganizerStatGrid.loading()
    : stats = const [
        OrganizerStat(kind: OrganizerStatKind.bookings, value: 0),
        OrganizerStat(kind: OrganizerStatKind.ticketSales, value: 0),
        OrganizerStat(kind: OrganizerStatKind.followers, value: 0),
        OrganizerStat(kind: OrganizerStatKind.pageVisits, value: 0),
      ];

  final List<OrganizerStat> stats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      children: [
        for (var start = 0; start < stats.length; start += 2)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              for (final stat in stats.skip(start).take(2))
                HostAnalyticsMetricTile(
                  label: switch (stat.kind) {
                    OrganizerStatKind.bookings =>
                      l10n.hostOrganizerStatBookings,
                    OrganizerStatKind.ticketSales =>
                      l10n.hostOrganizerStatTicketSales,
                    OrganizerStatKind.followers =>
                      l10n.hostOrganizerStatFollowers,
                    OrganizerStatKind.pageVisits =>
                      l10n.hostOrganizerStatPageVisits,
                  },
                  value: stat.value,
                  previousValue: stat.previousValue,
                  currencyCode: stat.currencyCode,
                ),
              if (stats.length - start == 1) const CatchStack(children: []),
            ],
          ),
      ],
    );
  }
}

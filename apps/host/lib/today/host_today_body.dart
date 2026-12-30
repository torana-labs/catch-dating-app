import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/parts/host_event_poster.dart';
import 'package:catch_events/parts/host_event_week_row.dart';
import 'package:catch_host_app/organizer/sales_state.dart';
import 'package:catch_host_app/programs/staff/widgets/staff_invites_section.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_host_app/today/host_today_setup_section.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_insights/parts/host_applications_row.dart';
import 'package:catch_insights/parts/host_attention_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Today in board order: tonight's poster and its actions, Needs you, what a
/// new host has left to set up, This week and Last 30 days in one column; on
/// expanded windows a feed with the poster, actions and week on the left and
/// Needs you, the setup and the stats on the right. Program staff invites
/// waiting for this person lead Needs you.
///
/// Needs you is one list: the refunds the owner makes by hand, what the
/// host's own agents ask them to approve, the
/// attention items, then the coming events
/// whose join requests or waitlist no item covers yet. A join request or
/// waitlist row with someone waiting opens the requests queue there. Two or
/// more applications are one row that opens the list of them.
class HostTodayBody extends StatelessWidget {
  const HostTodayBody({
    super.key,
    required this.state,
    required this.now,
    required this.onOpenEvent,
    required this.onOpenAttention,
    required this.onOpenRequests,
    required this.onOpenRefunds,
    required this.onOpenAgentApprovals,
    required this.onOpenApplications,
    required this.onAction,
    required this.onViewEvents,
    required this.onOpenInsights,
    required this.onRetry,
    this.onAddName,
    this.invites = const [],
    this.onJoinInvite,
    this.setupSteps = const <HostTodaySetupStep>[],
    this.onSetupStep,
    this.onHideSetup,
  });

  final HostTodayState state;

  /// The clock the poster reads live, tonight or a later day from.
  final DateTime now;
  final ValueChanged<Event> onOpenEvent;
  final ValueChanged<HostAttentionItem> onOpenAttention;

  /// Opens the requests queue on the first person waiting there.
  final ValueChanged<HostTodayRequestFocus> onOpenRequests;

  /// Opens Sales, where the refunds are marked done.
  final VoidCallback onOpenRefunds;

  /// Opens Connected agents, where the requests are read and answered.
  final VoidCallback onOpenAgentApprovals;

  /// Opens everyone waiting on an application.
  final VoidCallback onOpenApplications;
  final ValueChanged<HostTodayAction> onAction;
  final VoidCallback onViewEvents;
  final VoidCallback onOpenInsights;

  /// Starts the attention reads again after they failed.
  final VoidCallback onRetry;

  /// Set while the account has no host profile: Needs you then leads with a
  /// row asking for the name the team sees, which this opens.
  final VoidCallback? onAddName;

  /// Program staff invites waiting for the signed-in person.
  final List<ProgramStaffInvite> invites;
  final ValueChanged<ProgramStaffInvite>? onJoinInvite;

  /// What is left to set up. Shown with both callbacks set, and never while
  /// an event is live.
  final List<HostTodaySetupStep> setupSteps;
  final ValueChanged<HostTodaySetupStep>? onSetupStep;
  final VoidCallback? onHideSetup;

  /// "₹1,800 to send back. The first has waited 4 days."
  String _refundsLine(BuildContext context, HostTodayRefunds refunds) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final amount = [
      for (final MapEntry(key: currency, value: minor)
          in refunds.amounts.entries)
        hostSalesMoney(locale, currency, minor),
    ].join(' + ');
    final waited = now.difference(refunds.dueSince).inDays;
    final days = waited < 0 ? 0 : waited;
    return refunds.count == 1
        ? l10n.hostTodayRefundBody(amount: amount, days: days)
        : l10n.hostTodayRefundsBody(amount: amount, days: days);
  }

  @override
  Widget build(BuildContext context) {
    if (state.status == HostTodayStatus.loading) {
      return const CatchPageBody(child: _HostTodayLoading());
    }
    final l10n = context.l10n;
    final tonight = state.tonight;
    final poster = tonight == null
        ? null
        : HostEventPoster(
            event: tonight.event,
            now: now,
            newFaces: tonight.newFaces,
            onTap: () => onOpenEvent(tonight.event),
          );
    final actions = CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      equal: true,
      children: [
        for (final (index, action) in state.actions.indexed)
          CatchButton(
            label: switch (action) {
              HostTodayAction.openDoor => l10n.hostTodayOpenDoor,
              HostTodayAction.messageGuests => l10n.hostTodayMessageGuests,
              HostTodayAction.liveConsole => l10n.hostTodayLiveConsole,
              HostTodayAction.newEvent => l10n.hostTodayNewEvent,
            },
            leading: CatchIcon(switch (action) {
              HostTodayAction.openDoor => CatchIcons.scanQr,
              HostTodayAction.messageGuests => CatchIcons.chat,
              HostTodayAction.liveConsole => CatchIcons.live,
              HostTodayAction.newEvent => CatchIcons.add,
            }, size: CatchIconSize.md),
            variant: index == 0
                ? CatchButtonVariant.primary
                : CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => onAction(action),
          ),
      ],
    );
    final needsYou = state.needsYou;
    final applications = needsYou.applications;
    final needsYouRows = [
      if (onAddName case final addName?)
        CatchIndexRow(
          key: const ValueKey<String>('host-today-add-name'),
          title: l10n.hostTodayAddNameTitle,
          subtitle: l10n.hostTodayAddNameBody,
          onTap: addName,
          marker: CatchIndexRowTone.info,
          end: const CatchRowEnd.opens(),
          density: CatchIndexRowSize.roomy,
        ),
      if (needsYou.refunds case final refunds?)
        CatchIndexRow(
          key: const ValueKey<String>('host-today-refunds'),
          title: l10n.hostTodayRefundsTitle(count: refunds.count),
          subtitle: _refundsLine(context, refunds),
          onTap: onOpenRefunds,
          marker: CatchIndexRowTone.warning,
          end: const CatchRowEnd.opens(),
          density: CatchIndexRowSize.roomy,
        ),
      if (needsYou.agentApprovals case final approvals?)
        CatchIndexRow(
          key: const ValueKey<String>('host-today-agent-approvals'),
          title: l10n.hostTodayAgentApprovalsTitle,
          subtitle: approvals.count == 1
              ? approvals.headline
              : l10n.hostTodayAgentApprovalsMore(
                  headline: approvals.headline,
                  count: approvals.count - 1,
                ),
          onTap: onOpenAgentApprovals,
          marker: CatchIndexRowTone.info,
          end: const CatchRowEnd.opens(),
          density: CatchIndexRowSize.roomy,
        ),
      for (final item in needsYou.items)
        if (applications.length < 2 || !applications.contains(item))
          HostAttentionRow(
            key: ValueKey<String>('host-today-attention-${item.id}'),
            item: item,
            onOpen: switch (needsYou.requestFocusOf(item)) {
              final focus? => () => onOpenRequests(focus),
              null => () => onOpenAttention(item),
            },
          )
        else if (item == applications.first)
          HostApplicationsRow(
            key: const ValueKey<String>('host-today-applications'),
            items: applications,
            onOpen: onOpenApplications,
          ),
      // Waiting people no item covers, in the attention row's shape and
      // copy.
      for (final group in needsYou.requestGroups)
        CatchIndexRow(
          key: ValueKey<String>(
            'host-today-requests-${group.focus.eventId}-'
            '${group.focus.kind.name}',
          ),
          title: group.focus.kind == HostRequestKind.request
              ? l10n.hostTodayAttentionJoinTitle
              : l10n.hostsHostHomeScreenStateTitleReviewWaitlist,
          subtitle: group.focus.kind == HostRequestKind.request
              ? l10n.hostTodayAttentionJoinBody(
                  count: group.count,
                  eventName: group.eventName,
                )
              : l10n.hostTodayAttentionWaitlistBody(
                  count: group.count,
                  eventName: group.eventName,
                ),
          onTap: () => onOpenRequests(group.focus),
          marker: CatchIndexRowTone.info,
          end: const CatchRowEnd.opens(),
          density: CatchIndexRowSize.roomy,
        ),
      if (!needsYou.requestsComplete)
        CatchNotice.inline(
          key: const ValueKey<String>('host-today-requests-partial'),
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.info,
          body: l10n.hostRequestsPartial,
        ),
    ];
    final needsYouTitle = l10n.hostTodayNeedsYouTitle;
    // What is known shows at once; with nothing known yet the section says
    // which it is, still checking or could not be read, never all clear.
    final needsYouSection = switch (needsYou) {
      HostTodayNeedsYou(failed: true) when needsYouRows.isEmpty =>
        CatchSection.failed(
          title: needsYouTitle,
          message: l10n.loadFailedWhatNeedsYou,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: onRetry,
        ),
      HostTodayNeedsYou(checking: true) when needsYouRows.isEmpty =>
        CatchSection.loading(title: needsYouTitle),
      _ => CatchSection(
        title: needsYouTitle,
        note: needsYou.checking
            ? l10n.hostTodayNeedsYouChecking
            : needsYou.failed
            ? l10n.hostTodayNeedsYouFailed
            : needsYou.dueBeforeDoors > 0
            ? l10n.hostTodayNeedsYouBeforeDoors(count: needsYou.dueBeforeDoors)
            : null,
        action: needsYou.failed
            ? CatchSectionAction(
                label: l10n.hostTodayNeedsYouRetry,
                onPressed: onRetry,
              )
            : null,
        whenEmpty: CatchEmptyReason.allClear(
          title: l10n.emptyTodayNeedsYouTitle,
        ),
        children: needsYouRows,
      ),
    };
    final setupSection = switch ((
      CatchFilled.of(setupSteps),
      onSetupStep,
      onHideSetup,
    )) {
      (final steps?, final open?, final hide?)
          when !(tonight?.isLive ?? false) =>
        HostTodaySetupSection(steps: steps, onOpen: open, onHide: hide),
      _ => null,
    };
    final weekSection = CatchSection(
      title: l10n.hostTodayThisWeekTitle,
      action: CatchSectionAction.opens(
        label: l10n.hostTodayAllEvents,
        onPressed: onViewEvents,
      ),
      whenEmpty: CatchEmptyReason.fillsItself(
        title: l10n.emptyTodayThisWeekTitle,
      ),
      children: [
        for (final event in state.thisWeek)
          HostEventWeekRow(
            key: ValueKey<String>('host-today-week-${event.id}'),
            event: event,
            onTap: () => onOpenEvent(event),
          ),
      ],
    );
    final statsTitle = l10n.hostTodayLastThirtyDaysTitle;
    // With nothing to count yet the section is left out.
    final statsSection = state.statsFailed
        ? CatchSection.failed(
            title: statsTitle,
            message: l10n.loadFailedYourNumbers,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          )
        : !state.statsPending && state.lastThirtyDays.isEmpty
        ? null
        : CatchSection(
            title: statsTitle,
            action: CatchSectionAction.opens(
              label: l10n.hostTodayInsights,
              onPressed: onOpenInsights,
            ),
            dividers: CatchSectionPlacement.none,
            children: [
              if (state.statsPending)
                const CatchSkeleton.content(
                  child: _HostTodayStatRow.placeholder(),
                )
              else
                _HostTodayStatRow(
                  stats: hostTodayVisibleStats(
                    state.lastThirtyDays,
                    wide:
                        CatchRootScope.sizeClassOf(context) ==
                        CatchWindowSize.expanded,
                  ),
                ),
            ],
          );

    final invitesSection = invites.isEmpty
        ? null
        : StaffInvitesSection(
            invites: invites,
            onJoin: (invite) => onJoinInvite?.call(invite),
          );

    if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded) {
      return CatchPageBody(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.feed,
          children: [
            CatchStack(
              gap: CatchStackGap.g28,
              children: [?poster, actions, weekSection],
            ),
            CatchStack(
              gap: CatchStackGap.g28,
              children: [
                ?invitesSection,
                needsYouSection,
                ?setupSection,
                ?statsSection,
              ],
            ),
          ],
        ),
      );
    }
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          ?poster,
          actions,
          ?invitesSection,
          needsYouSection,
          ?setupSection,
          weekSection,
          ?statsSection,
        ],
      ),
    );
  }
}

/// The Last 30 days figures for the width. The sidebar layout has room for
/// all four, two to a row; a phone keeps two, bookings and who came back
/// first, falling back to the others when a figure is missing.
@visibleForTesting
List<HostTodayStat> hostTodayVisibleStats(
  List<HostTodayStat> stats, {
  required bool wide,
}) {
  if (wide) return stats;
  const order = [
    HostTodayStatKind.bookings,
    HostTodayStatKind.cameBack,
    HostTodayStatKind.ticketSales,
    HostTodayStatKind.followers,
  ];
  return [
    for (final kind in order) ...stats.where((stat) => stat.kind == kind),
  ].take(2).toList();
}

/// The stats two to a row, in equal widths; four stats make two rows.
class _HostTodayStatRow extends StatelessWidget {
  const _HostTodayStatRow({required this.stats});

  /// Two stats in the shape of the real row, for the skeleton.
  const _HostTodayStatRow.placeholder()
    : stats = const [
        HostTodayStat(kind: HostTodayStatKind.bookings, value: 0),
        HostTodayStat(kind: HostTodayStatKind.ticketSales, value: 0),
      ];

  final List<HostTodayStat> stats;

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
                    HostTodayStatKind.bookings => l10n.hostTodayStatBookings,
                    HostTodayStatKind.ticketSales =>
                      l10n.hostTodayStatTicketSales,
                    HostTodayStatKind.cameBack => l10n.hostInsightsCameBack,
                    HostTodayStatKind.followers =>
                      l10n.hostOrganizerStatFollowers,
                  },
                  value: stat.value,
                  previousValue: stat.previousValue,
                  currencyCode: stat.currencyCode,
                  figure: stat.figure,
                ),
            ],
          ),
      ],
    );
  }
}

/// The loading shape: the poster, then the Needs you and This week rows,
/// drawn from the real components.
class _HostTodayLoading extends StatelessWidget {
  const _HostTodayLoading();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = CatchIndexRow(
      title: l10n.hostTodayNeedsYouTitle,
      subtitle: l10n.emptyTodayNeedsYouTitle,
      onTap: null,
      end: const CatchRowEnd.none(),
      density: CatchIndexRowSize.roomy,
    );
    return CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          CatchEventCard(
            title: l10n.hostTodayNeedsYouTitle,
            format: CatchFormat.games,
            when: l10n.hostTodayWhenLive,
            place: l10n.hostTodayThisWeekTitle,
            counts: [
              CatchMetricValue(value: '0', label: l10n.hostTodayCountBooked),
              CatchMetricValue(value: '0', label: l10n.hostTodayCountWaitlist),
            ],
          ),
          CatchSection(
            title: l10n.hostTodayNeedsYouTitle,
            children: [row, row],
          ),
          CatchSection(
            title: l10n.hostTodayThisWeekTitle,
            children: [row, row],
          ),
        ],
      ),
    );
  }
}

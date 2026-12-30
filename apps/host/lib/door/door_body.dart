import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/events/roster/host_roster_label_rail.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The door in board order: how many are in, the meter and who is still to
/// come, the search beside the scan button, the filters with their counts
/// and the guests. On a window wide enough for the operations layout the
/// guests take the main pane and the scanner tile, the last arrival, the
/// counts and who else is on the door take the side.
///
/// Event staff see only what their [access] allows: no check-in or scanner
/// without check-in, no let-in or offer, and a line saying who they are at
/// the door and until when.
class DoorBody extends StatelessWidget {
  const DoorBody({
    super.key,
    required this.state,
    required this.onFilter,
    required this.onSearch,
    required this.onGuestAction,
    required this.onScan,
    required this.onRetrySync,
    required this.onDiscardRefused,
    this.onLabel,
    this.onRetryReads,
    this.onGuestPayment,
    this.claims,
    this.format,
    this.access = const DoorAccess(),
  });

  final DoorState state;
  final ValueChanged<DoorFilter> onFilter;
  final ValueChanged<String> onSearch;

  /// Narrows the list to one label; null hides the labels' filter.
  final ValueChanged<HostRosterInsightFilter>? onLabel;
  final ValueChanged<HostDoorGuest> onGuestAction;
  final VoidCallback onScan;

  /// Opens recording a payment from a guest who is coming or in; null when
  /// this phone may not record one.
  final ValueChanged<HostDoorGuest>? onGuestPayment;

  /// Sends the attendance changes this phone holds again.
  final VoidCallback onRetrySync;

  /// Drops the changes the server refused.
  final VoidCallback onDiscardRefused;

  /// Reads the guests again after some of them did not load.
  final VoidCallback? onRetryReads;

  /// Web guests asking to be matched to a name on the list, to approve or
  /// reject; null when nobody is waiting.
  final Widget? claims;

  /// The event's format, for the "New" badges.
  final CatchFormat? format;

  /// What this phone may do at the door.
  final DoorAccess access;

  /// Whether tapping [guest] records a payment: they have a place tonight.
  bool _mayPay(HostDoorGuest guest) =>
      onGuestPayment != null &&
      (guest.status == HostDoorGuestStatus.arriving ||
          guest.status == HostDoorGuestStatus.checkedIn);

  /// Whether this phone may take [guest]'s one action.
  bool _mayAct(HostDoorGuest guest) => switch (guest.status) {
    HostDoorGuestStatus.arriving ||
    HostDoorGuestStatus.checkedIn => access.checkIn,
    HostDoorGuestStatus.asked || HostDoorGuestStatus.waitlist => access.manage,
  };

  /// Whether the body for [status] is the two live panes, which scroll
  /// themselves: loaded content on an expanded window. Otherwise the screen
  /// scrolls the body as one page.
  static bool panesFor(BuildContext context, DoorStatus status) =>
      status == DoorStatus.content &&
      CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;

  @override
  Widget build(BuildContext context) {
    if (state.status == DoorStatus.loading) {
      return const CatchPageBody.screen(child: _DoorLoading());
    }
    final l10n = context.l10n;
    final headline = CatchText(
      l10n.doorHeadline(checkedIn: state.checkedIn, expected: state.expected),
      variant: CatchTextVariant.displayTitle,
      numeric: true,
    );
    final meter = CatchMeter(
      value: state.checkedIn,
      max: state.expected == 0 ? 1 : state.expected,
      label: l10n.doorMeterLabel,
    );
    final requests = state.requests;
    // The sentence counts who asked and who waits, so it needs both.
    final sentence = requests.hasData
        ? CatchText(
            l10n.doorSummary(
              toCome: state.countOf(DoorFilter.arriving),
              asked: state.countOf(DoorFilter.asked),
              waiting: state.countOf(DoorFilter.waitlist),
            ),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          )
        : null;
    final team = state.team.isEmpty
        ? null
        : CatchText(
            l10n.doorTeamWithYou(names: state.team.join(', ')),
            key: const ValueKey<String>('door-team'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
    final event = state.event;
    final accessLine = switch (access.role) {
      null => null,
      final role => CatchNotice.inline(
        key: const ValueKey<String>('door-access'),
        tone: CatchNoticeTone.neutral,
        title: role == DoorRole.manager
            ? l10n.hostsEventOperatorRoleManager
            : l10n.hostsEventOperatorRoleStaff,
        body: [
          if (role == DoorRole.staff) l10n.hostsEventOperatorAccessSubtitle,
          [
            if (event != null) AppTimeFormatters.dateTime(event.startTime),
            if (access.until case final until?)
              l10n.hostsEventOperatorExpires(
                date: AppTimeFormatters.dateTime(until),
              ),
          ].join(' · '),
        ].where((line) => line.isNotEmpty).join('\n'),
      ),
    };
    final search = CatchSearchField(
      key: const ValueKey<String>('door-search'),
      copy: catchSearchFieldCopy(l10n),
      value: state.query,
      placeholder: l10n.doorSearchPlaceholder(count: state.guests.length),
      contractExemption:
          'Client-side filter over the loaded door rows; never persisted.',
      onChanged: onSearch,
    );
    String listName(DoorFilter filter) => switch (filter) {
      DoorFilter.arriving => l10n.doorFilterArriving,
      DoorFilter.checkedIn => l10n.doorFilterIn,
      DoorFilter.waitlist => l10n.doorFilterWaitlist,
      DoorFilter.asked => l10n.doorFilterAsked,
    };
    final filters = CatchPageTabBar<DoorFilter>.segmented(
      selected: state.filter,
      onChanged: onFilter,
      label: l10n.doorFiltersLabel,
      options: [
        for (final filter in DoorFilter.values)
          CatchOption(
            value: filter,
            label: listName(filter),
            count: switch (filter) {
              DoorFilter.waitlist ||
              DoorFilter.asked when !requests.hasData => null,
              _ => state.countOf(filter),
            },
          ),
      ],
    );
    final onLabel = this.onLabel;
    // A search looks past the label, so the labels step aside for it.
    final labels = onLabel == null || state.query.trim().isNotEmpty
        ? null
        : HostRosterLabelRail(
            insights: state.listed.map((guest) => guest.insight),
            filters: hostDoorLabelFilters,
            selected: state.label,
            onSelected: onLabel,
          );
    final refused = state.needsReview == 0
        ? null
        : CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchNotice.inline(
                tone: CatchNoticeTone.warning,
                title: l10n.doorRefusedTitle(count: state.needsReview),
                body: l10n.doorRefusedBody,
              ),
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                children: [
                  CatchButton(
                    label: l10n.doorRefusedRetry,
                    onPressed: onRetrySync,
                    variant: CatchButtonVariant.secondary,
                    size: CatchButtonSize.md,
                  ),
                  CatchButton(
                    label: l10n.doorRefusedDiscard,
                    onPressed: onDiscardRefused,
                    variant: CatchButtonVariant.quiet,
                    size: CatchButtonSize.md,
                  ),
                ],
              ),
            ],
          );
    // Said once, and only where guests pay: the row does not show that it
    // opens anything.
    final paymentHint = event == null || event.isFree || onGuestPayment == null
        ? null
        : CatchText(
            l10n.doorPaymentHint,
            key: const ValueKey<String>('door-payment-hint'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
    final requestsShown = state.filtersRequests
        ? requests
        : const CatchAsyncState<void>.data(null);
    final shown = CatchFilled.of(state.shown);
    final query = state.query.trim();
    final elsewhere = state.foundUnder;
    final CatchEmptyReason? reason;
    if (shown != null || !requestsShown.hasData) {
      reason = null;
    } else if (elsewhere != null) {
      reason = CatchEmptyReason.noMatch(
        title: l10n.emptyDoorSearchElsewhereTitle(
          search: query,
          list: listName(elsewhere),
        ),
        clear: CatchEmptyAction(
          label: l10n.emptyDoorSearchElsewhereAction(list: listName(elsewhere)),
          onPressed: () => onFilter(elsewhere),
        ),
      );
    } else if (query.isNotEmpty) {
      reason = CatchEmptyReason.noMatch(
        title: l10n.emptyPeopleSearchWithNoMatchTitle(search: query),
        clear: CatchEmptyAction(
          label: l10n.emptyChatsSearchWithNoMatchAction,
          onPressed: () => onSearch(''),
        ),
      );
    } else if (onLabel != null && state.label != HostRosterInsightFilter.all) {
      reason = CatchEmptyReason.noMatch(
        title: l10n.hostsOperationalRosterInsightsFilterEmptyTitle,
        clear: CatchEmptyAction(
          label: l10n.emptyEventGuestsLabelWithNoMatchAction,
          onPressed: () => onLabel(HostRosterInsightFilter.all),
        ),
      );
    } else {
      reason = switch (state.filter) {
        DoorFilter.arriving || DoorFilter.checkedIn when state.expected == 0 =>
          CatchEmptyReason.fillsItself(
            title: l10n.emptyEventGuestsTitle,
            message: l10n.emptyDoorBody,
          ),
        DoorFilter.arriving => CatchEmptyReason.allClear(
          title: l10n.emptyDoorArrivingTitle,
        ),
        DoorFilter.checkedIn => CatchEmptyReason.fillsItself(
          title: l10n.emptyDoorInTitle,
        ),
        DoorFilter.waitlist => CatchEmptyReason.fillsItself(
          title: l10n.emptyEventGuestsWaitlistTitle,
        ),
        DoorFilter.asked => CatchEmptyReason.fillsItself(
          title: l10n.emptyEventGuestsAskedTitle,
        ),
      };
    }
    final nobody = reason == null
        ? null
        : CatchEmptyState.because(
            reason,
            icon: reason is CatchEmptyNoMatch
                ? CatchIcons.search
                : CatchIcons.people,
          );
    // The list under the filters: its outline or failure while the requests
    // behind it are out, then the guests.
    final guests = [
      if (requestsShown.hasError)
        CatchSection.failed(
          key: const ValueKey<String>('door-requests-error'),
          message: state.filter == DoorFilter.waitlist
              ? l10n.loadFailedWhoIsWaiting
              : l10n.loadFailedRequests,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: onRetryReads,
        )
      else if (!requestsShown.hasData && shown == null)
        const CatchSection.loading(rows: 3),
      if (shown != null)
        CatchSection(
          children: [
            for (final guest in shown)
              HostDoorGuestRow(
                key: ValueKey<String>('door-guest-${guest.attendeeId}'),
                guest: guest,
                format: format,
                onAction: _mayAct(guest) ? () => onGuestAction(guest) : null,
                onTap: _mayPay(guest) ? () => onGuestPayment!(guest) : null,
              ),
          ],
        ),
    ];

    if (!panesFor(context, state.status)) {
      return CatchPageBody.screen(
        body: nobody,
        children: [
          CatchStack(
            gap: CatchStackGap.g20,
            children: [
              CatchStack(
                gap: CatchStackGap.g8,
                children: [headline, meter, ?sentence, ?team],
              ),
              ?accessLine,
              if (access.checkIn)
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  align: CatchStackAlign.center,
                  children: [
                    Expanded(child: search),
                    CatchIconAction.icon(
                      key: const ValueKey<String>('door-scan'),
                      icon: CatchIcons.scanQr,
                      tooltip: l10n.doorScanTicket,
                      onPressed: onScan,
                    ),
                  ],
                )
              else
                search,
              ?refused,
              ?claims,
              filters,
              if (labels?.hasLabels ?? false) ?labels,
              ?paymentHint,
              ...guests,
            ],
          ),
        ],
      );
    }
    final latest = state.guests
        .where(
          (guest) =>
              guest.status == HostDoorGuestStatus.checkedIn &&
              guest.checkedInAt != null,
        )
        .firstOrNull;
    return CatchPageBody.screen(
      child: CatchPaneLayout(
        pattern: CatchPaneLayoutMode.operations,
        children: [
          CatchPane(
            child: CatchPageBody.screen(
              gutter: false,
              body: nobody,
              children: [
                CatchStack(
                  gap: CatchStackGap.g16,
                  children: [
                    CatchStack(
                      gap: CatchStackGap.g4,
                      children: [headline, ?sentence],
                    ),
                    meter,
                    ?accessLine,
                    search,
                    ?refused,
                    ?claims,
                    filters,
                    if (labels?.hasLabels ?? false) ?labels,
                    ?paymentHint,
                    ...guests,
                  ],
                ),
              ],
            ),
          ),
          CatchPane(
            child: CatchPageBody.screen(
              gutter: false,
              child: CatchStack(
                gap: CatchStackGap.g16,
                children: [
                  if (access.checkIn)
                    CatchSurface(
                      key: const ValueKey<String>('door-scan'),
                      onPress: onScan,
                      semanticLabel: l10n.doorScanTicket,
                      child: CatchStack(
                        gap: CatchStackGap.g8,
                        align: CatchStackAlign.center,
                        children: [
                          CatchIcon(CatchIcons.scanQr, size: CatchIconSize.lg),
                          CatchText(
                            l10n.doorScannerTileTitle,
                            variant: CatchTextVariant.titleRow,
                            align: TextAlign.center,
                          ),
                          CatchText(
                            l10n.doorScannerTileBody,
                            variant: CatchTextVariant.bodySmall,
                            tone: CatchTextTone.secondary,
                            align: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  if (latest != null)
                    CatchNotice.inline(
                      tone: CatchNoticeTone.success,
                      icon: CatchIcons.checkIn,
                      title: l10n.doorLatestTitle(name: latest.name),
                      body: hostDoorGuestMeta(context, latest),
                    ),
                  CatchStack(
                    direction: CatchStackDirection.row,
                    equal: true,
                    children: [
                      CatchMetricTile.stat(
                        label: l10n.doorStatToCome,
                        value: '${state.countOf(DoorFilter.arriving)}',
                      ),
                      CatchMetricTile.stat(
                        label: l10n.doorStatAsked,
                        value: requests.hasData
                            ? '${state.countOf(DoorFilter.asked)}'
                            : '—',
                      ),
                      CatchMetricTile.stat(
                        label: l10n.doorStatWaiting,
                        value: requests.hasData
                            ? '${state.countOf(DoorFilter.waitlist)}'
                            : '—',
                      ),
                    ],
                  ),
                  ?team,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The loading shape: the headline, the filters and rows, drawn from the
/// real components.
class _DoorLoading extends StatelessWidget {
  const _DoorLoading();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = HostDoorGuestRow(
      guest: HostDoorGuest(
        attendeeId: '',
        name: l10n.doorFilterArriving,
        status: HostDoorGuestStatus.arriving,
      ),
      onAction: () {},
    );
    return CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.g20,
        children: [
          CatchText(
            l10n.doorHeadline(checkedIn: 0, expected: 0),
            variant: CatchTextVariant.displayTitle,
          ),
          CatchMeter(value: 0, label: l10n.doorMeterLabel),
          CatchSection(children: [row, row, row]),
        ],
      ),
    );
  }
}

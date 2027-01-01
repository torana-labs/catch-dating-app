import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_host_app/door/door_failure_banner.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/events/roster/host_roster_label_rail.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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
    this.onOpenGuest,
    this.onHideDone,
    this.failure,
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

  /// Opens a guest who is coming or in: a payment, and Undo for who is in.
  /// Null when this phone may do neither.
  final ValueChanged<HostDoorGuest>? onOpenGuest;

  /// Takes the rows that are done out of the list.
  final VoidCallback? onHideDone;

  /// What last did not go through. It stands over the guest it is about, or
  /// over the list, until the next thing the host does.
  final DoorFailure? failure;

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

  /// Whether [guest] opens: they have a place at the event.
  bool _mayOpen(HostDoorGuest guest) =>
      onOpenGuest != null &&
      (guest.status == HostDoorGuestStatus.arriving ||
          guest.status == HostDoorGuestStatus.checkedIn);

  /// Whether this phone may take [guest]'s one action.
  bool _mayAct(HostDoorGuest guest) => switch (guest.status) {
    HostDoorGuestStatus.arriving ||
    HostDoorGuestStatus.checkedIn => access.checkIn,
    HostDoorGuestStatus.asked || HostDoorGuestStatus.waitlist => access.manage,
  };

  /// Whether the body for [status] is the two live panes, which scroll
  /// themselves: the door, or its outlines while it loads, on an expanded
  /// window. Otherwise the screen scrolls the body as one page.
  static bool panesFor(BuildContext context, DoorStatus status) =>
      status != DoorStatus.error &&
      CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;

  @override
  Widget build(BuildContext context) {
    if (state.status == DoorStatus.loading) {
      // The door itself with stand-in guests, so nothing moves when they come.
      return CatchSkeleton.content(
        child: DoorBody(
          state: DoorState.sample,
          onFilter: onFilter,
          onSearch: onSearch,
          onGuestAction: onGuestAction,
          onScan: onScan,
          onRetrySync: onRetrySync,
          onDiscardRefused: onDiscardRefused,
          access: access,
        ),
      );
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
    final team = state.team.isEmpty
        ? null
        : CatchText(
            l10n.doorTeamWithYou(names: state.team.join(', ')),
            key: const ValueKey<String>('door-team'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
    final event = state.event;
    final until = access.until;
    final accessLine = access.role != DoorRole.staff || until == null
        ? null
        : CatchText(
            access.checkIn
                ? l10n.doorStaffCheckInUntil(
                    time: AppTimeFormatters.dateTime(until),
                  )
                : l10n.doorStaffSeeUntil(
                    time: AppTimeFormatters.dateTime(until),
                  ),
            key: const ValueKey<String>('door-access'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
    final search = CatchSearchField(
      key: const ValueKey<String>('door-search'),
      copy: catchSearchFieldCopy(l10n),
      value: state.query,
      placeholder: l10n.doorSearchPlaceholder(count: state.guests.length),
      contractExemption:
          'Client-side filter over the loaded door rows; never persisted.',
      onChanged: onSearch,
    );
    final filters = CatchPageTabBar<DoorFilter>.segmented(
      selected: state.filter,
      onChanged: onFilter,
      label: l10n.doorFiltersLabel,
      options: [
        for (final filter in DoorFilter.values)
          CatchOption(
            value: filter,
            label: switch (filter) {
              DoorFilter.arriving => l10n.doorFilterArriving,
              DoorFilter.checkedIn => l10n.doorFilterIn,
              DoorFilter.waitlist => l10n.doorFilterWaitlist,
              DoorFilter.asked => l10n.doorFilterAsked,
            },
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
    final paymentHint = event == null || event.isFree || onOpenGuest == null
        ? null
        : CatchText(
            l10n.doorPaymentHint,
            key: const ValueKey<String>('door-payment-hint'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
    final failure = this.failure;
    final failedInList =
        failure != null &&
        state.shown.any((guest) => guest.attendeeId == failure.attendeeId);
    final failed = failure == null
        ? null
        : DoorFailureBanner(
            key: const ValueKey<String>('door-failure'),
            error: failure.error,
            // Away from their row, the message says who it is about.
            name: failedInList
                ? null
                : state.guests
                      .where((guest) => guest.attendeeId == failure.attendeeId)
                      .firstOrNull
                      ?.name,
          );
    final requestsShown = state.filtersRequests
        ? requests
        : const CatchAsyncState<void>.data(null);
    final guests = CatchSection(
      title: switch (state.filter) {
        DoorFilter.arriving => l10n.doorListArriving,
        DoorFilter.asked => l10n.doorListAsked,
        DoorFilter.waitlist => l10n.doorListWaitlist,
        DoorFilter.checkedIn => null,
      },
      action: state.done == 0 || onHideDone == null
          ? null
          : CatchSectionAction(
              label: l10n.doorHideDone(count: state.done),
              onPressed: onHideDone,
            ),
      empty: !requestsShown.hasData
          ? null
          : labels != null && state.label != HostRosterInsightFilter.all
          ? l10n.hostsOperationalRosterInsightsFilterEmptyTitle
          : state.query.trim().isNotEmpty
          ? l10n.hostStaffDoorNoMatch
          : switch (state.filter) {
              DoorFilter.arriving =>
                state.checkedIn > 0
                    ? l10n.doorEmptyArriving
                    : l10n.doorEmptyNoGuests,
              DoorFilter.checkedIn => l10n.doorEmpty,
              DoorFilter.waitlist => l10n.doorEmptyWaitlist,
              DoorFilter.asked => l10n.doorEmptyAsked,
            },
      children: [
        if (requestsShown.isLoading) const CatchLoadingIndicator(),
        if (requestsShown.error case final error?)
          CatchLocalizedErrorBanner(
            error,
            key: const ValueKey<String>('door-requests-error'),
            context: AppErrorContext.event,
            onRetry: onRetryReads,
          ),
        for (final guest in state.shown) ...[
          if (guest.attendeeId == failure?.attendeeId) ?failed,
          HostDoorGuestRow(
            key: ValueKey<String>('door-guest-${guest.attendeeId}'),
            guest: guest,
            format: format,
            onAction: _mayAct(guest) ? () => onGuestAction(guest) : null,
            onTap: _mayOpen(guest) ? () => onOpenGuest!(guest) : null,
          ),
        ],
      ],
    );

    // No zeros, search or tabs for a list with nobody on it.
    if (state.guests.isEmpty &&
        requests.hasData &&
        refused == null &&
        failed == null &&
        claims == null) {
      final nobody = CatchEmptyState(
        key: const ValueKey<String>('door-nobody'),
        icon: CatchIcons.people,
        title: l10n.doorNobodyBooked,
        message: access.manage ? l10n.doorNobodyBookedBody : null,
      );
      return team == null && accessLine == null
          ? nobody
          : CatchPageBody.sections([?team, ?accessLine, nobody]);
    }

    if (!panesFor(context, state.status)) {
      return CatchPageBody.screen(
        child: CatchStack(
          gap: CatchStackGap.g20,
          children: [
            CatchStack(
              gap: CatchStackGap.g8,
              children: [headline, meter, ?team, ?accessLine],
            ),
            // Scanning is the button at the bottom.
            search,
            if (!failedInList) ?failed,
            ?refused,
            ?claims,
            filters,
            if (labels?.hasLabels ?? false) ?labels,
            ?paymentHint,
            guests,
          ],
        ),
      );
    }
    final latest = state.latest;
    return CatchPageBody.screen(
      child: CatchPaneLayout(
        pattern: CatchPaneLayoutMode.operations,
        children: [
          CatchPane(
            child: CatchPageBody.screen(
              gutter: false,
              child: CatchStack(
                gap: CatchStackGap.g16,
                children: [
                  headline,
                  meter,
                  ?accessLine,
                  search,
                  if (!failedInList) ?failed,
                  ?refused,
                  ?claims,
                  filters,
                  if (labels?.hasLabels ?? false) ?labels,
                  ?paymentHint,
                  guests,
                ],
              ),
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

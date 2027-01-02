import 'package:catch_audience/parts/host_door_guest_row.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/events/roster/host_roster_label_choice.dart';
import 'package:catch_host_app/events/widgets/host_failure_banner.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final team = state.team.isEmpty
        ? null
        : CatchText(
            l10n.doorTeamWithYou(names: state.team.join(', ')),
            key: const ValueKey<String>('door-team'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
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
    // No zeros, search or tabs for a list with nobody on it.
    final nobody =
        state.status == DoorStatus.content &&
        state.guests.isEmpty &&
        state.requests.hasData &&
        state.needsReview == 0 &&
        failure == null &&
        claims == null;
    final about = <Widget>[?team, ?accessLine];
    // The side column shows by the width the page itself has.
    return CatchViewport.box(
      builder: (context, page) {
        final wide = CatchPageBody.hasAsideAt(page.width);
        return CatchDataBody<DoorState>(
          data: switch (state.status) {
            DoorStatus.loading => const CatchData.loading(),
            DoorStatus.error => catchDataFailed(
              context,
              state.error!,
              failed: l10n.doorErrorTitle,
              errorContext: AppErrorContext.event,
              onRetry: onRetryReads,
            ),
            DoorStatus.content when nobody => CatchData.empty(
              CatchEmptyState(
                key: const ValueKey<String>('door-nobody'),
                icon: CatchIcons.people,
                title: l10n.doorNobodyBooked,
                message: access.manage ? l10n.doorNobodyBookedBody : null,
              ),
            ),
            DoorStatus.content => CatchData.ready(state),
          },
          // The door itself with stand-in guests, so nothing moves when they come.
          sample: DoorState.sample,
          header: nobody && about.isNotEmpty
              ? CatchStack(children: about)
              : null,
          sectionsBuilder: (state) {
            final requests = state.requests;
            final event = state.event;
            final search = CatchSearchField(
              key: const ValueKey<String>('door-search'),
              value: state.query,
              placeholder: l10n.doorSearchPlaceholder(
                count: state.guests.length,
              ),
              onChanged: onSearch,
            );
            String nameOf(DoorFilter filter) => switch (filter) {
              DoorFilter.arriving => l10n.doorFilterArriving,
              DoorFilter.checkedIn => l10n.doorFilterIn,
              DoorFilter.waitlist => l10n.doorFilterWaitlist,
              DoorFilter.asked => l10n.doorFilterAsked,
            };
            final filters = CatchMetricPicker<DoorFilter>(
              selected: state.filter,
              onChanged: onFilter,
              label: l10n.doorFiltersLabel,
              options: [
                for (final filter in DoorFilter.values)
                  CatchOption(
                    value: filter,
                    label: nameOf(filter),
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
                : hostRosterLabelChoice(
                    context,
                    insights: state.listed.map((guest) => guest.insight),
                    filters: hostDoorLabelFilters,
                    selected: state.label,
                    onSelected: onLabel,
                  );
            final refused = state.needsReview == 0
                ? null
                : CatchNotice.inline(
                    tone: CatchNoticeTone.warning,
                    title: l10n.doorRefusedTitle(count: state.needsReview),
                    body: l10n.doorRefusedBody,
                    actions: [
                      CatchNoticeAction(
                        label: l10n.doorRefusedRetry,
                        onPressed: onRetrySync,
                      ),
                      CatchNoticeAction(
                        label: l10n.doorRefusedDiscard,
                        onPressed: onDiscardRefused,
                      ),
                    ],
                  );
            // Said once, and only where guests pay: the row does not show that it
            // opens anything.
            final paymentHint =
                event == null || event.isFree || onOpenGuest == null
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
                state.shown.any(
                  (guest) => guest.attendeeId == failure.attendeeId,
                );
            final failed = failure == null
                ? null
                : HostFailureBanner(
                    key: const ValueKey<String>('door-failure'),
                    error: failure.error,
                    // Away from their row, the message says who it is about.
                    name: failedInList
                        ? null
                        : state.guests
                              .where(
                                (guest) =>
                                    guest.attendeeId == failure.attendeeId,
                              )
                              .firstOrNull
                              ?.name,
                  );
            final requestsShown = state.filtersRequests
                ? requests
                : const CatchAsyncState<void>.data(null);
            final guests = CatchSection(
              title: nameOf(state.filter),
              // Guests who are done are put away first; then the labels are back.
              action: state.done == 0 || onHideDone == null
                  ? labels
                  : CatchSectionAction(
                      label: l10n.doorHideDone(count: state.done),
                      onPressed: onHideDone,
                    ),
              footer: paymentHint,
              more: requestsShown.isLoading
                  ? CatchSectionMore(
                      label: l10n.hostEventsStillLoading,
                      status: CatchButtonStatus.loading,
                      onPressed: () {},
                    )
                  : null,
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
                    onAction: _mayAct(guest)
                        ? () => onGuestAction(guest)
                        : null,
                    onTap: _mayOpen(guest) ? () => onOpenGuest!(guest) : null,
                  ),
                ],
              ],
            );

            return [
              CatchStack(
                children: [
                  CatchText(
                    l10n.doorHeadline(
                      checkedIn: state.checkedIn,
                      expected: state.expected,
                    ),
                    variant: CatchTextVariant.displayTitle,
                    numeric: true,
                  ),
                  CatchMeter(
                    value: state.checkedIn,
                    max: state.expected == 0 ? 1 : state.expected,
                    label: l10n.doorMeterLabel,
                  ),
                  if (!wide) ?team,
                  ?accessLine,
                  // Scanning is the button at the bottom.
                  search,
                ],
              ),
              if (!failedInList) ?failed,
              ?refused,
              ?claims,
              CatchStack(children: [filters, guests]),
            ];
          },
          // The scanner stays in the bar too, so it is there however far the list
          // has moved.
          asideBuilder: (state) => [
            if (wide) ...[
              if (access.checkIn)
                CatchSurface(
                  key: const ValueKey<String>('door-scan'),
                  onPress: onScan,
                  semanticLabel: l10n.doorScanTicket,
                  child: SizedBox(
                    width: double.infinity,
                    child: CatchStack(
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
                ),
              if (state.latest case final latest?)
                CatchNotice.inline(
                  tone: CatchNoticeTone.success,
                  icon: CatchIcons.checkIn,
                  title: l10n.doorLatestTitle(name: latest.name),
                  body: hostDoorGuestMeta(context, latest),
                ),
              ?team,
            ],
          ],
        );
      },
    );
  }
}

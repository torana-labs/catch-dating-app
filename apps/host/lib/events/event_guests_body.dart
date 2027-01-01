import 'package:catch_audience/parts/host_event_guest_row.dart';
import 'package:catch_audience/parts/host_roster_labels.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/events/roster/host_roster_label_rail.dart';
import 'package:catch_host_app/events/widgets/guest_labels_notice.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/widgets/application_sort_row.dart';
import 'package:catch_host_app/forms/sort/widgets/balance_section.dart';
import 'package:catch_host_app/forms/sort/widgets/pick_several_row.dart';
import 'package:catch_host_app/forms/sort/widgets/pile_filter_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The event's guests in board order: the lists with their counts, four
/// numbers, the labels the chosen list can be narrowed to, its
/// rows with their pile or Offer, and Message all and Download the list.
/// Asked is sorted into the team's piles before anyone hears; its dock sends
/// them. Picking several turns the rows into ticks.
///
/// Tapping a guest opens them ([onGuest]); on the waitlist, Offer the next
/// places offers every open place at once when there are two or more.
/// Blocked from your events, under the actions, opens who the organiser has
/// stopped booking ([onBlocked]).
class HostEventGuestsBody extends StatelessWidget {
  const HostEventGuestsBody({
    super.key,
    required this.state,
    required this.list,
    required this.onList,
    required this.onLetIn,
    required this.onOffer,
    required this.onMessageAll,
    required this.onDownload,
    required this.onRetry,
    this.label = HostRosterInsightFilter.all,
    this.onLabel,
    this.pending = const <String>{},
    this.downloading = false,
    this.offeringAll = false,
    this.onOfferAll,
    this.onGuest,
    this.onBlocked,
    this.pile = HostPileFilter.toSort,
    this.onPile,
    this.onMove,
    this.picked,
    this.onPicking,
    this.onPick,
  });

  final HostEventGuestsState state;
  final HostEventGuestList list;
  final ValueChanged<HostEventGuestList> onList;

  /// The one label the list is narrowed to.
  final HostRosterInsightFilter label;

  /// Narrows the list to a label; null hides the labels' filter.
  final ValueChanged<HostRosterInsightFilter>? onLabel;
  final ValueChanged<HostEventGuest> onLetIn;
  final ValueChanged<HostEventGuest> onOffer;

  /// Offers the places left to the guests first in line; null hides it.
  final VoidCallback? onOfferAll;

  /// Opens a guest who has an account; null leaves the rows still.
  final ValueChanged<HostEventGuest>? onGuest;

  /// Opens who the organiser has blocked from their events; null hides it.
  final VoidCallback? onBlocked;
  final VoidCallback onMessageAll;
  final VoidCallback onDownload;
  final VoidCallback onRetry;

  /// The pile Asked lists.
  final HostPileFilter pile;

  /// Lists another pile; null hides the piles, so each request is answered
  /// on its row.
  final ValueChanged<HostPileFilter>? onPile;

  /// Puts a guest who asked in a pile, null for back to sort.
  final void Function(HostEventGuest guest, HostApplicationPile? pile)? onMove;

  /// The accounts picked to act on together; null while not picking.
  final Set<String>? picked;

  /// Picks exactly these accounts; null stops. Null hides picking.
  final ValueChanged<Set<String>?>? onPicking;

  /// Picks one account, or lets go of it.
  final ValueChanged<String>? onPick;

  /// Guests whose Let in or Offer is on its way.
  final Set<String> pending;
  final bool downloading;

  /// Offer the next places is on its way.
  final bool offeringAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostEventGuestsStatus.loading:
        return const CatchPageBody.screen(child: CatchLoadingIndicator());
      case HostEventGuestsStatus.error:
        return CatchPageBody.screen(
          child: CatchErrorState(
            title: l10n.hostEventsWorkspaceErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        );
      case HostEventGuestsStatus.ready:
        break;
    }
    final event = state.event;
    final format = event == null
        ? null
        : catchFormatForActivity(event.activityKind);
    final placesLeft = state.placesLeft;
    final firstTime = state.firstTime;
    final requests =
        list == HostEventGuestList.asked || list == HostEventGuestList.waitlist
        ? state.requests
        : const CatchAsyncState<void>.data(null);
    final piles = list == HostEventGuestList.asked && onPile != null;
    final sorting = piles && state.listOf(list).isNotEmpty;
    final listed = piles ? state.askedIn(pile) : state.listOf(list);
    final onLabel = this.onLabel;
    final label = onLabel == null ? HostRosterInsightFilter.all : this.label;
    final narrowed = label != HostRosterInsightFilter.all;
    final labels = onLabel == null
        ? null
        : HostRosterLabelRail(
            insights: listed.map((guest) => guest.insight),
            selected: label,
            onSelected: onLabel,
          );
    final shown = [
      for (final guest in listed)
        if (hostRosterInsightMatches(label, guest.insight)) guest,
    ];
    final pickable = onPicking == null
        ? const <String>{}
        : switch (list) {
            HostEventGuestList.asked => {
              for (final guest in shown)
                if (guest.sortable) guest.uid!,
            },
            HostEventGuestList.waitlist => {
              for (final guest in shown)
                if (guest.uid != null && !guest.offered) guest.uid!,
            },
            _ => const <String>{},
          };
    final picked = pickable.isEmpty
        ? null
        : this.picked?.intersection(pickable);
    // Offering the next places goes by the whole line, so it waits until the
    // whole line shows.
    final offerAll =
        list == HostEventGuestList.waitlist &&
            requests.hasData &&
            !narrowed &&
            picked == null
        ? state.offerAllUids.length
        : 0;
    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchPageTabBar<HostEventGuestList>.segmented(
            selected: list,
            label: l10n.hostEventsGuestsListsLabel,
            size: CatchPageTabBarSize.sm,
            fill: false,
            onChanged: onList,
            options: [
              for (final value in HostEventGuestList.values)
                CatchOption<HostEventGuestList>(
                  value: value,
                  label: switch (value) {
                    HostEventGuestList.booked => l10n.hostEventsGuestsBooked,
                    HostEventGuestList.asked => l10n.hostEventsGuestsAsked,
                    HostEventGuestList.waitlist =>
                      l10n.hostEventsGuestsWaitlist,
                    HostEventGuestList.cancelled =>
                      l10n.hostEventsGuestsCancelled,
                  },
                  // Asked is not a count until the requests are read.
                  count:
                      value == HostEventGuestList.asked &&
                          !state.requests.hasData
                      ? null
                      : state.listOf(value).length,
                ),
            ],
          ),
          // Sorting and picking need the room, and the bar counts the places.
          if (!sorting && picked == null)
            CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              minShare: 96,
              children: [
                CatchMetricTile.stat(
                  label: l10n.hostEventsGuestsStatBooked,
                  value: '${state.booked}',
                ),
                if (placesLeft != null)
                  CatchMetricTile.stat(
                    label: l10n.hostEventsGuestsStatLeft,
                    value: '$placesLeft',
                  ),
                CatchMetricTile.stat(
                  label: l10n.hostEventsGuestsStatWaitlist,
                  value: '${state.listOf(HostEventGuestList.waitlist).length}',
                ),
                if (firstTime != null)
                  CatchMetricTile.stat(
                    label: l10n.hostEventsGuestsStatFirstTime,
                    value: '$firstTime',
                  ),
              ],
            ),
          if (sorting && picked == null) HostBalanceSection(tally: state.tally),
          if (sorting)
            HostPileFilterRow(
              selected: pile,
              count: (pile) =>
                  requests.hasData ? state.askedIn(pile).length : null,
              onChanged: onPile!,
            ),
          if (labels?.hasLabels ?? false) ?labels,
          if (label == HostRosterInsightFilter.topCatchSpender)
            CatchText(
              l10n.hostsOperationalRosterInsightsSpendFootnote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          if (onLabel != null &&
              listed.isNotEmpty &&
              state.labels != HostEventGuestLabels.ready)
            HostGuestLabelsNotice(labels: state.labels, onRetry: onRetry),
          if (pickable.length > 1 || picked != null)
            HostPickSeveralRow(
              picked: picked?.length,
              total: pickable.length,
              onPicking: () => onPicking!(picked == null ? const {} : null),
              onPickAll: () => onPicking!(pickable),
            ),
          if (offerAll > 1 && onOfferAll != null)
            CatchButton(
              key: const ValueKey<String>('host-event-guests-offer-all'),
              label: l10n.hostEventsGuestsOfferAll(count: offerAll),
              variant: CatchButtonVariant.secondary,
              leading: CatchIcon(CatchIcons.addPerson),
              fullWidth: true,
              onPressed: offeringAll ? null : onOfferAll,
            ),
          if (requests.error case final error?)
            CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('host-event-guests-requests-error'),
              context: AppErrorContext.event,
              onRetry: onRetry,
            ),
          CatchSection(
            empty: !requests.hasData
                ? null
                : narrowed
                ? l10n.hostsOperationalRosterInsightsFilterEmptyTitle
                : sorting
                ? pile == HostPileFilter.toSort
                      ? l10n.hostSortAllSortedTitle
                      : l10n.hostSortEmptyPileTitle(
                          pile: hostPileFilterText(l10n, pile),
                        )
                : l10n.hostEventsGuestsEmpty,
            dividers: picked == null
                ? CatchSectionPlacement.between
                : CatchSectionPlacement.none,
            children: [
              if (requests.isLoading && shown.isEmpty)
                const CatchLoadingIndicator(),
              if (picked != null)
                for (final guest in shown)
                  if (pickable.contains(guest.uid))
                    CatchCheckboxInput(
                      key: ValueKey<String>('host-event-pick-${guest.id}'),
                      value: picked.contains(guest.uid),
                      label: guest.name,
                      description: hostNightsBefore(
                        l10n,
                        guest.insight?.priorAttendedEventCount,
                      ),
                      onChanged: (_) => onPick?.call(guest.uid!),
                    ),
              for (final guest
                  in picked == null ? shown : const <HostEventGuest>[])
                HostEventGuestRow(
                  key: ValueKey<String>('host-event-guest-${guest.id}'),
                  name: guest.name,
                  photoUrl: guest.photoUrl,
                  format: format,
                  insight: guest.insight,
                  end: _end(context, guest),
                  onTap: guest.uid == null || onGuest == null
                      ? null
                      : () => onGuest!(guest),
                ),
            ],
          ),
          if (sorting)
            CatchText(
              l10n.hostSortNobodyTold,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            railWidth: CatchStackSize.fit,
            children: [
              CatchButton(
                label: l10n.hostEventsGuestsMessageAll(count: state.booked),
                leading: CatchIcon(CatchIcons.chat),
                fullWidth: true,
                onPressed: state.booked == 0 ? null : onMessageAll,
              ),
              CatchButton(
                label: l10n.hostEventsGuestsDownload,
                variant: CatchButtonVariant.secondary,
                leading: CatchIcon(CatchIcons.download),
                onPressed: downloading ? null : onDownload,
              ),
            ],
          ),
          if (onBlocked case final onBlocked?)
            CatchButton(
              key: const ValueKey<String>('host-event-guests-blocked'),
              label: l10n.hostEventsGuestsBlockedLink,
              variant: CatchButtonVariant.quiet,
              onPressed: onBlocked,
            ),
        ],
      ),
    );
  }

  CatchRowEnd? _end(BuildContext context, HostEventGuest guest) {
    final l10n = context.l10n;
    if (guest.uid == null) return null;
    final busy = pending.contains(guest.id);
    return switch (list) {
      HostEventGuestList.asked when onPile != null && guest.sortable =>
        hostPileRowEnd(
          l10n,
          id: guest.id,
          name: guest.name,
          pile: guest.pile,
          onMove: (pile) => onMove?.call(guest, pile),
        ),
      HostEventGuestList.asked => CatchRowEndAction(
        label: l10n.hostEventsGuestsLetIn,
        onPressed: busy ? null : () => onLetIn(guest),
      ),
      HostEventGuestList.waitlist when guest.offered => CatchRowEndAction(
        label: l10n.hostEventsGuestsOffered,
        onPressed: null,
      ),
      HostEventGuestList.waitlist => CatchRowEndAction(
        label: l10n.hostEventsGuestsOffer,
        onPressed: busy || offeringAll ? null : () => onOffer(guest),
      ),
      HostEventGuestList.booked || HostEventGuestList.cancelled => null,
    };
  }
}

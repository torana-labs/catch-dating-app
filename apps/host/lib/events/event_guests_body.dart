import 'package:catch_audience/parts/host_event_guest_row.dart';
import 'package:catch_audience/parts/host_roster_labels.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/events/roster/host_roster_label_choice.dart';
import 'package:catch_host_app/events/widgets/guest_labels_notice.dart';
import 'package:catch_host_app/events/widgets/host_failure_banner.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/widgets/application_sort_row.dart';
import 'package:catch_host_app/forms/sort/widgets/balance_section.dart';
import 'package:catch_host_app/forms/sort/widgets/pick_several_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The event's guests: how many are on each list, which also chooses the one
/// shown, then its rows with their pile or Offer. The end of the list's
/// heading narrows it to one label.
/// Asked is sorted into the team's piles before anyone hears; its dock sends
/// them. Picking several turns the rows into ticks.
///
/// Tapping a guest opens them ([onGuest]); on the waitlist, Offer the next
/// places offers every open place at once when there are two or more.
class HostEventGuestsBody extends StatelessWidget {
  const HostEventGuestsBody({
    super.key,
    required this.state,
    required this.list,
    required this.onList,
    required this.onLetIn,
    required this.onOffer,
    required this.onRetry,
    this.label = HostRosterInsightFilter.all,
    this.onLabel,
    this.pending = const <String>{},
    this.offeringAll = false,
    this.failures = const <String, Object>{},
    this.offerAllError,
    this.menuError,
    this.onOfferAll,
    this.onGuest,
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

  /// Offer the next places is on its way.
  final bool offeringAll;

  /// Why the last thing done with a guest did not go through, by guest; it
  /// stands over their row.
  final Map<String, Object> failures;

  /// Why something from the page's menu did not go through.
  final Object? menuError;

  /// Why the next places were not offered.
  final Object? offerAllError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostEventGuestsState>(
      data: switch (state.status) {
        HostEventGuestsStatus.loading => const CatchData.loading(),
        HostEventGuestsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostEventsWorkspaceErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        ),
        HostEventGuestsStatus.ready => CatchData.ready(state),
      },
      sample: HostEventGuestsState.sample,
      sectionsBuilder: (state) {
        final event = state.event;
        final format = event == null
            ? null
            : catchFormatForActivity(event.activityKind);
        final placesLeft = state.placesLeft;
        final requests =
            list == HostEventGuestList.asked ||
                list == HostEventGuestList.waitlist
            ? state.requests
            : const CatchAsyncState<void>.data(null);
        final piles = list == HostEventGuestList.asked && onPile != null;
        final sorting = piles && state.listOf(list).isNotEmpty;
        final listed = piles ? state.askedIn(pile) : state.listOf(list);
        final onLabel = this.onLabel;
        final label = onLabel == null
            ? HostRosterInsightFilter.all
            : this.label;
        final narrowed = label != HostRosterInsightFilter.all;
        final labels = onLabel == null
            ? null
            : hostRosterLabelChoice(
                context,
                insights: listed.map((guest) => guest.insight),
                selected: label,
                onSelected: onLabel,
              );
        final shown = [
          for (final guest in listed)
            if (hostRosterInsightMatches(label, guest.insight)) guest,
        ];
        final footnotes = [
          if (label == HostRosterInsightFilter.topCatchSpender)
            l10n.hostsOperationalRosterInsightsSpendFootnote,
          if (sorting) l10n.hostSortNobodyTold,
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
        return [
          if (menuError case final error?)
            HostFailureBanner(
              key: const ValueKey<String>('host-event-action-error'),
              error: error,
            ),
          // Away from their row, the message says who it is about.
          for (final MapEntry(key: id, value: error) in failures.entries)
            if (picked != null || !shown.any((guest) => guest.id == id))
              HostFailureBanner(
                key: ValueKey<String>('host-event-guest-error-$id'),
                error: error,
                name: [
                  for (final list in state.lists.values)
                    for (final guest in list)
                      if (guest.id == id) guest.name,
                ].firstOrNull,
              ),
          CatchStack(
            children: [
              CatchMetricPicker<HostEventGuestList>(
                selected: list,
                label: l10n.hostEventsGuestsListsLabel,
                onChanged: onList,
                options: [
                  for (final value in HostEventGuestList.values)
                    CatchOption<HostEventGuestList>(
                      value: value,
                      label: _listName(l10n, value),
                      // Asked is not a count until the requests are read.
                      count:
                          value == HostEventGuestList.asked &&
                              !state.requests.hasData
                          ? null
                          : state.listOf(value).length,
                    ),
                ],
              ),
              if (sorting && picked == null)
                HostBalanceSection(tally: state.tally),
              if (sorting)
                CatchRail(
                  label: l10n.hostSortPiles,
                  children: [
                    for (final option in HostPileFilter.values)
                      CatchChip.selectable(
                        key: ValueKey<String>('host-event-pile-${option.name}'),
                        label: hostPileFilterText(l10n, option),
                        count: requests.hasData
                            ? state.askedIn(option).length
                            : null,
                        selected: option == pile,
                        contractExemption:
                            'A filter of this list; nothing is stored.',
                        onChanged: (_) => onPile!(option),
                      ),
                  ],
                ),
            ],
          ),
          if (onLabel != null &&
              listed.isNotEmpty &&
              state.labels != HostEventGuestLabels.ready)
            HostGuestLabelsNotice(labels: state.labels, onRetry: onRetry),
          if (requests.error case final error?)
            CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('host-event-guests-requests-error'),
              context: AppErrorContext.event,
              onRetry: onRetry,
            ),
          if (offerAllError case final error?)
            CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('host-event-guests-offer-all-error'),
              context: AppErrorContext.event,
            ),
          CatchStack(
            children: [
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
                  status: offeringAll
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: onOfferAll,
                ),
              CatchSection(
                title: switch (list) {
                  HostEventGuestList.booked when placesLeft != null =>
                    l10n.hostEventsGuestsBookedLeft(count: placesLeft),
                  HostEventGuestList.asked when sorting => hostPileFilterText(
                    l10n,
                    pile,
                  ),
                  _ => _listName(l10n, list),
                },
                action: labels,
                footer: footnotes.isEmpty
                    ? null
                    : CatchText(
                        footnotes.join('\n'),
                        variant: CatchTextVariant.bodySmall,
                        tone: CatchTextTone.secondary,
                      ),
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
                more: requests.isLoading
                    ? CatchSectionMore(
                        label: l10n.hostEventsStillLoading,
                        status: CatchButtonStatus.loading,
                        onPressed: () {},
                      )
                    : null,
                dividers: picked == null
                    ? CatchSectionPlacement.between
                    : CatchSectionPlacement.none,
                children: [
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
                      in picked == null ? shown : const <HostEventGuest>[]) ...[
                    if (failures[guest.id] case final error?)
                      CatchLocalizedErrorBanner(
                        error,
                        key: ValueKey<String>(
                          'host-event-guest-error-${guest.id}',
                        ),
                        context: AppErrorContext.event,
                      ),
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
                ],
              ),
            ],
          ),
        ];
      },
    );
  }

  static String _listName(AppLocalizations l10n, HostEventGuestList list) =>
      switch (list) {
        HostEventGuestList.booked => l10n.hostEventsGuestsBooked,
        HostEventGuestList.asked => l10n.hostEventsGuestsAsked,
        HostEventGuestList.waitlist => l10n.hostEventsGuestsWaitlist,
        HostEventGuestList.cancelled => l10n.hostEventsGuestsCancelled,
      };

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
        busy: busy,
        onPressed: () => onLetIn(guest),
      ),
      HostEventGuestList.waitlist when guest.offered => CatchRowEndAction(
        label: l10n.hostEventsGuestsOffered,
        onPressed: null,
      ),
      HostEventGuestList.waitlist => CatchRowEndAction(
        label: l10n.hostEventsGuestsOffer,
        busy: busy,
        // They may be among the next places, which are on their way.
        onPressed: () {
          if (!offeringAll) onOffer(guest);
        },
      ),
      HostEventGuestList.booked || HostEventGuestList.cancelled => null,
    };
  }
}

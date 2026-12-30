import 'package:catch_audience/parts/host_event_guest_row.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/events/roster/host_roster_label_rail.dart';
import 'package:catch_host_app/events/widgets/guest_labels_notice.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The event's guests in board order: four numbers, the lists
/// with their counts, the labels the chosen list can be narrowed to, its
/// rows with Let in or Offer, and Message all and Download the list.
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
    this.onShare,
    this.onBlocked,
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

  /// Opens the event's sharing, offered while nobody has booked; null leaves
  /// the offer out.
  final VoidCallback? onShare;

  /// Opens who the organiser has blocked from their events; null hides it.
  final VoidCallback? onBlocked;
  final VoidCallback onMessageAll;
  final VoidCallback onDownload;
  final VoidCallback onRetry;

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
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        );
      case HostEventGuestsStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error!,
            context: AppErrorContext.event,
            title: l10n.loadFailedTheGuestList,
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
    final listed = state.listOf(list);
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
    // Offering the next places goes by the whole line, so it waits until the
    // whole line shows.
    final offerAll =
        list == HostEventGuestList.waitlist && requests.hasData && !narrowed
        ? state.offerAllUids.length
        : 0;
    // Asked and Waitlist can be empty only once the requests are read.
    final reason = shown.isNotEmpty || !requests.hasData
        ? null
        : narrowed && onLabel != null
        ? CatchEmptyReason.noMatch(
            title: l10n.hostsOperationalRosterInsightsFilterEmptyTitle,
            clear: CatchEmptyAction(
              label: l10n.emptyEventGuestsLabelWithNoMatchAction,
              onPressed: () => onLabel(HostRosterInsightFilter.all),
            ),
          )
        : switch (list) {
            HostEventGuestList.booked when onShare != null =>
              CatchEmptyReason.firstUse(
                title: l10n.emptyEventGuestsTitle,
                message: l10n.emptyEventGuestsBody,
                action: CatchEmptyAction(
                  label: l10n.hostMatchesShareEvent,
                  onPressed: onShare!,
                ),
              ),
            HostEventGuestList.booked => CatchEmptyReason.fillsItself(
              title: l10n.emptyEventGuestsTitle,
            ),
            HostEventGuestList.asked => CatchEmptyReason.fillsItself(
              title: l10n.emptyEventGuestsAskedTitle,
            ),
            HostEventGuestList.waitlist => CatchEmptyReason.fillsItself(
              title: l10n.emptyEventGuestsWaitlistTitle,
            ),
            HostEventGuestList.cancelled => CatchEmptyReason.fillsItself(
              title: l10n.emptyEventGuestsCancelledTitle,
            ),
          };
    // With nobody on any list there is nobody to message or download.
    final anyone = HostEventGuestList.values.any(
      (list) => state.listOf(list).isNotEmpty,
    );
    final actions = [
      if (anyone)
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
    ];
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: reason == null
          ? null
          : CatchStack(
              gap: CatchStackGap.g16,
              children: [
                CatchEmptyState.because(
                  reason,
                  icon: narrowed ? CatchIcons.search : CatchIcons.people,
                ),
                ...actions,
              ],
            ),
      children: [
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
                  HostEventGuestList.waitlist => l10n.hostEventsGuestsWaitlist,
                  HostEventGuestList.cancelled =>
                    l10n.hostEventsGuestsCancelled,
                },
                // Asked is not a count until the requests are read.
                count:
                    value == HostEventGuestList.asked && !state.requests.hasData
                    ? null
                    : state.listOf(value).length,
              ),
          ],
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
        if (offerAll > 1 && onOfferAll != null)
          CatchButton(
            key: const ValueKey<String>('host-event-guests-offer-all'),
            label: l10n.hostEventsGuestsOfferAll(count: offerAll),
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.addPerson),
            fullWidth: true,
            onPressed: offeringAll ? null : onOfferAll,
          ),
        if (requests.hasError)
          CatchSection.failed(
            key: const ValueKey<String>('host-event-guests-requests-error'),
            message: list == HostEventGuestList.waitlist
                ? l10n.loadFailedWhoIsWaiting
                : l10n.loadFailedRequests,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          )
        else if (!requests.hasData && shown.isEmpty)
          const CatchSection.loading(rows: 3),
        if (CatchFilled.of(shown) case final shown?)
          CatchSection(
            children: [
              for (final guest in shown)
                HostEventGuestRow(
                  key: ValueKey<String>('host-event-guest-${guest.id}'),
                  name: guest.name,
                  photoUrl: guest.photoUrl,
                  format: format,
                  insight: guest.insight,
                  action: _action(context, guest),
                  onTap: guest.uid == null || onGuest == null
                      ? null
                      : () => onGuest!(guest),
                ),
            ],
          ),
        if (reason == null) ...actions,
      ],
    );
  }

  CatchRowEndAction? _action(BuildContext context, HostEventGuest guest) {
    final l10n = context.l10n;
    if (guest.uid == null) return null;
    final busy = pending.contains(guest.id);
    return switch (list) {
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

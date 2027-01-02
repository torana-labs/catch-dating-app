import 'dart:math' as math;

import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/host_event_poster.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_host_app/events/widgets/host_failure_banner.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the workspace's rows and buttons open or do.
enum HostEventWorkspaceAction {
  live,
  report,
  plan,
  publish,
  share,
  sources,
  moments,
  closeOut,
  edit,
  duplicate,
  team,
  practise,
  chat,
  message,
  download,
  blocked,
  cancel,
  delete,
}

/// The event workspace's overview: the poster, what to have ready with the plan
/// and the door, then booking, sharing, moments and closing out, the places
/// left and the ticket sales, Edit, and Cancel this event. Once the event is
/// over nothing needs to be ready, closing out comes first, and the plan and
/// the door are rows like the others.
class HostEventWorkspaceBody extends StatelessWidget {
  const HostEventWorkspaceBody({
    super.key,
    required this.state,
    required this.now,
    required this.onAction,
    required this.onRetry,
    this.cancelling = false,
    this.deleting = false,
    this.unpublished = 0,
    this.cancelError,
    this.actionError,
  });

  final HostEventWorkspaceState state;

  /// The clock the poster reads tonight or a later day from.
  final DateTime now;
  final ValueChanged<HostEventWorkspaceAction> onAction;
  final VoidCallback onRetry;

  /// The cancel command is on its way.
  final bool cancelling;

  /// The event is being deleted, so it can't be cancelled.
  final bool deleting;

  /// Changes waiting on this phone that guests do not see yet.
  final int unpublished;

  /// Why the event was not canceled; it stands over the button.
  final Object? cancelError;

  /// Why something from the page's menu did not go through.
  final Object? actionError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostEventWorkspaceState>(
      data: switch (state.status) {
        HostEventWorkspaceStatus.missing => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.noResults,
            title: l10n.hostEventsMissingTitle,
            message: l10n.hostEventsMissingBody,
            actions: const [CatchErrorBackButton()],
          ),
        ),
        HostEventWorkspaceStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostEventsWorkspaceErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        ),
        HostEventWorkspaceStatus.ready when state.event != null =>
          CatchData.ready(state),
        HostEventWorkspaceStatus.ready ||
        HostEventWorkspaceStatus.loading => const CatchData.loading(),
      },
      sample: HostEventWorkspaceState.sample,
      sectionsBuilder: (state) {
        final event = state.event!;
        final over = !event.endTime.isAfter(now);
        final cancelled = event.status == EventLifecycleStatus.cancelled;
        // It can still be prepared, and canceled.
        final prepares = !over && !cancelled;
        final door = state.doorNames;
        final plan = _readyRowText(
          read: state.plan,
          title: state.planSet
              ? l10n.hostEventsReadyPlanSet
              : l10n.hostEventsReadyPlanMissing,
          subtitle: state.planSet
              ? l10n.hostEventsReadyPlanSteps(
                  count: state.plan.value!,
                  time: EventFormatters.time(event.localStartTime),
                )
              : l10n.hostEventsReadyPlanMissingBody,
          loadingTitle: l10n.hostEventsLinkPlan,
          loadingSubtitle: l10n.hostEventsStillLoading,
          failedTitle: l10n.hostEventsLinkPlan,
          l10n: l10n,
        );
        final team = _readyRowText(
          read: state.door,
          title: door.isNotEmpty
              ? l10n.hostEventsReadyDoor(name: _firstName(door.first))
              : l10n.hostEventsReadyDoorNobody,
          subtitle: door.isNotEmpty
              ? l10n.hostEventsReadyDoorBody
              : l10n.hostEventsReadyDoorNobodyBody,
          loadingTitle: l10n.hostEventsReadyDoorChecking,
          failedTitle: l10n.hostEventsDoorTitle,
          l10n: l10n,
        );
        final ready = CatchSection(
          title: l10n.hostEventsReadyTitle,
          note: l10n.hostEventsReadyNote(
            done: state.readyDone,
            total: state.readyTotal,
          ),
          children: [
            HostEventReadyRow(
              key: const ValueKey<String>('host-event-ready-plan'),
              text: plan,
              done: state.planSet,
              onTap: () => onAction(HostEventWorkspaceAction.plan),
              onRetry: onRetry,
            ),
            HostEventReadyRow(
              key: const ValueKey<String>('host-event-ready-door'),
              text: team,
              done: door.isNotEmpty,
              onTap: () => onAction(HostEventWorkspaceAction.team),
              onRetry: onRetry,
            ),
            if (state.arrivalReady case final arrival?)
              CatchTaskRow(
                key: const ValueKey<String>('host-event-ready-arrival'),
                title: arrival
                    ? l10n.hostEventSettingsArrivalReady
                    : l10n.hostEventSettingsArrivalNotReady,
                tone: arrival
                    ? CatchIndexRowTone.success
                    : CatchIndexRowTone.neutral,
                onTap: () => onAction(HostEventWorkspaceAction.moments),
              ),
            CatchTaskRow.action(
              key: const ValueKey<String>('host-event-ready-practise'),
              title: l10n.hostEventsReadyPractise,
              support: l10n.hostEventsReadyPractiseBody,
              tone: CatchIndexRowTone.neutral,
              action: CatchRowEndAction(
                label: l10n.hostEventsReadyPractiseAction,
                onPressed: () => onAction(HostEventWorkspaceAction.practise),
              ),
            ),
          ],
        );

        final closeOut = CatchLinkRow(
          key: const ValueKey<String>('host-event-link-close-out'),
          title: l10n.hostEventsLinkCloseOut,
          support: l10n.hostEventsLinkCloseOutBody,
          onTap: () => onAction(HostEventWorkspaceAction.closeOut),
        );
        final steps = state.plan.value;
        final links = CatchSection(
          children: [
            // After the event it is the first thing to do.
            if (over) closeOut,
            // While the event is prepared, the list above opens the plan.
            if (!prepares || (state.plan.hasError && !state.plan.hasData))
              CatchLinkRow(
                key: const ValueKey<String>('host-event-link-plan'),
                title: l10n.hostEventsLinkPlan,
                support: l10n.hostEventsLinkPlanBody,
                value: steps == null || steps == 0
                    ? null
                    : l10n.hostEventsSteps(count: steps),
                onTap: () => onAction(HostEventWorkspaceAction.plan),
              ),
            if (event.setupRevision != null)
              CatchLinkRow(
                key: const ValueKey<String>('host-event-link-publish'),
                title: l10n.hostEventsLinkPublish,
                support: event.effectiveEventPolicy.usesInviteOnly
                    ? l10n.hostEventsPublishInvite
                    : event.listing == EventListing.link
                    ? context.l10n.hostEventSettingsLinkTitle
                    : l10n.hostEventsPublishEveryone,
                onTap: () => onAction(HostEventWorkspaceAction.publish),
              ),
            if (!cancelled)
              CatchLinkRow(
                key: const ValueKey<String>('host-event-link-share'),
                title: l10n.hostEventsLinkShare,
                support: event.effectiveEventPolicy.usesInviteOnly
                    ? l10n.hostEventsLinkShareInviteBody
                    : l10n.hostEventsLinkShareBody,
                onTap: () => onAction(HostEventWorkspaceAction.share),
              ),
            if (!cancelled)
              CatchLinkRow(
                key: const ValueKey<String>('host-event-link-sources'),
                title: l10n.hostEventsGuestSourcesTitle,
                support: l10n.hostEventsGuestSourcesBody,
                onTap: () => onAction(HostEventWorkspaceAction.sources),
              ),
            CatchLinkRow(
              key: const ValueKey<String>('host-event-link-moments'),
              title: context.l10n.hostMomentsManageEntryTitle,
              support: context.l10n.hostMomentsManageEntryBody,
              onTap: () => onAction(HostEventWorkspaceAction.moments),
            ),
            if (!over) closeOut,
          ],
        );

        final sales = state.ticketSalesMinor;
        // How many booked stands on the poster.
        final numbers = CatchSection(
          children: [
            if (event.capacityLimit > 0)
              CatchFactRow(
                key: const ValueKey<String>('host-event-places-left'),
                label: l10n.hostEventsPlacesLeftLabel,
                value: l10n.hostEventsPlacesLeftOf(
                  left: math.max(0, event.capacityLimit - event.signedUpCount),
                  places: event.capacityLimit,
                ),
              ),
            if (sales != null)
              CatchFactRow(
                label: l10n.hostEventsTicketSales,
                value: formatMinorCurrency(
                  sales.round(),
                  currencyCode: event.currency,
                ),
              ),
          ],
        );

        final manage = CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('host-event-edit'),
              title: l10n.hostEventsEdit,
              support: l10n.hostEventsEditBody,
              onTap: () => onAction(HostEventWorkspaceAction.edit),
            ),
            // While the event is prepared, the list above opens the door.
            if (!prepares || (state.door.hasError && !state.door.hasData))
              CatchLinkRow(
                key: const ValueKey<String>('host-event-team'),
                title: l10n.hostEventsDoorTitle,
                support: !state.door.hasData
                    ? null
                    : door.isEmpty
                    ? l10n.hostEventsTeamNobody
                    : l10n.hostEventsTeamDoor(
                        names: door.map(_firstName).join(', '),
                      ),
                onTap: () => onAction(HostEventWorkspaceAction.team),
              ),
          ],
        );

        return [
          // Without the button, a failed cancel is said where the rest is.
          if (actionError ?? (prepares ? null : cancelError) case final error?)
            HostFailureBanner(
              key: const ValueKey<String>('host-event-action-error'),
              error: error,
            ),
          HostEventPoster(event: event, now: now, newFaces: state.newFaces),
          if (unpublished > 0 && prepares)
            CatchNotice.inline(
              key: const ValueKey<String>('host-event-unpublished'),
              title: l10n.hostEditUnpublishedTitle(count: unpublished),
              body: l10n.hostEditUnpublishedBody,
              actions: [
                CatchNoticeAction(
                  label: l10n.hostEditUnpublishedAction,
                  onPressed: () => onAction(HostEventWorkspaceAction.edit),
                ),
              ],
            ),
          if (prepares) ready,
          links,
          if (event.capacityLimit > 0 || sales != null) numbers,
          manage,
          if (prepares)
            CatchSection(
              children: [
                if (cancelError case final error?)
                  HostFailureBanner(
                    key: const ValueKey<String>('host-event-cancel-error'),
                    error: error,
                  ),
                CatchLinkRow(
                  key: const ValueKey<String>('host-event-cancel'),
                  title: l10n.hostEventsCancelEvent,
                  destructive: true,
                  busy: cancelling,
                  onTap: () {
                    if (!deleting && !cancelling) {
                      onAction(HostEventWorkspaceAction.cancel);
                    }
                  },
                ),
              ],
            ),
        ];
      },
    );
  }
}

/// What a ready row says over its own read.
typedef HostEventReadyText = ({
  String title,
  String? support,
  bool answered,
  bool failed,
});

/// One thing to have ready for the event: done or not, a tap to see to it, and
/// Try again when it could not be read.
class HostEventReadyRow extends StatelessWidget {
  const HostEventReadyRow({
    super.key,
    required this.text,
    required this.done,
    required this.onTap,
    required this.onRetry,
  });

  final HostEventReadyText text;
  final bool done;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => text.failed
      ? CatchTaskRow.action(
          title: text.title,
          support: text.support,
          tone: CatchIndexRowTone.neutral,
          action: CatchRowEndAction(
            label: context.l10n.hostEventsRetry,
            onPressed: onRetry,
          ),
        )
      : CatchTaskRow(
          title: text.title,
          support: text.support,
          tone: text.answered && done
              ? CatchIndexRowTone.success
              : CatchIndexRowTone.neutral,
          onTap: onTap,
        );
}

/// What a ready-for-tonight row says over its own read: the answer once the
/// read has one, a loading line before, and a failure with Try again after
/// it failed, so a read that has not answered never states an answer.
HostEventReadyText _readyRowText<T>({
  required CatchAsyncState<T> read,
  required String title,
  required String subtitle,
  required String loadingTitle,
  String? loadingSubtitle,
  required String failedTitle,
  required AppLocalizations l10n,
}) => read.hasData
    ? (title: title, support: subtitle, answered: true, failed: false)
    : read.hasError
    ? (
        title: failedTitle,
        support: l10n.hostEventsErrorBody,
        answered: false,
        failed: true,
      )
    : (
        title: loadingTitle,
        support: loadingSubtitle,
        answered: false,
        failed: false,
      );

String _firstName(String name) {
  final word = name.trim().split(RegExp(r'\s+')).first;
  return word.isEmpty ? name : word;
}

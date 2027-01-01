import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/host_event_poster.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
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

/// The event workspace's overview in board order: the poster, Ready for
/// tonight, the plan, booking, sharing, moments and
/// after-the-night links, Booked and Ticket sales, Edit and the team, and
/// Cancel this event.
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
        final door = state.doorNames;
        final plan = _readyRowText(
          read: state.plan,
          title: state.planSet
              ? l10n.hostEventsReadyPlanSet
              : l10n.hostEventsReadyPlanMissing,
          subtitle: state.planSet
              ? l10n.hostEventsReadyPlanSteps(
                  count: state.plan.value!,
                  time: EventFormatters.time(event.startTime),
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
          failedTitle: l10n.hostEventsTeam,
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

        final steps = state.plan.value;
        final links = CatchSection(
          children: [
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
            CatchLinkRow(
              key: const ValueKey<String>('host-event-link-close-out'),
              title: l10n.hostEventsLinkCloseOut,
              support: l10n.hostEventsLinkCloseOutBody,
              onTap: () => onAction(HostEventWorkspaceAction.closeOut),
            ),
          ],
        );

        final sales = state.ticketSalesMinor;
        final stats = CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostEventsBooked,
              value: event.capacityLimit > 0
                  ? '${event.signedUpCount}/${event.capacityLimit}'
                  : '${event.signedUpCount}',
              note: l10n.hostEventsOnWaitlist(count: event.waitlistCount),
            ),
            if (sales != null)
              CatchMetricTile.stat(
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
            CatchLinkRow(
              key: const ValueKey<String>('host-event-team'),
              title: l10n.hostEventsTeam,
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
          if (actionError case final error?)
            CatchLocalizedErrorBanner(
              error,
              key: const ValueKey<String>('host-event-action-error'),
              context: AppErrorContext.event,
            ),
          HostEventPoster(event: event, now: now, newFaces: state.newFaces),
          if (unpublished > 0 && !over && !cancelled)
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
          if (!over && !cancelled) ready,
          links,
          stats,
          manage,
          if (!over && !cancelled)
            CatchStack(
              children: [
                if (cancelError case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    key: const ValueKey<String>('host-event-cancel-error'),
                    context: AppErrorContext.event,
                  ),
                CatchButton(
                  label: l10n.hostEventsCancelEvent,
                  variant: CatchButtonVariant.danger,
                  fullWidth: true,
                  status: cancelling
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: () {
                    if (!deleting) onAction(HostEventWorkspaceAction.cancel);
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

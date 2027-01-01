import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/host_event_poster.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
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
    this.unpublished = 0,
  });

  final HostEventWorkspaceState state;

  /// The clock the poster reads tonight or a later day from.
  final DateTime now;
  final ValueChanged<HostEventWorkspaceAction> onAction;
  final VoidCallback onRetry;

  /// The cancel command is on its way.
  final bool cancelling;

  /// Changes waiting on this phone that guests do not see yet.
  final int unpublished;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = state.event;
    switch (state.status) {
      case HostEventWorkspaceStatus.loading:
        return const CatchPageBody.screen(child: CatchLoadingIndicator());
      case HostEventWorkspaceStatus.missing:
        return CatchPageBody.screen(
          child: CatchEmptyState(
            icon: CatchIcons.eventUnavailable,
            title: l10n.hostEventsMissingTitle,
            message: l10n.hostEventsMissingBody,
          ),
        );
      case HostEventWorkspaceStatus.error:
        return CatchPageBody.screen(
          child: CatchErrorState(
            title: l10n.hostEventsWorkspaceErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        );
      case HostEventWorkspaceStatus.ready:
        break;
    }
    if (event == null) {
      return const CatchPageBody.screen(child: CatchLoadingIndicator());
    }
    final over = !event.endTime.isAfter(now);
    final cancelled = event.status == EventLifecycleStatus.cancelled;
    const done = CatchMarker(
      variant: CatchMarkerVariant.check,
      tone: CatchMarkerTone.success,
    );
    const todo = CatchMarker(variant: CatchMarkerVariant.ring);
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
      onRetry: onRetry,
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
      onRetry: onRetry,
    );
    final ready = CatchSection(
      title: l10n.hostEventsReadyTitle,
      note: l10n.hostEventsReadyNote(
        done: state.readyDone,
        total: state.readyTotal,
      ),
      children: [
        CatchIndexRow(
          key: const ValueKey<String>('host-event-ready-plan'),
          title: plan.title,
          subtitle: plan.subtitle,
          leading: plan.answered && state.planSet ? done : todo,
          onTap: plan.retry == null
              ? () => onAction(HostEventWorkspaceAction.plan)
              : null,
          end: plan.retry ?? const CatchRowEnd.opens(),
        ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-ready-door'),
          title: team.title,
          subtitle: team.subtitle,
          leading: team.answered && door.isNotEmpty ? done : todo,
          onTap: team.retry == null
              ? () => onAction(HostEventWorkspaceAction.team)
              : null,
          end: team.retry ?? const CatchRowEnd.opens(),
        ),
        if (state.arrivalReady != null)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-ready-arrival'),
            title: state.arrivalReady!
                ? context.l10n.hostEventSettingsArrivalReady
                : context.l10n.hostEventSettingsArrivalNotReady,
            leading: state.arrivalReady! ? done : todo,
            end: const CatchRowEnd.opens(),
            onTap: () => onAction(HostEventWorkspaceAction.moments),
          ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-ready-practise'),
          title: l10n.hostEventsReadyPractise,
          subtitle: l10n.hostEventsReadyPractiseBody,
          leading: todo,
          onTap: null,
          end: CatchRowEnd.action(
            label: l10n.hostEventsReadyPractiseAction,
            onPressed: () => onAction(HostEventWorkspaceAction.practise),
          ),
        ),
      ],
    );

    final steps = state.plan.value;
    final links = CatchSection(
      children: [
        CatchIndexRow(
          key: const ValueKey<String>('host-event-link-plan'),
          title: l10n.hostEventsLinkPlan,
          subtitle: l10n.hostEventsLinkPlanBody,
          end: CatchRowEnd.value(
            steps == null || steps == 0
                ? null
                : l10n.hostEventsSteps(count: steps),
          ),
          onTap: () => onAction(HostEventWorkspaceAction.plan),
        ),
        if (event.setupRevision != null)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-link-publish'),
            title: l10n.hostEventsLinkPublish,
            subtitle: event.effectiveEventPolicy.usesInviteOnly
                ? l10n.hostEventsPublishInvite
                : event.listing == EventListing.link
                ? context.l10n.hostEventSettingsLinkTitle
                : l10n.hostEventsPublishEveryone,
            end: const CatchRowEnd.opens(),
            onTap: () => onAction(HostEventWorkspaceAction.publish),
          ),
        if (!cancelled)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-link-share'),
            title: l10n.hostEventsLinkShare,
            subtitle: event.effectiveEventPolicy.usesInviteOnly
                ? l10n.hostEventsLinkShareInviteBody
                : l10n.hostEventsLinkShareBody,
            end: const CatchRowEnd.opens(),
            onTap: () => onAction(HostEventWorkspaceAction.share),
          ),
        if (!cancelled)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-link-sources'),
            title: l10n.hostEventsGuestSourcesTitle,
            subtitle: l10n.hostEventsGuestSourcesBody,
            end: const CatchRowEnd.opens(),
            onTap: () => onAction(HostEventWorkspaceAction.sources),
          ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-link-moments'),
          title: context.l10n.hostMomentsManageEntryTitle,
          subtitle: context.l10n.hostMomentsManageEntryBody,
          end: const CatchRowEnd.opens(),
          onTap: () => onAction(HostEventWorkspaceAction.moments),
        ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-link-close-out'),
          title: l10n.hostEventsLinkCloseOut,
          subtitle: l10n.hostEventsLinkCloseOutBody,
          end: const CatchRowEnd.opens(),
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
            note: state.ticketsSold == null
                ? null
                : context.l10n.hostEventSettingsTicketsSold(
                    count: state.ticketsSold!,
                  ),
          ),
      ],
    );

    final manage = CatchSection(
      children: [
        CatchIndexRow(
          key: const ValueKey<String>('host-event-edit'),
          title: l10n.hostEventsEdit,
          subtitle: l10n.hostEventsEditBody,
          end: const CatchRowEnd.opens(),
          onTap: () => onAction(HostEventWorkspaceAction.edit),
        ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-team'),
          title: l10n.hostEventsTeam,
          subtitle: !state.door.hasData
              ? null
              : door.isEmpty
              ? l10n.hostEventsTeamNobody
              : l10n.hostEventsTeamDoor(names: door.map(_firstName).join(', ')),
          end: const CatchRowEnd.opens(),
          onTap: () => onAction(HostEventWorkspaceAction.team),
        ),
      ],
    );

    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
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
            CatchButton(
              label: l10n.hostEventsCancelEvent,
              variant: CatchButtonVariant.danger,
              fullWidth: true,
              onPressed: cancelling
                  ? null
                  : () => onAction(HostEventWorkspaceAction.cancel),
            ),
        ],
      ),
    );
  }
}

/// What a ready-for-tonight row says over its own read: the answer once the
/// read has one, a loading line before, and a failure with Try again after
/// it failed, so a read that has not answered never states an answer.
({String title, String? subtitle, bool answered, CatchRowEnd? retry})
_readyRowText<T>({
  required CatchAsyncState<T> read,
  required String title,
  required String subtitle,
  required String loadingTitle,
  String? loadingSubtitle,
  required String failedTitle,
  required AppLocalizations l10n,
  required VoidCallback onRetry,
}) {
  if (read.hasData) {
    return (title: title, subtitle: subtitle, answered: true, retry: null);
  }
  if (read.hasError) {
    return (
      title: failedTitle,
      subtitle: l10n.hostEventsErrorBody,
      answered: false,
      retry: CatchRowEnd.action(
        label: l10n.hostEventsRetry,
        onPressed: onRetry,
      ),
    );
  }
  return (
    title: loadingTitle,
    subtitle: loadingSubtitle,
    answered: false,
    retry: null,
  );
}

String _firstName(String name) {
  final word = name.trim().split(RegExp(r'\s+')).first;
  return word.isEmpty ? name : word;
}

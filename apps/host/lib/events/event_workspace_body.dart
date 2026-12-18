import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/host_event_poster.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_tokens/catch_tokens.dart';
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
  });

  final HostEventWorkspaceState state;

  /// The clock the poster reads tonight or a later day from.
  final DateTime now;
  final ValueChanged<HostEventWorkspaceAction> onAction;
  final VoidCallback onRetry;

  /// The cancel command is on its way.
  final bool cancelling;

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
    final ready = CatchSection(
      title: l10n.hostEventsReadyTitle,
      note: l10n.hostEventsReadyNote(
        done: state.readyDone,
        total: state.readyTotal,
      ),
      children: [
        _ReadyRow(
          key: const ValueKey<String>('host-event-ready-plan'),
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
          leading: state.planSet ? done : todo,
          onTap: () => onAction(HostEventWorkspaceAction.plan),
          onRetry: onRetry,
        ),
        _ReadyRow(
          key: const ValueKey<String>('host-event-ready-door'),
          read: state.door,
          title: door.isNotEmpty
              ? l10n.hostEventsReadyDoor(name: _firstName(door.first))
              : l10n.hostEventsReadyDoorNobody,
          subtitle: door.isNotEmpty
              ? l10n.hostEventsReadyDoorBody
              : l10n.hostEventsReadyDoorNobodyBody,
          loadingTitle: l10n.hostEventsReadyDoorChecking,
          failedTitle: l10n.hostEventsTeam,
          leading: door.isNotEmpty ? done : todo,
          onTap: () => onAction(HostEventWorkspaceAction.team),
          onRetry: onRetry,
        ),
        if (state.arrivalReady != null)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-ready-arrival'),
            title: state.arrivalReady!
                ? context.l10n.hostEventSettingsArrivalReady
                : context.l10n.hostEventSettingsArrivalNotReady,
            leading: state.arrivalReady! ? done : todo,
            chevron: true,
            onTap: () => onAction(HostEventWorkspaceAction.moments),
          ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-ready-practise'),
          title: l10n.hostEventsReadyPractise,
          subtitle: l10n.hostEventsReadyPractiseBody,
          leading: todo,
          onTap: null,
          action: CatchIndexRowAction(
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
          value: steps == null || steps == 0
              ? null
              : l10n.hostEventsSteps(count: steps),
          chevron: true,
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
            chevron: true,
            onTap: () => onAction(HostEventWorkspaceAction.publish),
          ),
        if (!cancelled)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-link-share'),
            title: l10n.hostEventsLinkShare,
            subtitle: event.effectiveEventPolicy.usesInviteOnly
                ? l10n.hostEventsLinkShareInviteBody
                : l10n.hostEventsLinkShareBody,
            chevron: true,
            onTap: () => onAction(HostEventWorkspaceAction.share),
          ),
        if (!cancelled)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-link-sources'),
            title: l10n.hostEventsGuestSourcesTitle,
            subtitle: l10n.hostEventsGuestSourcesBody,
            chevron: true,
            onTap: () => onAction(HostEventWorkspaceAction.sources),
          ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-link-moments'),
          title: context.l10n.hostMomentsManageEntryTitle,
          subtitle: context.l10n.hostMomentsManageEntryBody,
          chevron: true,
          onTap: () => onAction(HostEventWorkspaceAction.moments),
        ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-link-close-out'),
          title: l10n.hostEventsLinkCloseOut,
          subtitle: l10n.hostEventsLinkCloseOutBody,
          chevron: true,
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
          chevron: true,
          onTap: () => onAction(HostEventWorkspaceAction.edit),
        ),
        CatchIndexRow(
          key: const ValueKey<String>('host-event-team'),
          title: l10n.hostEventsTeam,
          subtitle: door.isEmpty
              ? l10n.hostEventsTeamNobody
              : l10n.hostEventsTeamDoor(names: door.map(_firstName).join(', ')),
          trailing: door.isEmpty
              ? null
              : CatchAvatarRow(
                  items: [
                    for (final name in door) CatchPersonAvatarItem(name: name),
                  ],
                  size: GeneratedCatchSizeTokens.avatarSm,
                  countLabelBuilder: (count) =>
                      l10n.hostEventsTeamMore(count: count),
                ),
          onTap: () => onAction(HostEventWorkspaceAction.team),
        ),
      ],
    );

    return CatchPageBody.screen(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          HostEventPoster(
            event: event,
            now: now,
            newFaces: state.newFaces,
            people: state.people,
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

/// A ready-for-tonight row over its own read: the answer once the read has
/// one, a loading row before, and a failed row with Try again after it
/// failed, so a read that has not answered never states an answer.
class _ReadyRow<T> extends StatelessWidget {
  const _ReadyRow({
    super.key,
    required this.read,
    required this.title,
    required this.subtitle,
    required this.loadingTitle,
    this.loadingSubtitle,
    required this.failedTitle,
    required this.leading,
    required this.onTap,
    required this.onRetry,
  });

  final CatchAsyncState<T> read;
  final String title;
  final String subtitle;
  final String loadingTitle;
  final String? loadingSubtitle;
  final String failedTitle;
  final Widget leading;
  final VoidCallback onTap;
  final VoidCallback onRetry;

  static const _todo = CatchMarker(variant: CatchMarkerVariant.ring);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (read.hasData) {
      return CatchIndexRow(
        title: title,
        subtitle: subtitle,
        leading: leading,
        onTap: onTap,
      );
    }
    if (read.hasError) {
      return CatchIndexRow(
        title: failedTitle,
        subtitle: l10n.hostEventsErrorBody,
        leading: _todo,
        onTap: null,
        action: CatchIndexRowAction(
          label: l10n.hostEventsRetry,
          onPressed: onRetry,
        ),
      );
    }
    return CatchIndexRow(
      title: loadingTitle,
      subtitle: loadingSubtitle,
      leading: _todo,
      onTap: onTap,
    );
  }
}

String _firstName(String name) {
  final word = name.trim().split(RegExp(r'\s+')).first;
  return word.isEmpty ? name : word;
}

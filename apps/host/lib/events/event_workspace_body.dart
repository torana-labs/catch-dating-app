import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/host_event_poster.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    required this.onBack,
    this.cancelling = false,
  });

  final HostEventWorkspaceState state;

  /// The clock the poster reads tonight or a later day from.
  final DateTime now;
  final ValueChanged<HostEventWorkspaceAction> onAction;
  final VoidCallback onRetry;

  /// Leaves for Events, when the event is gone.
  final VoidCallback onBack;

  /// The cancel command is on its way.
  final bool cancelling;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = state.event;
    switch (state.status) {
      case HostEventWorkspaceStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.detail),
        );
      case HostEventWorkspaceStatus.missing:
        return CatchPageBody.screen(
          child: CatchEmptyState.because(
            CatchEmptyReason.gone(
              title: l10n.emptyEventGoneTitle,
              message: l10n.emptyEventGoneBody,
              back: CatchEmptyAction(
                label: l10n.emptyEventGoneAction,
                onPressed: onBack,
              ),
            ),
            icon: CatchIcons.eventUnavailable,
          ),
        );
      case HostEventWorkspaceStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error!,
            context: AppErrorContext.event,
            title: l10n.loadFailedThisEvent,
            onRetry: onRetry,
          ),
        );
      case HostEventWorkspaceStatus.ready:
        break;
    }
    if (event == null) {
      return const CatchPageBody.screen(
        child: CatchSkeleton.page(CatchSkeletonBlock.detail),
      );
    }
    final over = !event.endTime.isAfter(now);
    final cancelled = event.status == EventLifecycleStatus.cancelled;
    const done = CatchMarker(
      variant: CatchMarkerVariant.check,
      tone: CatchMarkerTone.success,
    );
    const todo = CatchMarker(variant: CatchMarkerVariant.ring);
    final door = state.doorNames;
    // A line whose read is out draws its outline; one whose read failed says
    // so, so neither ever states an answer.
    const waiting = CatchSkeleton.content(
      child: CatchIndexRow(
        title: CatchSkeleton.sampleRecordTitle,
        subtitle: CatchSkeleton.sampleDescriptionText,
        leading: todo,
        onTap: null,
        end: CatchRowEnd.none(),
      ),
    );
    final tryAgain = CatchRowEnd.action(
      label: l10n.sharedActionTryAgain,
      onPressed: onRetry,
    );
    final ready = CatchSection(
      title: l10n.hostEventsReadyTitle,
      // No count while a line is still unknown: it would call it undone.
      note: state.plan.hasData && state.door.hasData
          ? l10n.hostEventsReadyNote(
              done: state.readyDone,
              total: state.readyTotal,
            )
          : null,
      children: [
        if (state.plan.hasData)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-ready-plan'),
            title: state.planSet
                ? l10n.hostEventsReadyPlanSet
                : l10n.hostEventsReadyPlanMissing,
            subtitle: state.planSet
                ? l10n.hostEventsReadyPlanSteps(
                    count: state.plan.value!,
                    time: EventFormatters.time(event.startTime),
                  )
                : null,
            leading: state.planSet ? done : todo,
            onTap: () => onAction(HostEventWorkspaceAction.plan),
            end: state.planSet
                ? const CatchRowEnd.opens()
                : CatchRowEnd.action(
                    label: l10n.emptyEventPlanLineAction,
                    onPressed: () => onAction(HostEventWorkspaceAction.plan),
                  ),
          )
        else if (state.plan.hasError)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-ready-plan'),
            title: l10n.loadFailedThePlan,
            leading: todo,
            onTap: null,
            end: tryAgain,
          )
        else
          waiting,
        if (state.door.hasData)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-ready-door'),
            title: door.isNotEmpty
                ? l10n.hostEventsReadyDoor(name: _firstName(door.first))
                : l10n.hostEventsReadyDoorNobody,
            subtitle: door.isNotEmpty ? l10n.hostEventsReadyDoorBody : null,
            leading: door.isNotEmpty ? done : todo,
            onTap: () => onAction(HostEventWorkspaceAction.team),
            end: door.isNotEmpty
                ? const CatchRowEnd.opens()
                : CatchRowEnd.action(
                    label: l10n.emptyEventDoorLineAction,
                    onPressed: () => onAction(HostEventWorkspaceAction.team),
                  ),
          )
        else if (state.door.hasError)
          CatchIndexRow(
            key: const ValueKey<String>('host-event-ready-door'),
            title: l10n.loadFailedTheTeam,
            leading: todo,
            onTap: null,
            end: tryAgain,
          )
        else
          waiting,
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

String _firstName(String name) {
  final word = name.trim().split(RegExp(r'\s+')).first;
  return word.isEmpty ? name : word;
}

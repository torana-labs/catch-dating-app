import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_event_prefill.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_guests_section.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_workspace_body.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_host_app/events/host_event_manage_screen_state.dart';
import 'package:catch_host_app/events/requests/guest_picks_controller.dart';
import 'package:catch_host_app/events/requests/request_answer_controller.dart';
import 'package:catch_host_app/events/requests/request_feedback.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/widgets/pile_choice_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One event's screen (RbHostEvent): one [CatchViewScreen] whose Overview
/// and Guests views switch in place under one header.
///
/// Overview is the poster, what is ready for tonight, the plan, booking and
/// after-the-night links, the numbers, and editing, duplicating or
/// cancelling the event. Guests is [HostEventGuestsSection]. The view lives in
/// the link's `section` query ([hostEventRouteView]), so a switch never pushes
/// a page. Live (Report once the night is over) is a drill-down in the
/// header: it opens its own screen, with its own views.
///
/// It watches [hostEventWorkspaceControllerProvider], checks the signed-in
/// account hosts the organizer, and turns the body's callbacks into
/// navigation and the existing cancel command. Every read behind it is a
/// listener or a cached read; Guests starts its reads when first shown.
class HostEventWorkspaceScreen extends ConsumerWidget {
  const HostEventWorkspaceScreen({
    super.key,
    required this.organizerId,
    required this.eventId,
    this.view = HostEventView.overview,
    this.now,
  });

  final String organizerId;
  final String eventId;

  /// The view on screen, as the link's `section` names it.
  final HostEventView view;

  /// A fixed clock for previews and tests; null reads the device clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final request = HostEventRequest(
      organizerId: organizerId,
      eventId: eventId,
    );
    final state = ref.watch(hostEventWorkspaceControllerProvider(request));
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    final organizer = catchAsyncStateFromAsyncValue(
      ref.watch(watchOrganizerProvider(organizerId)),
    ).value;
    final cancelling = ref
        .watch(HostEventBookingController.hostCancelEventMutation)
        .isPending;
    final deleting = ref
        .watch(HostEventBookingController.deleteEventMutation)
        .isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostEventBookingController.hostCancelEventMutation,
        HostEventBookingController.deleteEventMutation,
      ],
      errorContext: AppErrorContext.event,
    );
    final edits = catchAsyncStateFromAsyncValue(
      ref.watch(organizerEventEditsProvider(organizerId: organizerId)),
    );
    final picksProvider = hostEventGuestPicksControllerProvider(eventId);
    final picks = ref.watch(picksProvider);
    // The guests are read here only once a list that has a dock is open.
    final guests =
        picks.list == HostEventGuestList.asked || picks.picked != null
        ? ref.watch(hostEventGuestsControllerProvider(request))
        : null;
    final answer = ref.watch(hostEventRequestAnswerControllerProvider(eventId));
    final event = state.event;
    final clock = now ?? DateTime.now();
    final denied =
        organizer != null && uid != null && !organizer.isHostedBy(uid);
    final actions = _HostEventWorkspaceActions(
      context: context,
      ref: ref,
      organizerId: organizerId,
      organizer: organizer,
      event: event,
    );
    // Before the night is over the header opens Live; after it, the report.
    final over =
        event != null && (event.isCancelled || !event.endTime.isAfter(clock));
    final deniedBody = CatchPageBody.screen(
      child: CatchEmptyState(
        icon: CatchIcons.block,
        title: l10n.hostEventsDeniedTitle,
        message: l10n.hostEventsDeniedBody,
      ),
    );
    return CatchRoot(
      child: CatchViewScreen<HostEventView>(
        key: const ValueKey<String>('host-event-workspace-screen'),
        label: l10n.hostEventsViewsLabel,
        selected: view,
        onSelected: (view) =>
            switchRouteView(context, hostEventRouteView, view),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          status: event == null ? null : hostEventKicker(event),
          title: event?.title,
          back: CatchTopBarBack(
            label: l10n.hostEventsBackToEvents,
            onPressed: actions.back,
          ),
          button: event != null && !denied
              ? CatchTopBarButton(
                  key: ValueKey<String>(
                    over ? 'host-event-open-report' : 'host-event-open-live',
                  ),
                  label: over
                      ? l10n.hostEventsViewReport
                      : l10n.hostEventsViewLive,
                  onPressed: () => actions.act(
                    over
                        ? HostEventWorkspaceAction.report
                        : HostEventWorkspaceAction.live,
                  ),
                )
              : null,
          actions: [
            if (event != null && !denied) ...[
              HostEventWorkspaceMenu(
                canCancel:
                    event.status == EventLifecycleStatus.active &&
                    event.endTime.isAfter(clock),
                canDelete: !deleting && hostEventCanDelete(event),
                onSelected: actions.act,
              ),
            ],
          ],
        ),
        views: [
          CatchScreenView(
            value: HostEventView.overview,
            label: l10n.hostEventsViewOverview,
            body: denied
                ? deniedBody
                : HostEventWorkspaceBody(
                    state: state,
                    now: clock,
                    cancelling: cancelling || deleting,
                    unpublished: edits.value?[eventId]?.changed.length ?? 0,
                    onAction: actions.act,
                    onRetry: () => ref
                        .read(hostEventWorkspaceReadActionsProvider)
                        .retryHostEventWorkspaceReads(request),
                  ),
          ),
          CatchScreenView(
            value: HostEventView.guests,
            label: l10n.hostEventsViewGuests,
            body: denied
                ? deniedBody
                : HostEventGuestsSection(request: request),
            dock: switch (picks) {
              _ when denied || guests == null => null,
              HostEventGuestPicks(
                list: HostEventGuestList.asked,
                picked: final picked?,
              ) =>
                CatchDock.custom(
                  header: CatchText(
                    picked.isEmpty
                        ? l10n.hostSortPickPrompt
                        : l10n.hostSortMovePicked(count: picked.length),
                    tone: CatchTextTone.secondary,
                  ),
                  child: HostPileChoiceRow(
                    pile: picks.pile.pile,
                    onMove: picked.isEmpty
                        ? null
                        : (pile) {
                            ref.read(picksProvider.notifier).pick(null);
                            unawaited(
                              moveHostEventRequests(
                                context,
                                request: request,
                                piles: {for (final uid in picked) uid: pile},
                              ),
                            );
                          },
                  ),
                ),
              HostEventGuestPicks(list: HostEventGuestList.asked) =>
                !answer.started && guests.toSend == 0
                    ? null
                    : CatchDock(
                        header: CatchText(
                          answer.sending
                              ? l10n.hostAnswerProgress(
                                  count: answer.outcomes.length,
                                  total: answer.people.length,
                                )
                              : l10n.hostAnswerReady(
                                  letIn: guests
                                      .askedIn(HostPileFilter.letIn)
                                      .length,
                                  notNow: guests
                                      .askedIn(HostPileFilter.notNow)
                                      .length,
                                ),
                          variant: CatchTextVariant.bodySmall,
                          tone: CatchTextTone.secondary,
                        ),
                        primary: CatchDockAction(
                          key: const ValueKey<String>('host-sort-review'),
                          label: l10n.hostAnswerTitle,
                          onPressed: () => unawaited(
                            reviewHostEventRequests(context, request: request),
                          ),
                        ),
                      ),
              HostEventGuestPicks(:final picked) => CatchDock(
                header: CatchText(
                  picked == null || picked.isEmpty
                      ? l10n.hostGuestsPickOffer
                      : guests.placesLeft == null
                      ? l10n.hostGuestsOfferHears
                      : l10n.hostGuestsPlacesLeft(count: guests.placesLeft!),
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                primary: CatchDockAction(
                  key: const ValueKey<String>('host-guests-offer-picked'),
                  label: l10n.hostGuestsOfferPicked(count: picked?.length ?? 0),
                  onPressed:
                      picked == null ||
                          picked.isEmpty ||
                          picked.length > (guests.placesLeft ?? picked.length)
                      ? null
                      : () {
                          ref.read(picksProvider.notifier).pick(null);
                          unawaited(
                            offerHostEventPlaces(
                              context,
                              eventId: request.eventId,
                              uids: [
                                for (final guest in guests.offerable)
                                  if (picked.contains(guest.uid)) guest.uid!,
                              ],
                            ),
                          );
                        },
                ),
              ),
            },
          ),
        ],
      ),
    );
  }
}

/// Where the event screen keeps its view: `section`, since the event can
/// sit beside the Events list, whose views own `view`. Overview is the link
/// with no section; Live and Report are pages the same key opens, not views.
const hostEventRouteView = RouteView<HostEventView>(
  key: 'section',
  values: HostEventView.values,
  home: HostEventView.overview,
);

/// The tool top bar's kicker: the event's day, date and start time.
String hostEventKicker(Event event) {
  final start = event.startTime;
  return '${EventFormatters.shortWeekday(start)} ${start.day} '
      '${EventFormatters.shortMonth(start)} · ${EventFormatters.time(start)}';
}

/// The workspace's Event actions menu: edit, duplicate and cancel.
/// Whether the event can be deleted rather than cancelled: it is not
/// cancelled and nobody has booked, checked in or joined the waitlist. The
/// server checks again and refuses an event with bookings, payments or
/// reviews.
bool hostEventCanDelete(Event event) =>
    !event.isCancelled &&
    event.signedUpCount == 0 &&
    event.attendedCount == 0 &&
    event.waitlistCount == 0;

class HostEventWorkspaceMenu extends StatelessWidget {
  const HostEventWorkspaceMenu({
    super.key,
    required this.canCancel,
    required this.onSelected,
    this.canDelete = false,
  });

  final bool canCancel;

  /// Nobody has booked yet, so the event can be deleted outright.
  final bool canDelete;
  final ValueChanged<HostEventWorkspaceAction> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchMenu<HostEventWorkspaceAction>.anchored(
      items: [
        CatchMenuItem(
          value: HostEventWorkspaceAction.edit,
          label: l10n.hostEventsMenuEdit,
          icon: CatchIcons.edit,
        ),
        CatchMenuItem(
          value: HostEventWorkspaceAction.duplicate,
          label: l10n.hostEventsMenuDuplicate,
          icon: CatchIcons.copy,
        ),
        CatchMenuItem(
          value: HostEventWorkspaceAction.chat,
          label: l10n.hostEventsMenuChat,
          icon: CatchIcons.chat,
        ),
        if (canCancel)
          CatchMenuItem(
            value: HostEventWorkspaceAction.cancel,
            label: l10n.hostEventsMenuCancel,
            icon: CatchIcons.delete,
            danger: true,
          ),
        if (canDelete)
          CatchMenuItem(
            value: HostEventWorkspaceAction.delete,
            label: l10n.hostEventsMenuDelete,
            icon: CatchIcons.delete,
            danger: true,
          ),
      ],
      onSelected: (action, _) => onSelected(action),
      builder: (context, controller, _) => CatchIconAction(
        tooltip: l10n.hostEventsMenuLabel,
        size: GeneratedCatchSizeTokens.controlMd,
        onPressed: controller.isOpen ? controller.close : controller.open,
        child: CatchIcon(CatchIcons.more),
      ),
    );
  }
}

/// What the workspace's header, rows and menu do.
class _HostEventWorkspaceActions {
  const _HostEventWorkspaceActions({
    required this.context,
    required this.ref,
    required this.organizerId,
    required this.organizer,
    required this.event,
  });

  final BuildContext context;
  final WidgetRef ref;
  final String organizerId;
  final Organizer? organizer;
  final Event? event;

  Map<String, String> get _path => {
    'organizerId': organizerId,
    'eventId': ?event?.id,
  };

  void back() {
    // Opened beside Today or in the wide split view, Back returns to that
    // list rather than switching tabs.
    final workspaceBack = CatchWorkspaceBackScope.maybeOf(context);
    if (workspaceBack != null) {
      workspaceBack();
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(Routes.hostEventsScreen.name);
    }
  }

  void act(HostEventWorkspaceAction action) {
    final event = this.event;
    if (event == null) return;
    switch (action) {
      case HostEventWorkspaceAction.live || HostEventWorkspaceAction.report:
        context.pushNamed(
          Routes.hostAppEventManageScreen.name,
          pathParameters: _path,
          queryParameters: {
            'section': action == HostEventWorkspaceAction.live
                ? HostEventManageSection.live.name
                : HostEventManageSection.report.name,
          },
          extra: event,
        );
      case HostEventWorkspaceAction.plan:
        context.pushNamed(
          Routes.hostEventPlanScreen.name,
          pathParameters: _path,
        );
      case HostEventWorkspaceAction.publish:
        context.pushNamed(
          Routes.hostEventPublicationScreen.name,
          pathParameters: _path,
        );
      case HostEventWorkspaceAction.share:
        context.pushNamed(
          Routes.hostEventShareScreen.name,
          pathParameters: _path,
        );
      case HostEventWorkspaceAction.sources:
        context.pushNamed(
          Routes.hostEventGuestSourcesScreen.name,
          pathParameters: _path,
        );
      case HostEventWorkspaceAction.moments:
        context.pushNamed(
          Routes.hostAppEventMomentsScreen.name,
          pathParameters: _path,
          extra: event,
        );
      case HostEventWorkspaceAction.chat:
        context.pushNamed(
          Routes.eventChatScreen.name,
          pathParameters: {'eventId': event.id},
          queryParameters: {'organizerId': organizerId},
        );
      case HostEventWorkspaceAction.closeOut:
        context.pushNamed(
          Routes.hostEventCloseOutScreen.name,
          pathParameters: _path,
        );
      case HostEventWorkspaceAction.edit:
        context.pushNamed(
          Routes.hostAppEditEventScreen.name,
          pathParameters: _path,
          extra: event,
        );
      case HostEventWorkspaceAction.duplicate:
        final organizer = this.organizer;
        if (organizer == null) return;
        context.pushNamed(
          Routes.hostCreateEventScreen.name,
          pathParameters: {'organizerId': organizerId},
          extra: HostCreateEventRouteArguments(
            initialOrganizer: organizer,
            initialPrefill: CreateEventPrefill.repeat(
              event: event,
              createdAt: DateTime.now(),
            ),
          ),
        );
      case HostEventWorkspaceAction.team:
        // A grant made there shows on the Team row through its cache tag.
        context.pushNamed(
          Routes.hostEventDoorAccessScreen.name,
          pathParameters: _path,
        );
      case HostEventWorkspaceAction.practise:
        context.pushNamed(
          Routes.hostEventRehearsalStartScreen.name,
          pathParameters: {'organizerId': organizerId},
          queryParameters: {'eventId': event.id},
        );
      case HostEventWorkspaceAction.cancel:
        unawaited(_cancel(event));
      case HostEventWorkspaceAction.delete:
        unawaited(_delete(event));
    }
  }

  Future<void> _delete(Event event) async {
    final l10n = context.l10n;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostEventsDeleteTitle,
      message: l10n.hostEventsDeleteBody,
      actions: [
        CatchDialogAction(
          label: l10n.hostEventsCancelKeep,
          value: false,
          isDefault: true,
        ),
        CatchDialogAction(
          label: l10n.hostEventsDeleteConfirm,
          value: true,
          isDestructive: true,
        ),
      ],
    );
    if (confirmed != true || !context.mounted) return;
    final done = l10n.hostEventsDeleted;
    final router = GoRouter.of(context);
    try {
      await HostEventBookingController.deleteEventMutation.run(
        ref,
        (tx) => tx
            .get(hostEventManageActionsProvider)
            .deleteUnusedEvent(event: event),
      );
    } on Object {
      // The delete mutation's error notice, set up in build, says why.
      return;
    }
    if (context.mounted) showCatchNotice(context, done);
    router.goNamed(Routes.hostEventsScreen.name);
  }

  Future<void> _cancel(Event event) async {
    final l10n = context.l10n;
    final confirmed = await showCatchAdaptiveDialog<bool>(
      context: context,
      title: l10n.hostEventsCancelTitle,
      message: l10n.hostEventsCancelBody,
      actions: [
        CatchDialogAction(
          label: l10n.hostEventsCancelKeep,
          value: false,
          isDefault: true,
        ),
        CatchDialogAction(
          label: l10n.hostEventsCancelConfirm,
          value: true,
          isDestructive: true,
        ),
      ],
    );
    if (confirmed != true || !context.mounted) return;
    final done = l10n.hostEventsCancelled;
    unawaited(
      HostEventBookingController.hostCancelEventMutation
          .run(ref, (tx) async {
            await tx
                .get(hostEventManageActionsProvider)
                .cancelHostedEvent(event: event);
            if (context.mounted) showCatchNotice(context, done);
          })
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }
}

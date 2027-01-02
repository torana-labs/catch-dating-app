import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_host_app/create/create_event_prefill.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/events/event_blocked_guests_sheet.dart';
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
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_platform/time/time_formatters.dart';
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
    final cancel = ref.watch(
      HostEventBookingController.hostCancelEventMutation,
    );
    final delete = ref.watch(HostEventBookingController.deleteEventMutation);
    final download = ref.watch(
      HostEventManageController.shareOpsReportMutation,
    );
    keepNewestMutationFailure(ref, [
      HostEventBookingController.hostCancelEventMutation,
      HostEventBookingController.deleteEventMutation,
      HostEventManageController.shareOpsReportMutation,
    ]);
    final cancelError = failedMutationError(cancel);
    final menuError =
        failedMutationError(delete) ?? failedMutationError(download);
    final edits = catchAsyncStateFromAsyncValue(
      ref.watch(organizerEventEditsProvider(organizerId: organizerId)),
    );
    final picksProvider = hostEventGuestPicksControllerProvider(eventId);
    final picks = ref.watch(picksProvider);
    final answer = ref.watch(hostEventRequestAnswerControllerProvider(eventId));
    final event = state.event;
    final clock = now ?? DateTime.now();
    final denied =
        organizer != null && uid != null && !organizer.isHostedBy(uid);
    // The guests are read once their view is open: Message counts them, and
    // two of their lists have a dock.
    final guests =
        !denied &&
            (view == HostEventView.guests ||
                picks.list == HostEventGuestList.asked ||
                picks.picked != null)
        ? ref.watch(hostEventGuestsControllerProvider(request))
        : null;
    final actions = _HostEventWorkspaceActions(
      context: context,
      ref: ref,
      organizerId: organizerId,
      organizer: organizer,
      event: event,
    );
    // Before the night is over the header opens Live; after it, the report.
    // On Guests the header messages everyone booked, and the menu has it.
    final over =
        event != null && (event.isCancelled || !event.endTime.isAfter(clock));
    final night = over
        ? HostEventWorkspaceAction.report
        : HostEventWorkspaceAction.live;
    final nightButton = event == null || denied
        ? null
        : CatchTopBarAction(
            key: ValueKey<String>('host-event-open-${night.name}'),
            label: over ? l10n.hostEventsViewReport : l10n.hostEventsViewLive,
            onPressed: () => actions.act(night),
          );
    final booked = event == null ? 0 : guests?.booked ?? 0;
    final deniedBody = CatchDataBody<void>(
      data: CatchData.empty(
        CatchEmptyState(
          icon: CatchIcons.locked,
          title: l10n.hostEventsDeniedTitle,
          message: l10n.hostEventsDeniedBody,
        ),
      ),
      sample: null,
      sectionsBuilder: (_) => const [],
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
          actions: [
            if (event != null && !denied) ...[
              HostEventWorkspaceMenu(
                night: view == HostEventView.guests && booked > 0
                    ? night
                    : null,
                downloading: download.isPending,
                canCancel:
                    event.status == EventLifecycleStatus.active &&
                    event.endTime.isAfter(clock),
                canDelete: !delete.isPending && hostEventCanDelete(event),
                onSelected: actions.act,
              ),
            ],
          ],
        ),
        views: [
          CatchScreenView(
            value: HostEventView.overview,
            label: l10n.hostEventsViewOverview,
            button: nightButton,
            body: denied
                ? deniedBody
                : HostEventWorkspaceBody(
                    state: state,
                    now: clock,
                    cancelling: cancel.isPending,
                    deleting: delete.isPending,
                    cancelError: cancelError,
                    actionError: menuError,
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
            button: booked == 0
                ? nightButton
                : CatchTopBarAction(
                    key: const ValueKey<String>('host-event-message-all'),
                    label: l10n.hostEventsGuestsMessage,
                    semanticsLabel: l10n.hostEventsGuestsMessageAll(
                      count: booked,
                    ),
                    onPressed: () =>
                        actions.act(HostEventWorkspaceAction.message),
                  ),
            body: denied
                ? deniedBody
                : HostEventGuestsSection(
                    request: request,
                    menuError: menuError ?? cancelError,
                  ),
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
  final start = event.localStartTime;
  return '${AppTimeFormatters.weekdayDayMonth(start)} · ${AppTimeFormatters.time(start)}';
}

/// Whether the event can be deleted rather than cancelled: it is not
/// cancelled and nobody has booked, checked in or joined the waitlist. The
/// server checks again and refuses an event with bookings, payments or
/// reviews.
bool hostEventCanDelete(Event event) =>
    !event.isCancelled &&
    event.signedUpCount == 0 &&
    event.attendedCount == 0 &&
    event.waitlistCount == 0;

/// The workspace's Event actions menu: Live or the report where the header's
/// button is Message, edit, duplicate, open the chat, the guest list as a
/// file, who is blocked, and cancel or delete.
class HostEventWorkspaceMenu extends StatelessWidget {
  const HostEventWorkspaceMenu({
    super.key,
    required this.canCancel,
    required this.onSelected,
    this.canDelete = false,
    this.night,
    this.downloading = false,
  });

  /// Live or report, when the header's own button is another; else null.
  final HostEventWorkspaceAction? night;

  /// The guest list is on its way.
  final bool downloading;

  final bool canCancel;

  /// Nobody has booked yet, so the event can be deleted outright.
  final bool canDelete;
  final ValueChanged<HostEventWorkspaceAction> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchActionMenu<HostEventWorkspaceAction>(
      tooltip: l10n.hostEventsMenuLabel,
      onSelected: onSelected,
      items: [
        if (night case final night?)
          CatchActionMenuItem(
            value: night,
            label: night == HostEventWorkspaceAction.report
                ? l10n.hostEventsViewReport
                : l10n.hostEventsViewLive,
            icon: night == HostEventWorkspaceAction.report
                ? CatchIcons.insights
                : CatchIcons.live,
          ),
        CatchActionMenuItem(
          value: HostEventWorkspaceAction.edit,
          label: l10n.hostEventsMenuEdit,
          icon: CatchIcons.edit,
        ),
        CatchActionMenuItem(
          value: HostEventWorkspaceAction.duplicate,
          label: l10n.hostEventsMenuDuplicate,
          icon: CatchIcons.copy,
        ),
        CatchActionMenuItem(
          value: HostEventWorkspaceAction.chat,
          label: l10n.hostEventsMenuChat,
          icon: CatchIcons.chat,
        ),
        CatchActionMenuItem(
          value: HostEventWorkspaceAction.download,
          label: l10n.hostEventsGuestsDownload,
          icon: CatchIcons.download,
          sublabel: downloading ? l10n.hostEventsGuestsDownloading : null,
          enabled: !downloading,
          startsSection: true,
        ),
        CatchActionMenuItem(
          value: HostEventWorkspaceAction.blocked,
          label: l10n.hostEventsGuestsBlockedLink,
          icon: CatchIcons.block,
        ),
        if (canCancel)
          CatchActionMenuItem(
            value: HostEventWorkspaceAction.cancel,
            label: l10n.hostEventsMenuCancel,
            icon: CatchIcons.delete,
            isDestructive: true,
            startsSection: true,
          ),
        if (canDelete)
          CatchActionMenuItem(
            value: HostEventWorkspaceAction.delete,
            label: l10n.hostEventsMenuDelete,
            icon: CatchIcons.delete,
            isDestructive: true,
            startsSection: !canCancel,
          ),
      ],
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

  void back() =>
      hostWorkspaceBack(context, fallback: Routes.hostEventsScreen.path);

  void act(HostEventWorkspaceAction action) {
    final event = this.event;
    if (event == null) return;
    switch (action) {
      case HostEventWorkspaceAction.live || HostEventWorkspaceAction.report:
        context
            .pushNamed(
              Routes.hostAppEventManageScreen.name,
              pathParameters: _path,
              queryParameters: {
                'section': action == HostEventWorkspaceAction.live
                    ? HostEventManageSection.live.name
                    : HostEventManageSection.report.name,
              },
              extra: event,
            )
            .then((_) {
              // The report downloads the guest list too, and says by itself what
              // went wrong there.
              if (context.mounted) {
                HostEventManageController.shareOpsReportMutation.reset(ref);
              }
            });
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
      case HostEventWorkspaceAction.message:
        context.pushNamed(
          Routes.hostInboxScreen.name,
          queryParameters: {'eventId': event.id},
        );
      case HostEventWorkspaceAction.download:
        unawaited(_download(event));
      case HostEventWorkspaceAction.blocked:
        unawaited(
          showHostBlockedGuestsSheet(context, organizerId: organizerId),
        );
      case HostEventWorkspaceAction.cancel:
        unawaited(_cancel(event));
      case HostEventWorkspaceAction.delete:
        unawaited(_delete(event));
    }
  }

  /// Shares the guest list as the server's CSV file.
  Future<void> _download(Event event) async {
    final done = context.l10n.hostEventsGuestsDownloaded;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      await HostEventManageController.shareOpsReportMutation.run(
        ref,
        (tx) => tx
            .get(hostEventManageActionsProvider)
            .shareOpsReport(event: event, origin: origin),
      );
    } on Object {
      // The page says why, from the mutation.
      return;
    }
    if (context.mounted) showCatchNotice(context, done);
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
      // The page says why, from the mutation.
      return;
    }
    if (context.mounted) showCatchNotice(context, done);
    // page-route: replaces -- the event is gone, and so may be this page and the
    // one under it.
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

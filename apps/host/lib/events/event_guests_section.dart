import 'dart:async';

import 'package:catch_host_app/events/event_guests_body.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/guest_safety_commands_controller.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/requests/guest_picks_controller.dart';
import 'package:catch_host_app/events/requests/request_feedback.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/forms/sort/pile_failure_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_safety/parts/person_report_sheet.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The event screen's Guests view: booked, asked, waitlisted and
/// cancelled, with Let in for a guest who asked and Offer for a guest
/// waiting. The event screen frames it, so it draws only its body: Message is
/// that screen's bar button, and Download the guest list and Blocked guests
/// are in its menu.
///
/// It watches [hostEventGuestsControllerProvider] and turns the body's
/// callbacks into the existing join-request approval and decline, waitlist
/// offers (one guest, or the places left at once) and the guest's profile.
/// Tapping a guest who asked asks Let in, Decline or See profile; tapping
/// anyone else asks See profile, Report or Block from your events.
class HostEventGuestsSection extends ConsumerStatefulWidget {
  const HostEventGuestsSection({
    super.key,
    required this.request,
    this.menuError,
  });

  final HostEventRequest request;

  /// Why something from the page's menu did not go through.
  final Object? menuError;

  @override
  ConsumerState<HostEventGuestsSection> createState() =>
      _HostEventGuestsSectionState();
}

class _HostEventGuestsSectionState
    extends ConsumerState<HostEventGuestsSection> {
  HostRosterInsightFilter _label = HostRosterInsightFilter.all;

  /// The guest last blocked, whose row says it when that fails.
  String? _blocking;

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final state = ref.watch(hostEventGuestsControllerProvider(request));
    final picks = ref.watch(_picks);
    final picker = ref.read(_picks.notifier);
    // Let in and Offer run one keyed mutation per guest: a running one shows in
    // the guest's button, and a failed one over their row.
    final guestMutations = <String, List<Mutation<Object?>>>{
      for (final guest in [
        ...state.listOf(HostEventGuestList.asked),
        ...state.listOf(HostEventGuestList.waitlist),
      ])
        if (guest.uid case final uid?)
          guest.id: [
            HostEventBookingController.approveJoinRequestMutation(
              HostEventBookingController.approveJoinRequestMutationKey(
                eventId: request.eventId,
                userId: uid,
              ),
            ),
            HostEventBookingController.declineJoinRequestMutation(
              HostEventBookingController.declineJoinRequestMutationKey(
                eventId: request.eventId,
                userId: uid,
              ),
            ),
            HostEventBookingController.createWaitlistOfferMutation(
              HostEventBookingController.waitlistOfferMutationKey(
                eventId: request.eventId,
                userId: uid,
              ),
            ),
          ],
    };
    final offerAllMutation =
        HostEventBookingController.createWaitlistOfferMutation(
          HostEventBookingController.bulkWaitlistOfferMutationKey(
            eventId: request.eventId,
          ),
        );
    keepNewestMutationFailure(ref, [
      ...guestMutations.values.expand((list) => list),
      offerAllMutation,
      HostGuestSafetyCommands.blockMutation,
    ]);
    final states = {
      for (final MapEntry(key: guestId, value: mutations)
          in guestMutations.entries)
        guestId: [for (final mutation in mutations) ref.watch(mutation)],
    };
    final offerAll = ref.watch(offerAllMutation);
    final blockError = failedMutationError(
      ref.watch(HostGuestSafetyCommands.blockMutation),
    );
    final unmoved = ref.watch(
      hostPileFailureControllerProvider(request.eventId),
    );
    final unmovedGuest = state
        .listOf(HostEventGuestList.asked)
        .where((guest) => unmoved?.ids.contains(guest.uid) ?? false)
        .firstOrNull;
    return HostEventGuestsBody(
      state: state,
      list: picks.list,
      pending: {
        for (final MapEntry(key: guestId, value: states) in states.entries)
          if (states.any((state) => state.isPending)) guestId,
      },
      menuError: widget.menuError,
      failures: {
        ?unmovedGuest?.id: ?unmoved?.error,
        for (final MapEntry(key: guestId, value: states) in states.entries)
          guestId: ?states.map(failedMutationError).nonNulls.firstOrNull,
        ?_blocking: ?blockError,
      },
      offerAllError: failedMutationError(offerAll),
      onList: picker.showList,
      label: _label,
      onLabel: (label) {
        picker.pick(null);
        setState(() => _label = label);
      },
      pile: picks.pile,
      onPile: picker.showPile,
      onMove: (guest, pile) => unawaited(
        moveHostEventRequests(
          context,
          request: request,
          piles: {guest.uid!: pile},
          name: guest.name,
        ),
      ),
      picked: picks.picked,
      onPicking: picker.pick,
      onPick: picker.toggle,
      onLetIn: _letIn,
      onOffer: _offer,
      offeringAll: offerAll.isPending,
      onOfferAll: () => unawaited(
        offerHostEventPlaces(
          context,
          eventId: request.eventId,
          uids: state.offerAllUids,
        ),
      ),
      onGuest: (guest) => unawaited(_openGuest(guest)),
      onRetry: () => ref
          .read(hostEventGuestsReadActionsProvider)
          .retryHostEventGuestsReads(request),
    );
  }

  HostEventGuestPicksControllerProvider get _picks =>
      hostEventGuestPicksControllerProvider(widget.request.eventId);

  void _letIn(HostEventGuest guest) {
    final uid = guest.uid;
    if (uid == null) return;
    final eventId = widget.request.eventId;
    _quietly(
      HostEventBookingController.approveJoinRequestMutation(
        HostEventBookingController.approveJoinRequestMutationKey(
          eventId: eventId,
          userId: uid,
        ),
      ).run(
        ref,
        (tx) => tx
            .get(hostEventBookingControllerProvider.notifier)
            .approveJoinRequest(eventId: eventId, userId: uid),
      ),
    );
  }

  void _offer(HostEventGuest guest) {
    final uid = guest.uid;
    if (uid == null) return;
    final eventId = widget.request.eventId;
    _quietly(
      HostEventBookingController.createWaitlistOfferMutation(
        HostEventBookingController.waitlistOfferMutationKey(
          eventId: eventId,
          userId: uid,
        ),
      ).run(
        ref,
        (tx) => tx
            .get(hostEventBookingControllerProvider.notifier)
            .createWaitlistOffers(eventId: eventId, userIds: [uid]),
      ),
    );
  }

  void _decline(HostEventGuest guest) {
    final uid = guest.uid;
    if (uid == null) return;
    final eventId = widget.request.eventId;
    _quietly(
      HostEventBookingController.declineJoinRequestMutation(
        HostEventBookingController.declineJoinRequestMutationKey(
          eventId: eventId,
          userId: uid,
        ),
      ).run(
        ref,
        (tx) => tx
            .get(hostEventBookingControllerProvider.notifier)
            .declineJoinRequest(eventId: eventId, userId: uid),
      ),
    );
  }

  void _profile(String uid) => context.pushNamed(
    Routes.publicProfileScreen.name,
    pathParameters: {'uid': uid},
  );

  /// A guest who asked gets Let in, Decline or See profile; anyone else
  /// gets See profile, Report or Block from your events.
  Future<void> _openGuest(HostEventGuest guest) async {
    final uid = guest.uid;
    if (uid == null) return;
    if (ref.read(_picks).list != HostEventGuestList.asked) {
      return _openBookedGuest(guest, uid);
    }
    final l10n = context.l10n;
    final choice = await showCatchAdaptiveDialog<_AskedChoice>(
      context: context,
      title: l10n.hostEventsGuestsAskedTitle(name: guest.name),
      message: l10n.hostEventsGuestsAskedBody,
      actions: [
        CatchDialogAction(
          label: l10n.hostEventsGuestsLetIn,
          value: _AskedChoice.letIn,
          isDefault: true,
        ),
        CatchDialogAction(
          label: l10n.hostEventsGuestsSeeProfile,
          value: _AskedChoice.profile,
        ),
        CatchDialogAction(
          label: l10n.hostEventsGuestsDecline,
          value: _AskedChoice.decline,
          isDestructive: true,
        ),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case _AskedChoice.letIn:
        _letIn(guest);
      case _AskedChoice.decline:
        _decline(guest);
      case _AskedChoice.profile:
        _profile(uid);
      case null:
        return;
    }
  }

  Future<void> _openBookedGuest(HostEventGuest guest, String uid) async {
    final l10n = context.l10n;
    final choice = await showCatchAdaptiveDialog<_GuestChoice>(
      context: context,
      title: guest.name,
      message: l10n.hostEventsGuestsGuestBody,
      actions: [
        CatchDialogAction(
          label: l10n.hostEventsGuestsSeeProfile,
          value: _GuestChoice.profile,
          isDefault: true,
        ),
        CatchDialogAction(
          label: l10n.hostEventsGuestsReport,
          value: _GuestChoice.report,
        ),
        CatchDialogAction(
          label: l10n.hostEventsGuestsBlock,
          value: _GuestChoice.block,
          isDestructive: true,
        ),
      ],
    );
    if (!mounted) return;
    switch (choice) {
      case _GuestChoice.profile:
        _profile(uid);
      case _GuestChoice.report:
        await _report(guest, uid);
      case _GuestChoice.block:
        await _block(guest, uid);
      case null:
        return;
    }
  }

  /// Opens the sheet that reports a person, for this guest of this event.
  Future<void> _report(HostEventGuest guest, String uid) async {
    final request = widget.request;
    final sent = await showPersonReportSheet(
      context,
      name: guest.name,
      onSend: (reason) => HostGuestSafetyCommands.reportMutation.run(
        ref,
        (tx) => tx
            .get(hostGuestSafetyCommandsProvider.notifier)
            .report(
              organizerId: request.organizerId,
              eventId: request.eventId,
              uid: uid,
              reason: reason,
            ),
      ),
    );
    if (sent && mounted) {
      showCatchNotice(context, context.l10n.hostEventsGuestsReported);
    }
  }

  /// Confirms, then stops the guest booking the organiser events.
  Future<void> _block(HostEventGuest guest, String uid) async {
    final l10n = context.l10n;
    final confirmed = await showConfirmDangerDialog(
      context: context,
      title: l10n.hostEventsGuestsBlockTitle(name: guest.name),
      message: l10n.hostEventsGuestsBlockBody,
      confirmLabel: l10n.hostEventsGuestsBlockConfirm,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _blocking = guest.id);
    try {
      await HostGuestSafetyCommands.blockMutation.run(
        ref,
        (tx) => tx
            .get(hostGuestSafetyCommandsProvider.notifier)
            .block(organizerId: widget.request.organizerId, uid: uid),
      );
    } on Object {
      // Their row says why.
      return;
    }
    if (mounted) {
      showCatchNotice(
        context,
        l10n.hostEventsGuestsBlockedNotice(name: guest.name),
      );
    }
  }

  void _quietly(Future<Object?> command) =>
      unawaited(command.then<void>((_) {}, onError: (Object _) {}));
}

enum _AskedChoice { letIn, profile, decline }

enum _GuestChoice { profile, report, block }

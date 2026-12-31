import 'dart:async';

import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/requests/request_answer_controller.dart';
import 'package:catch_host_app/events/requests/request_sort_controller.dart';
import 'package:catch_host_app/forms/sort/application_answer_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_feedback.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/widgets/answer_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Moves people who asked to join between piles, says so with a way back,
/// and says who could not be moved. [name] is the guest's when it is one.
Future<bool> moveHostEventRequests(
  BuildContext context, {
  required HostEventRequest request,
  required Map<String, HostApplicationPile?> piles,
  String? name,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  Map<String, HostApplicationPile?> now() => {
    for (final guest
        in container
            .read(hostEventGuestsControllerProvider(request))
            .listOf(HostEventGuestList.asked))
      if (guest.uid case final uid? when piles.containsKey(uid))
        uid: guest.pile,
  };
  return moveHostPeople(
    context,
    piles: piles,
    before: now(),
    // Read again when pressed: the page may have closed by then.
    move: (piles, {required bool undoing}) => container
        .read(hostEventRequestSortControllerProvider(request.eventId).notifier)
        .move(piles, before: now()),
    errorContext: AppErrorContext.event,
    name: name,
  );
}

/// Reviews who hears now, answers them and shows how it went. Who is listed
/// is settled when it opens, so a teammate's move never adds someone unseen.
Future<void> reviewHostEventRequests(
  BuildContext context, {
  required HostEventRequest request,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final guests = container.read(hostEventGuestsControllerProvider(request));
  final answers = hostEventRequestAnswerControllerProvider(request.eventId);
  final people = <String, HostAnswerPerson>{
    for (final pile in const [HostPileFilter.letIn, HostPileFilter.notNow])
      for (final guest in guests.askedIn(pile))
        guest.uid!: (name: guest.name, pile: pile.pile!),
  };
  await showCatchBottomSheet<void>(
    context: context,
    builder: (sheetContext) => Consumer(
      builder: (context, ref, _) => HostAnswerSheet(
        people: people,
        toSort: guests.askedIn(HostPileFilter.toSort).length,
        maybe: guests.askedIn(HostPileFilter.maybe).length,
        tally: guests.tally.once(),
        letInBody: (guests.event?.priceInPaise ?? 0) > 0
            ? context.l10n.hostRequestsLetInPaidBody
            : context.l10n.hostRequestsLetInBody,
        notNowBody: context.l10n.hostRequestsNotNowBody,
        answer: ref.watch(answers),
        onSend: (people) => unawaited(ref.read(answers.notifier).send(people)),
        onDone: () => Navigator.of(sheetContext).pop(),
      ),
    ),
  );
  container.read(answers.notifier).clear();
}

/// Offers [uids] a place each. The Guests view says when it does not go
/// through.
Future<void> offerHostEventPlaces(
  BuildContext context, {
  required String eventId,
  required List<String> uids,
}) async {
  if (uids.isEmpty) return;
  try {
    await HostEventBookingController.createWaitlistOfferMutation(
      HostEventBookingController.bulkWaitlistOfferMutationKey(eventId: eventId),
    ).run(
      ProviderScope.containerOf(context, listen: false),
      (tx) => tx
          .get(hostEventBookingControllerProvider.notifier)
          .createWaitlistOffers(eventId: eventId, userIds: uids),
    );
  } on Object {
    // The error notice for this mutation, set up by the Guests view, says
    // why.
  }
}

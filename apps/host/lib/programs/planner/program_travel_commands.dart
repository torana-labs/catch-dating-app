import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_rooms_controller.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_travel_controller.dart';
import 'package:catch_host_app/programs/planner/program_travel_state.dart';
import 'package:catch_host_app/programs/planner/program_web_link.dart';
import 'package:catch_host_app/programs/planner/widgets/program_arrivals_day_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_departures_day_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_journey_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_room_block_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_vendor_sheet.dart';
import 'package:catch_host_app/programs/program_stay_actions_controller.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The travel and room commands of the planner: add or change how a guest
// arrives or leaves, share a car company's run sheet, and hold rooms at a hotel. The
// arrivals and room boards are listeners and deliver what was saved.

/// Opens a new journey for guests who have none yet, and saves one for each
/// guest picked. They ride together when the planner keeps them in one car. The
/// sheet follows the guest list, so opened before it is read it fills in, and
/// one that fails says so.
Future<void> addHostProgramArrivals(
  BuildContext context, {
  required String programId,
  required HostProgramTravelState state,
}) async {
  final detail = state.program.detail;
  if (detail == null) return;
  // Captured before any await: the screen may close while the writes run.
  final container = ProviderScope.containerOf(context, listen: false);
  final draft = await showCatchBottomSheet<HostProgramJourneyDraft>(
    context: context,
    builder: (sheet) => Consumer(
      builder: (_, ref, _) {
        final travel = ref.watch(
          hostProgramTravelControllerProvider(programId),
        );
        return HostProgramJourneySheet(
          firstDay: detail.program.startsAt,
          pickupPoints: detail.pickupPoints,
          hotels: detail.hotels,
          guests: travel.guestsRead ? travel.guestsWithoutArrival : null,
          guestsError: travel.program.error,
          onRetryGuests: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramReads(programId)),
          onAddGuests: travel.hasNoGuests
              ? () => _addGuestsInstead(sheet, context, programId)
              : null,
        );
      },
    ),
  );
  if (draft == null || !context.mounted) return;
  await _saveJourneys(
    context,
    programId: programId,
    reason: 'add how guests arrive',
    draft: draft,
    save: (controller, guestId) => controller.addArrival(
      programId: programId,
      guestId: guestId,
      flightNumber: draft.flightNumber,
      scheduledArrivalAt: draft.at,
      international: draft.international,
      pickupPointId: draft.pickupPointId,
      destinationHotelId: draft.hotelId,
      destinationLabel: draft.destination,
      passengers: draft.passengers,
      luggageUnits: draft.luggageUnits,
    ),
  );
  container.invalidate(programTransportPlanProvider(programId, null));
}

/// Opens a new departure for guests who have none yet, and saves one for each
/// guest picked, together in one car when the planner keeps them so.
Future<void> addHostProgramDepartures(
  BuildContext context, {
  required String programId,
  required HostProgramTravelState state,
}) async {
  final detail = state.program.detail;
  if (detail == null) return;
  final draft = await showCatchBottomSheet<HostProgramJourneyDraft>(
    context: context,
    builder: (sheet) => Consumer(
      builder: (_, ref, _) {
        final travel = ref.watch(
          hostProgramTravelControllerProvider(programId),
        );
        // Someone could leave twice if the departures are not read either.
        final read = travel.guestsRead && travel.departures != null;
        return HostProgramJourneySheet.departure(
          firstDay: detail.program.endsAt,
          pickupPoints: detail.pickupPoints,
          hotels: detail.hotels,
          guests: read ? travel.guestsWithoutDeparture : null,
          guestsError: travel.program.error ?? travel.departuresError,
          onRetryGuests: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramTravelReads(programId)),
          onAddGuests: travel.hasNoGuests
              ? () => _addGuestsInstead(sheet, context, programId)
              : null,
        );
      },
    ),
  );
  if (draft == null || !context.mounted) return;
  await _saveJourneys(
    context,
    programId: programId,
    reason: 'add how guests leave',
    draft: draft,
    save: (controller, guestId) => controller.addDeparture(
      programId: programId,
      guestId: guestId,
      flightNumber: draft.flightNumber,
      flightAt: draft.at,
      pickupPointId: draft.pickupPointId,
      hotelId: draft.hotelId!,
      passengers: draft.passengers,
      luggageUnits: draft.luggageUnits,
    ),
  );
}

/// Closes the journey sheet for the page that adds guests.
void _addGuestsInstead(
  BuildContext sheet,
  BuildContext context,
  String programId,
) {
  Navigator.of(sheet).pop();
  openHostProgramImport(context, programId);
}

/// Saves one journey for each guest [draft] is for, keeps them in one car when
/// it says so, and names anyone whose journey was not saved.
Future<void> _saveJourneys(
  BuildContext context, {
  required String programId,
  required String reason,
  required HostProgramJourneyDraft draft,
  required Future<ProgramMutationResult> Function(
    ProgramWorkspaceController controller,
    String guestId,
  )
  save,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final logger = container.read(errorLoggerProvider);
  final l10n = context.l10n;
  final names = {
    for (final guest
        in container
                .read(hostProgramControllerProvider(programId))
                .guests
                ?.guests ??
            const <ProgramGuestRow>[])
      guest.guestId: guest.displayName,
  };
  final failed = <String>[];
  await runHostProgramCommand(
    context,
    programId: programId,
    reason: reason,
    run: (controller) async {
      final legIds = <String>[];
      for (final guestId in draft.guestIds) {
        try {
          final result = await save(controller, guestId);
          legIds.add(result.entityId);
        } on Object catch (error, stackTrace) {
          failed.add(names[guestId] ?? guestId);
          // Nobody saved and nobody left to try: the error says why.
          if (failed.length == draft.guestIds.length) rethrow;
          logger.logError(error, stackTrace, reason: reason);
        }
      }
      if (draft.oneCar && legIds.length > 1) {
        await controller.rideTogether(programId: programId, legIds: legIds);
      }
      return null;
    },
  );
  final someFailed = failed.isNotEmpty && failed.length < draft.guestIds.length;
  if (someFailed && context.mounted) {
    showCatchNotice(
      context,
      l10n.hostProgramJourneyNotSaved(names: failed.join(', ')),
      tone: CatchNoticeTone.danger,
    );
  }
}

/// Opens [journey] and saves what changed, or takes the guest out of the car
/// they share.
Future<void> editHostProgramArrival(
  BuildContext context, {
  required String programId,
  required HostProgramTravelState state,
  required ArrivalsRosterRow journey,
}) async {
  final detail = state.program.detail;
  if (detail == null) return;
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final draft = await showCatchBottomSheet<HostProgramJourneyDraft>(
    context: context,
    builder: (_) => HostProgramJourneySheet(
      firstDay: detail.program.startsAt,
      pickupPoints: detail.pickupPoints,
      hotels: detail.hotels,
      journey: journey,
    ),
  );
  if (draft == null || !context.mounted) return;
  await runHostProgramCommand(
    context,
    programId: programId,
    reason: 'change how a guest arrives',
    run: (controller) => draft.leaveCar
        ? controller.leaveCar(
            programId: programId,
            legId: journey.legId,
            revision: journey.revision,
          )
        : controller.updateArrival(
            programId: programId,
            journey: journey,
            flightNumber: draft.flightNumber,
            scheduledArrivalAt: draft.at,
            international: draft.international,
            pickupPointId: draft.pickupPointId,
            destinationHotelId: draft.hotelId,
            destinationLabel: draft.destination,
            passengers: draft.passengers,
            luggageUnits: draft.luggageUnits,
          ),
  );
  container.invalidate(programTransportPlanProvider(programId, null));
}

/// Lists everyone arriving on [day]; a tap opens that journey.
Future<void> openHostProgramArrivalDay(
  BuildContext context, {
  required String programId,
  required HostProgramTravelState state,
  required DateTime day,
}) async {
  final arrivals = CatchFilled.of(state.arrivalsOn(day));
  if (arrivals == null) return;
  final journey = await showCatchBottomSheet<ArrivalsRosterRow>(
    context: context,
    builder: (_) => HostProgramArrivalsDaySheet(day: day, arrivals: arrivals),
  );
  if (journey == null || !context.mounted) return;
  await editHostProgramArrival(
    context,
    programId: programId,
    state: state,
    journey: journey,
  );
}

/// Lists everyone leaving on [day], or those with no time yet when it is null;
/// a tap opens that departure, to change it or take the guest out of the car
/// they share.
Future<void> openHostProgramDepartureDay(
  BuildContext context, {
  required String programId,
  required HostProgramTravelState state,
  required DateTime? day,
}) async {
  final detail = state.program.detail;
  final departures = CatchFilled.of(state.departuresOn(day));
  if (detail == null || departures == null) return;
  final departure = await showCatchBottomSheet<ProgramDepartureRow>(
    context: context,
    builder: (_) => HostProgramDeparturesDaySheet(
      day: day,
      departures: departures,
      hotels: detail.hotels,
    ),
  );
  if (departure == null || !context.mounted) return;
  final draft = await showCatchBottomSheet<HostProgramJourneyDraft>(
    context: context,
    builder: (_) => HostProgramJourneySheet.departure(
      firstDay: detail.program.endsAt,
      pickupPoints: detail.pickupPoints,
      hotels: detail.hotels,
      departure: departure,
    ),
  );
  if (draft == null || !context.mounted) return;
  await runHostProgramCommand(
    context,
    programId: programId,
    reason: 'change how a guest leaves',
    run: (controller) => draft.leaveCar
        ? controller.leaveCar(
            programId: programId,
            legId: departure.legId,
            revision: departure.revision,
          )
        : controller.updateDeparture(
            programId: programId,
            departure: departure,
            flightNumber: draft.flightNumber,
            flightAt: draft.at,
            pickupPointId: draft.pickupPointId,
            hotelId: draft.hotelId!,
            passengers: draft.passengers,
            luggageUnits: draft.luggageUnits,
          ),
  );
}

/// Offers what a planner does with [vendor]: send it its trips, or check its
/// bill.
Future<void> openHostProgramVendor(
  BuildContext context, {
  required String programId,
  required String program,
  required ProgramVendorOption vendor,
}) async {
  final l10n = context.l10n;
  final action = await showCatchBottomSheet<HostProgramVendorAction>(
    context: context,
    builder: (_) => HostProgramVendorSheet(name: vendor.name),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case HostProgramVendorAction.shareRunSheet:
      await shareHostProgramWebLink(
        context,
        programId: programId,
        kind: ProgramWebLinkKind.vendorRunSheet,
        subjectId: vendor.vendorId,
        subject: l10n.hostProgramVendorShareSubject(program: program),
        failed: l10n.hostProgramLinkFailed,
      );
    case HostProgramVendorAction.checkBill:
      openHostProgramPage(
        context,
        programId,
        HostProgramPage.reconcile,
        id: vendor.vendorId,
      );
  }
}

/// Opens [block], or a new one, and saves the rooms held at [hotelId] with
/// `upsertProgramRoomBlock`, fenced by the block's revision.
Future<void> editHostProgramRoomBlock(
  BuildContext context, {
  required String programId,
  required String hotelId,
  required OrganizerProgramSettings program,
  required List<ProgramGuestGroupRow> groups,
  ProgramRoomBlock? block,
}) async {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final draft = await showCatchBottomSheet<HostProgramRoomBlockDraft>(
    context: context,
    builder: (_) => HostProgramRoomBlockSheet(
      firstDay: program.startsAt,
      lastDay: program.endsAt,
      groups: groups,
      block: block,
    ),
  );
  if (draft == null || !context.mounted) return;
  final saved = await runHostProgramCommand(
    context,
    programId: programId,
    reason: 'save rooms held at a hotel',
    run: (_) => container
        .read(programStayActionsProvider.notifier)
        .saveRoomBlock(
          programId: programId,
          hotelId: hotelId,
          block: block,
          label: draft.label,
          roomType: draft.roomType,
          totalRooms: draft.totalRooms,
          maxOccupantsPerRoom: draft.maxOccupantsPerRoom,
          startsAt: draft.startsAt,
          endsAt: draft.endsAt,
          heldForGroupIds: draft.heldForGroupIds,
        ),
  );
  if (saved) refreshHostProgramRoomsIn(container, programId, hotelId);
}

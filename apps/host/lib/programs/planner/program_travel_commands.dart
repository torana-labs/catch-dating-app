import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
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

/// Puts what a command started from [part] could not save under that list's
/// heading on Travel.
ValueChanged<String?> _reportTo(
  BuildContext context,
  String programId,
  HostProgramTravelPart part,
) {
  final container = ProviderScope.containerOf(context, listen: false);
  return (message) => container
      .read(hostProgramTravelFailuresProvider(programId).notifier)
      .report(part, message);
}

/// Opens a new journey for guests who have none yet, and saves one for each
/// guest picked. They ride together when the planner keeps them in one car.
Future<void> addHostProgramArrivals(
  BuildContext context, {
  required String programId,
  required HostProgramTravelState state,
}) async {
  final detail = state.program.detail;
  if (detail == null) return;
  // Captured before any await: the screen may close while the writes run.
  final container = ProviderScope.containerOf(context, listen: false);
  final guests = state.guestsWithoutArrival;
  final draft = await showCatchBottomSheet<HostProgramJourneyDraft>(
    context: context,
    builder: (_) => HostProgramJourneySheet(
      firstDay: detail.program.startsAt,
      pickupPoints: detail.pickupPoints,
      hotels: detail.hotels,
      guests: guests,
    ),
  );
  if (draft == null || !context.mounted) return;
  await _saveJourneys(
    context,
    programId: programId,
    part: HostProgramTravelPart.arrivals,
    reason: 'add how guests arrive',
    draft: draft,
    guests: guests,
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
  final guests = state.guestsWithoutDeparture;
  final draft = await showCatchBottomSheet<HostProgramJourneyDraft>(
    context: context,
    builder: (_) => HostProgramJourneySheet.departure(
      firstDay: detail.program.endsAt,
      pickupPoints: detail.pickupPoints,
      hotels: detail.hotels,
      guests: guests,
    ),
  );
  if (draft == null || !context.mounted) return;
  await _saveJourneys(
    context,
    programId: programId,
    part: HostProgramTravelPart.departures,
    reason: 'add how guests leave',
    draft: draft,
    guests: guests,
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

/// Saves one journey for each guest [draft] is for, keeps them in one car when
/// it says so, and names anyone whose journey was not saved.
Future<void> _saveJourneys(
  BuildContext context, {
  required String programId,
  required HostProgramTravelPart part,
  required String reason,
  required HostProgramJourneyDraft draft,
  required List<ProgramGuestRow> guests,
  required Future<ProgramMutationResult> Function(
    ProgramWorkspaceController controller,
    String guestId,
  )
  save,
}) async {
  final logger = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(errorLoggerProvider);
  final l10n = context.l10n;
  final names = {for (final guest in guests) guest.guestId: guest.displayName};
  final failed = <String>[];
  final report = _reportTo(context, programId, part);
  await runHostProgramCommand(
    context,
    programId: programId,
    reason: reason,
    onFailed: report,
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
  if (failed.isNotEmpty && failed.length < draft.guestIds.length) {
    report(l10n.hostProgramJourneyNotSaved(names: failed.join(', ')));
  }
}

/// Opens [journey] from [part] and saves what changed, or takes the guest out
/// of the car they share.
Future<void> editHostProgramArrival(
  BuildContext context, {
  required String programId,
  required HostProgramTravelState state,
  required ArrivalsRosterRow journey,
  HostProgramTravelPart part = HostProgramTravelPart.needsYou,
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
    onFailed: _reportTo(context, programId, part),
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
  final journey = await showCatchBottomSheet<ArrivalsRosterRow>(
    context: context,
    builder: (_) =>
        HostProgramArrivalsDaySheet(day: day, arrivals: state.arrivalsOn(day)),
  );
  if (journey == null || !context.mounted) return;
  await editHostProgramArrival(
    context,
    programId: programId,
    state: state,
    journey: journey,
    part: HostProgramTravelPart.arrivals,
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
  if (detail == null) return;
  final departure = await showCatchBottomSheet<ProgramDepartureRow>(
    context: context,
    builder: (_) => HostProgramDeparturesDaySheet(
      day: day,
      departures: state.departuresOn(day),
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
    onFailed: _reportTo(context, programId, HostProgramTravelPart.departures),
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
        onFailed: _reportTo(context, programId, HostProgramTravelPart.vendors),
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
  required ValueChanged<String?> onFailed,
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
    onFailed: onFailed,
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

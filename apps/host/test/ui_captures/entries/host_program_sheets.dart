// The sheets a planner opens on a program, each with the made-up wedding's
// own data. The guest, household and import sheets are among the work pages.

import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_answers_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_arrivals_day_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_departures_day_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_function_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_group_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_invite_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_journey_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_pending_invite_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_room_block_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_saved_replies_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_saved_reply_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_staff_member_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_starter_schedule_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_trip_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_vendor_sheet.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/planner_whatsapp_fixtures.dart';
import '../../support/programs/staff_invite_fixtures.dart';

final hostProgramSheetCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_program_function_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramFunctionSheet(
      program: plannerState.program!,
      function: plannerState.detail!.functions.first,
      onPickVenue: ({current, label}) async => null,
      onSave: (_) async => null,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_starter_schedule_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramStarterScheduleSheet(
      program: plannerState.program!,
      onAdd: (drafts) async => (added: drafts.length, error: null),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_answers_sheet',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramAnswersSheet(
      guestName: 'Neha Mehra',
      household: 'The Mehra family',
      answers: const [
        HostProgramAnswer(
          functionId: 'mehendi',
          name: 'Mehendi',
          reply: HostProgramReply.coming,
        ),
        HostProgramAnswer(
          functionId: 'sangeet',
          name: 'Sangeet',
          reply: HostProgramReply.noReply,
        ),
        HostProgramAnswer(
          functionId: 'haldi',
          name: 'Haldi',
          reply: HostProgramReply.notInvited,
        ),
      ],
      onAnswer: (_, _) async => null,
      onEditDetails: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_group_sheet',
    routeIds: const <String>['hostProgramGuestsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramGroupSheet(
      hotels: plannerState.detail!.hotels,
      group: plannerGuests.groups.first,
      onSave: (_) async => null,
      onDelete: () async => null,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_staff_member_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramStaffMemberSheet(
      member: plannerStaff.members.first,
      onRemove: () async => null,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_arrival_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramJourneySheet(
      firstDay: plannerState.program!.startsAt,
      pickupPoints: plannerState.detail!.pickupPoints,
      hotels: plannerState.detail!.hotels,
      guests: plannerGuests.guests.take(4).toList(),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_departure_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramJourneySheet.departure(
      firstDay: plannerState.program!.endsAt,
      pickupPoints: plannerState.detail!.pickupPoints,
      hotels: plannerState.detail!.hotels,
      departure: plannerTravel.departures!.first,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_arrivals_day_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramArrivalsDaySheet(
      day: DateTime(2026, 12, 11),
      arrivals: plannerTravel.arrivalsOn(DateTime(2026, 12, 11)),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_departures_day_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramDeparturesDaySheet(
      day: DateTime(2026, 12, 15),
      departures: plannerTravel.departuresOn(DateTime(2026, 12, 15)),
      hotels: plannerState.detail!.hotels,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_vendor_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => const HostProgramVendorSheet(name: 'Salt Air Cabs'),
  ),
  ScreenCaptureEntry(
    id: 'host_program_trip_sheet',
    routeIds: const <String>['hostWorkTripsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramTripSheet(trip: plannerTrips.trips.last),
  ),
  ScreenCaptureEntry(
    id: 'host_program_room_block_sheet',
    routeIds: const <String>['hostProgramLodgingScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramRoomBlockSheet(
      firstDay: plannerState.program!.startsAt,
      lastDay: plannerState.program!.endsAt,
      groups: plannerGuests.groups,
      block: plannerRooms.rooms!.roomBlocks.first,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_invite_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramInviteSheet(onSave: (_) async => null),
  ),
  ScreenCaptureEntry(
    id: 'host_program_pending_invite_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramPendingInviteSheet(
      invite: staffInvite(),
      onShare: () {},
      onCancel: () async => null,
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_saved_replies_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramSavedRepliesSheet(
      replies: plannerCannedReplies,
      onOpen: (_) {},
      onNew: (_) {},
      onRetry: () {},
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_program_saved_reply_sheet',
    routeIds: const <String>['hostProgramWorkspaceScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: plannerCaptureOverrides(),
    builder: (_) => HostProgramSavedReplySheet(
      isNew: false,
      label: plannerCannedReplies.first.label,
      variants: plannerCannedReplies.first.variants,
      onSave:
          ({
            required label,
            required variants,
            required archived,
            required attempt,
          }) async {},
    ),
  ),
];

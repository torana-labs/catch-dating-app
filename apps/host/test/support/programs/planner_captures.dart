import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_screen.dart';
import 'package:catch_host_app/programs/planner/inbox/program_inbox_screen.dart';
import 'package:catch_host_app/programs/planner/program_branding_screen.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_create_screen.dart';
import 'package:catch_host_app/programs/planner/program_details_screen.dart';
import 'package:catch_host_app/programs/planner/program_function_screen.dart';
import 'package:catch_host_app/programs/planner/program_household_screen.dart';
import 'package:catch_host_app/programs/planner/program_id_tracker_screen.dart';
import 'package:catch_host_app/programs/planner/program_live_board_screen.dart';
import 'package:catch_host_app/programs/planner/program_message_screen.dart';
import 'package:catch_host_app/programs/planner/program_messages_screen.dart';
import 'package:catch_host_app/programs/planner/program_photos_screen.dart';
import 'package:catch_host_app/programs/planner/program_reconcile_screen.dart';
import 'package:catch_host_app/programs/planner/program_reports_controller.dart';
import 'package:catch_host_app/programs/planner/program_rooms_controller.dart';
import 'package:catch_host_app/programs/planner/program_rooms_screen.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_screen.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_travel_controller.dart';
import 'package:catch_host_app/programs/planner/program_trips_screen.dart';
import 'package:catch_host_app/programs/planner/programs_home_screen.dart';
import 'package:catch_host_app/programs/planner/widgets/program_journey_sheet.dart';
import 'package:catch_host_app/programs/program_create_controller.dart';
import 'package:catch_host_app/programs/program_create_state.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/data/program_staff_views_repository.dart';
import 'package:catch_programmes/data/program_transport_views_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_access_view.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart' show Override;

import 'planner_board_fixtures.dart';
import 'planner_fixtures.dart';
import 'planner_storage_fixtures.dart';
import 'planner_whatsapp_fixtures.dart';
import 'staff_invite_fixtures.dart';
import 'staff_live_fixtures.dart';

/// The window the desktop boards are drawn for.
const plannerDesktopSize = Size(1440, 900);

/// A create controller holding the boards' draft, with no backend behind
/// it.
ProgramCreateController plannerCreateController() => ProgramCreateController(
  organizerId: plannerOrganizerId,
  requestId: 'capture',
  create: (_, _) async => throw UnimplementedError(),
  readSaved: (_) async => throw UnimplementedError(),
  refreshPrograms: (_) async => const [],
  isActorCurrent: () => true,
  initialValues: ProgramCreateValues(
    kind: ProgramKind.wedding,
    title: 'Aditi and Kabir’s wedding',
    timezone: 'Asia/Kolkata',
    startsAt: DateTime(2026, 12, 12),
    endsAt: DateTime(2026, 12, 14, 23, 59),
  ),
);

/// The program itself, for the parts of a page that read it and not its
/// controller.
final List<Override> plannerProgramReads = _programReads();

List<Override> _programReads({ProgramAccessState? access}) => [
  organizerProgramDetailProvider(
    plannerProgramId,
  ).overrideWithValue(AsyncData(plannerDetail)),
  programGuestListProvider(
    plannerProgramId,
  ).overrideWithValue(AsyncData(plannerGuests)),
  programAccessStateProvider(plannerProgramId).overrideWithValue(
    AsyncData(
      access ??
          ProgramAccessState(
            programId: plannerProgramId,
            view: null,
            epoch: 0,
            evaluatedAt: plannerNow,
            liveKeys: const {},
            denial: null,
          ),
    ),
  ),
];

/// The program while its host still has to say whether the guests agreed to
/// WhatsApp, after one message went out without that.
List<Override> plannerAskingOverrides() => plannerCaptureOverrides(
  state: plannerAskingState,
  messages: ProgramPlannedMessages(
    messages: [plannerHeldMessage, ...plannerMessages.messages.skip(1)],
  ),
);

/// Every planner controller answered with the fixture data. [access] says who
/// looks at the program, where a screen asks.
List<Override> plannerCaptureOverrides({
  ProgramPlannedMessages? messages,
  ProgramAccessState? access,
  HostProgramState? state,
}) => [
  appClockProvider.overrideWithValue(AppClock.custom(() => plannerNow)),
  uidProvider.overrideWith((ref) => Stream.value('meher')),
  hostProgramControllerProvider(
    plannerProgramId,
  ).overrideWithValue(state ?? plannerState),
  ..._programReads(access: access),
  programGuestGroupListProvider(
    plannerProgramId,
  ).overrideWithValue(const AsyncData([])),
  programHouseholdListProvider(
    plannerProgramId,
  ).overrideWithValue(const AsyncData([])),
  hostProgramTravelControllerProvider(plannerProgramId).overrideWith(
    (ref) => plannerTravelWith(
      ref.watch(hostProgramTravelFailuresProvider(plannerProgramId)),
    ),
  ),
  hostProgramRoomsControllerProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(plannerRooms),
  hostProgramTripsControllerProvider(
    plannerProgramId,
  ).overrideWithValue(plannerTripsReport),
  programPlannedMessagesProvider(
    plannerProgramId,
  ).overrideWith((ref) => Stream.value(messages ?? plannerMessages)),
  programMessageSenderProvider(
    plannerProgramId,
  ).overrideWith((ref) async => 'wa-meher'),
  programStaffStreamProvider(
    plannerProgramId,
  ).overrideWithValue(AsyncData(plannerStaff)),
  programStaffInvitesProvider(
    plannerProgramId,
  ).overrideWithValue(AsyncData([staffInvite()])),
  programArrivalsStreamProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(AsyncData(plannerTravel.roster!)),
  organizerProgramRowsStreamProvider(
    plannerOrganizerId,
  ).overrideWith((ref) => Stream.value(plannerOverview)),
  programLiveBoardViewProvider(plannerProgramId).overrideWith(
    (ref) async =>
        (value: staffLiveBoard(), snapshotAt: null, snapshotExpiresAt: null),
  ),
  programIdTrackerProvider(
    plannerProgramId,
    null,
  ).overrideWith((ref) async => plannerIdTracker),
  programVendorBillViewProvider(plannerProgramId, 'shree').overrideWith(
    (ref) async =>
        (value: plannerVendorBill, snapshotAt: null, snapshotExpiresAt: null),
  ),
  programPhotosViewProvider(plannerProgramId, null).overrideWith(
    (ref) async =>
        (value: plannerPhotos, snapshotAt: null, snapshotExpiresAt: null),
  ),
  programWhatsappInboxProvider(
    plannerProgramId,
    ProgramWhatsappFilter.needsYou,
  ).overrideWith(
    (ref) async => (
      value: plannerWhatsappInbox,
      snapshotAt: null,
      snapshotExpiresAt: null,
    ),
  ),
  programWhatsappThreadProvider(
    plannerProgramId,
    plannerWhatsappThread.summary.threadId,
  ).overrideWith(
    (ref) async => (
      value: plannerWhatsappThread,
      snapshotAt: null,
      snapshotExpiresAt: null,
    ),
  ),
  programCannedRepliesProvider(plannerProgramId).overrideWith(
    (ref) async => (
      value: plannerCannedReplies,
      snapshotAt: null,
      snapshotExpiresAt: null,
    ),
  ),
  programAssistantSettingsProvider(plannerProgramId).overrideWith(
    (ref) async => (
      value: plannerAssistantSettings,
      snapshotAt: null,
      snapshotExpiresAt: null,
    ),
  ),
  programCreateProvider((
    accountId: 'meher',
    organizerId: plannerOrganizerId,
  )).overrideWithBuild((ref, _) async => plannerCreateController().view),
];

Widget plannerProgramCapture() =>
    const HostProgramScreen(programId: plannerProgramId);

Widget plannerFunctionCapture() => const HostProgramFunctionScreen(
  programId: plannerProgramId,
  functionId: 'sangeet',
);

Widget plannerGuestsCapture() => const HostProgramScreen(
  programId: plannerProgramId,
  view: HostProgramView.guests,
);

Widget plannerTeamCapture() => const HostProgramScreen(
  programId: plannerProgramId,
  view: HostProgramView.team,
);

Widget plannerHouseholdCapture() => const HostProgramHouseholdScreen(
  programId: plannerProgramId,
  householdId: 'mehra',
);

Widget plannerTravelCapture() => const HostProgramScreen(
  programId: plannerProgramId,
  view: HostProgramView.travel,
);

/// The sheet that adds how guests leave.
Widget plannerDepartureCapture() => CatchScreen.fixed(
  body: Align(
    alignment: Alignment.bottomCenter,
    child: HostProgramJourneySheet.departure(
      firstDay: plannerState.program!.endsAt,
      pickupPoints: plannerState.detail!.pickupPoints,
      hotels: plannerState.detail!.hotels,
      guests: plannerTravel.guestsWithoutDeparture.take(3).toList(),
    ),
  ),
);

Widget plannerRoomsCapture() =>
    const HostProgramRoomsScreen(programId: plannerProgramId);

Widget plannerTripsCapture() =>
    const HostProgramTripsScreen(programId: plannerProgramId);

Widget plannerCreateCapture() =>
    const HostProgramCreateScreen(organizerId: plannerOrganizerId);

Widget plannerMessagesCapture() =>
    const HostProgramMessagesScreen(programId: plannerProgramId);

Widget plannerMessageCapture() =>
    const HostProgramMessageScreen(programId: plannerProgramId);

Widget plannerReplyMessageCapture() => const HostProgramMessageScreen(
  programId: plannerProgramId,
  template: ProgramMessageTemplate.rsvpReminder,
);

Widget plannerLiveBoardCapture() =>
    const HostProgramLiveBoardScreen(programId: plannerProgramId);

Widget plannerDetailsCapture() =>
    const HostProgramDetailsScreen(programId: plannerProgramId);

Widget plannerBrandingCapture() =>
    const HostProgramBrandingScreen(programId: plannerProgramId);

Widget plannerHomeCapture() =>
    const HostProgramsHomeScreen(organizerId: plannerOrganizerId);

Widget plannerIdTrackerCapture() => const HostProgramIdTrackerScreen(
  programId: plannerProgramId,
  initialGuestId: 'kamla',
);

Widget plannerReconcileCapture() => const HostProgramReconcileScreen(
  programId: plannerProgramId,
  vendorId: 'shree',
);

Widget plannerPhotosCapture() =>
    const HostProgramPhotosScreen(programId: plannerProgramId);

Widget plannerInboxCapture() => HostProgramInboxScreen(
  programId: plannerProgramId,
  initialThreadId: plannerWhatsappThread.summary.threadId,
);

Widget plannerInboxListCapture() =>
    const HostProgramInboxScreen(programId: plannerProgramId);

Widget plannerAssistantCapture() =>
    const HostProgramAssistantScreen(programId: plannerProgramId);

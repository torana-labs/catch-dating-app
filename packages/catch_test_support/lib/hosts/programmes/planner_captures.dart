import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/organizer_program_views_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/program_planner_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/program_transport_views_repository.dart';
import 'package:catch_dating_app/contexts/programmes/data/program_work_repository.dart';
import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_dating_app/contexts/programmes/domain/program_whatsapp_models.dart';
import 'package:catch_dating_app/hosts/programmes/planner/assistant_settings/programme_assistant_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/inbox/programme_inbox_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_branding_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_controller.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_create_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_function_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_guests_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_household_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_id_tracker_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_live_board_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_message_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_messages_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_photos_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_reconcile_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_reports_controller.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_rooms_controller.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_rooms_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_travel_controller.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_travel_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programme_trips_screen.dart';
import 'package:catch_dating_app/hosts/programmes/planner/programmes_home_screen.dart';
import 'package:catch_dating_app/programs/presentation/program_create_controller.dart';
import 'package:catch_dating_app/programs/presentation/program_create_state.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/hosts/programmes/planner_board_fixtures.dart';
import 'package:catch_test_support/hosts/programmes/planner_fixtures.dart';
import 'package:catch_test_support/hosts/programmes/planner_storage_fixtures.dart';
import 'package:catch_test_support/hosts/programmes/planner_whatsapp_fixtures.dart';
import 'package:catch_test_support/hosts/programmes/staff_live_fixtures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/misc.dart' show Override;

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

/// Every planner controller answered with the fixture data.
List<Override> plannerCaptureOverrides() => [
  appClockProvider.overrideWithValue(AppClock.custom(() => plannerNow)),
  uidProvider.overrideWith((ref) => Stream.value('meher')),
  hostProgrammeControllerProvider(
    plannerProgramId,
  ).overrideWithValue(plannerState),
  hostProgrammeTravelControllerProvider(
    plannerProgramId,
  ).overrideWithValue(plannerTravel),
  hostProgrammeRoomsControllerProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(plannerRooms),
  hostProgrammeTripsControllerProvider(
    plannerProgramId,
  ).overrideWithValue(plannerTripsReport),
  programPlannedMessagesProvider(
    plannerProgramId,
  ).overrideWith((ref) => Stream.value(plannerMessages)),
  programMessageSenderProvider(
    plannerProgramId,
  ).overrideWith((ref) async => 'wa-meher'),
  programArrivalsStreamProvider(
    plannerProgramId,
    null,
  ).overrideWithValue(AsyncData(plannerTravel.roster!)),
  organizerProgramRowsStreamProvider(
    plannerOrganizerId,
  ).overrideWith((ref) => Stream.value(plannerOverview.programs)),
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

Widget plannerProgrammeCapture() =>
    const HostProgrammeScreen(programId: plannerProgramId);

Widget plannerFunctionCapture() => const HostProgrammeFunctionScreen(
  programId: plannerProgramId,
  functionId: 'sangeet',
);

Widget plannerGuestsCapture() =>
    const HostProgrammeGuestsScreen(programId: plannerProgramId);

Widget plannerHouseholdCapture() => const HostProgrammeHouseholdScreen(
  programId: plannerProgramId,
  householdId: 'mehra',
);

Widget plannerTravelCapture() =>
    const HostProgrammeTravelScreen(programId: plannerProgramId);

Widget plannerRoomsCapture() =>
    const HostProgrammeRoomsScreen(programId: plannerProgramId);

Widget plannerTripsCapture() =>
    const HostProgrammeTripsScreen(programId: plannerProgramId);

Widget plannerCreateCapture() =>
    const HostProgrammeCreateScreen(organizerId: plannerOrganizerId);

Widget plannerMessagesCapture() =>
    const HostProgrammeMessagesScreen(programId: plannerProgramId);

Widget plannerMessageCapture() =>
    const HostProgrammeMessageScreen(programId: plannerProgramId);

Widget plannerLiveBoardCapture() =>
    const HostProgrammeLiveBoardScreen(programId: plannerProgramId);

Widget plannerBrandingCapture() =>
    const HostProgrammeBrandingScreen(programId: plannerProgramId);

Widget plannerHomeCapture() =>
    const HostProgrammesHomeScreen(organizerId: plannerOrganizerId);

Widget plannerIdTrackerCapture() => const HostProgrammeIdTrackerScreen(
  programId: plannerProgramId,
  initialGuestId: 'kamla',
);

Widget plannerReconcileCapture() => const HostProgrammeReconcileScreen(
  programId: plannerProgramId,
  vendorId: 'shree',
);

Widget plannerPhotosCapture() =>
    const HostProgrammePhotosScreen(programId: plannerProgramId);

Widget plannerInboxCapture() => HostProgrammeInboxScreen(
  programId: plannerProgramId,
  initialThreadId: plannerWhatsappThread.summary.threadId,
);

Widget plannerInboxListCapture() =>
    const HostProgrammeInboxScreen(programId: plannerProgramId);

Widget plannerAssistantCapture() =>
    const HostProgrammeAssistantScreen(programId: plannerProgramId);
